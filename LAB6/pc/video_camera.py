#!/usr/bin/env python3
"""Lab 6: "virtual camera" on the PC for the video system on the board.

On the DE1-SoC a camera is connected to VIDEO_IN (decoder ADV7180). Here the camera is on
the PC: this program takes frames from the webcam of the PC, from a video file or from a
test generator, brings them to 320x240 RGB565 and sends them to the board over USB
(the board is a CDC-ACM device, /dev/ttyACM*). The board shows the frames on its HDMI
output and on request sends back the content of its pixel buffer (what the HDMI shows),
so the window shows the camera (left) and the output of the board (right).
The buttons of the board can be pressed from here: KEY0 (picture / video), SW0 (edge
detection) and, for the filter settings program, the threshold and the gain.

    python3 pc/video_camera.py [--source camera|file|test] [--file FILE] [--start]
                               [--demo NAME] [--shots DIR]
"""
import glob
import os
import struct
import subprocess
import sys
import threading
import time

import numpy as np
import pyqtgraph as pg
import serial
from pyqtgraph.Qt import QtCore, QtGui, QtWidgets

W, H = 320, 240
FRAME = W * H * 2


def find_port():
    """The board's CDC-ACM port (by the product name in sysfs), else the first ttyACM."""
    for dev in sorted(glob.glob('/dev/ttyACM*')):
        name = os.path.basename(dev)
        try:
            prod = open('/sys/class/tty/%s/device/../product' % name).read()
        except OSError:
            prod = ''
        if 'Lab6' in prod:
            return dev
    acm = sorted(glob.glob('/dev/ttyACM*'))
    return acm[0] if acm else None


def to565(rgb):
    """H x W x 3 uint8 -> H x W uint16 RGB565"""
    r = rgb[..., 0].astype(np.uint16) >> 3
    g = rgb[..., 1].astype(np.uint16) >> 2
    b = rgb[..., 2].astype(np.uint16) >> 3
    return (r << 11) | (g << 5) | b


def from565(p):
    r = ((p >> 11) & 31).astype(np.uint8)
    g = ((p >> 5) & 63).astype(np.uint8)
    b = (p & 31).astype(np.uint8)
    return np.dstack([(r << 3) | (r >> 2), (g << 2) | (g >> 4), (b << 3) | (b >> 2)])


class Camera:
    """Frames 320x240 RGB from the webcam / a file (ffmpeg) or a generator."""
    def __init__(self, kind, path=None, fps=15):
        self.kind, self.path, self.fps = kind, path, fps
        self.proc = None
        self.t = 0
        if kind in ('camera', 'file'):
            if kind == 'camera':
                src = ['-f', 'v4l2', '-framerate', '30', '-video_size', '640x480', '-i', path or '/dev/video0']
            else:
                src = ['-stream_loop', '-1', '-re', '-i', path]
            self.proc = subprocess.Popen(
                ['ffmpeg', '-loglevel', 'error'] + src +
                ['-vf', 'scale=%d:%d,fps=%d' % (W, H, fps), '-pix_fmt', 'rgb24', '-f', 'rawvideo', '-'],
                stdout=subprocess.PIPE)

    def read(self):
        if self.proc:
            data = self.proc.stdout.read(W * H * 3)
            if len(data) < W * H * 3:
                return None
            return np.frombuffer(data, np.uint8).reshape(H, W, 3)
        # test generator: colour bars, a moving ball and a frame counter stripe
        self.t += 1
        img = np.zeros((H, W, 3), np.uint8)
        bars = [(255, 255, 255), (255, 255, 0), (0, 255, 255), (0, 255, 0),
                (255, 0, 255), (255, 0, 0), (0, 0, 255), (0, 0, 0)]
        for i, c in enumerate(bars):
            img[:120, i * 40:(i + 1) * 40] = c
        yy, xx = np.mgrid[0:H, 0:W]
        img[120:, :] = (xx[120:] * 255 // W)[..., None].astype(np.uint8)
        cx = int(160 + 120 * np.sin(self.t / 15))
        cy = int(170 + 40 * np.cos(self.t / 10))
        ball = (xx - cx) ** 2 + (yy - cy) ** 2 < 25 ** 2
        img[ball] = (255, 64, 0)
        time.sleep(1 / self.fps)
        return img

    def close(self):
        if self.proc:
            self.proc.terminate()


class Link(QtCore.QObject):
    """Frames to the board, read-back of the pixel buffer."""
    output = QtCore.pyqtSignal(object, int) if hasattr(QtCore, 'pyqtSignal') else QtCore.Signal(object, int)

    def __init__(self, port):
        super().__init__()
        self.ser = serial.Serial(port, 115200, timeout=0.5)
        # if an earlier session stopped in the middle of a frame, the board still counts
        # its bytes: zeros the length of a frame finish it (zeros are no command)
        self.ser.write(bytes(4 + FRAME))
        self.lock = threading.Lock()
        self.running = True
        self.sent = 0
        threading.Thread(target=self._reader, daemon=True).start()

    def send_frame(self, rgb):
        data = b'FRM0' + to565(rgb).astype('<u2').tobytes()
        with self.lock:
            self.ser.write(data)
        self.sent += 1

    def key(self, ch):
        with self.lock:
            self.ser.write(b'KEY' + ch.encode())

    def request(self):
        with self.lock:
            self.ser.write(b'GET0')

    def _reader(self):
        buf = b''
        while self.running:
            try:
                buf += self.ser.read(65536)
            except Exception:
                break
            i = buf.find(b'OUT0')
            if i < 0:
                buf = buf[-3:]
                continue
            buf = buf[i:]
            while len(buf) < 8 + FRAME and self.running:
                buf += self.ser.read(8 + FRAME - len(buf))
            status = struct.unpack('<I', buf[4:8])[0]
            pix = np.frombuffer(buf[8:8 + FRAME], '<u2').reshape(H, W)
            buf = buf[8 + FRAME:]
            self.output.emit(from565(pix), status)

    def close(self):
        self.running = False
        self.ser.close()


class Window(QtWidgets.QMainWindow):
    def __init__(self):
        super().__init__()
        self.setWindowTitle('ЛР6: віртуальна камера і вихід системи')
        self.cam = None
        self.link = None
        self.last_in = None
        self.shots_dir = None
        self.status = 0

        central = QtWidgets.QWidget()
        self.setCentralWidget(central)
        lay = QtWidgets.QHBoxLayout(central)
        ctl = QtWidgets.QVBoxLayout()

        box = QtWidgets.QGroupBox('Плата (USB)')
        f = QtWidgets.QFormLayout(box)
        self.ed_port = QtWidgets.QLineEdit(find_port() or '/dev/ttyACM0')
        f.addRow('Порт:', self.ed_port)
        ctl.addWidget(box)

        box = QtWidgets.QGroupBox('Камера (ПК → плата)')
        f = QtWidgets.QFormLayout(box)
        self.cb_src = QtWidgets.QComboBox()
        self.cb_src.addItems(['Вебкамера', 'Відеофайл', 'Тестове зображення'])
        f.addRow('Джерело:', self.cb_src)
        self.ed_file = QtWidgets.QLineEdit('/dev/video0')
        f.addRow('Пристрій / файл:', self.ed_file)
        self.sp_fps = QtWidgets.QSpinBox(minimum=1, maximum=30, value=15, suffix=' кадр/с')
        f.addRow('Частота:', self.sp_fps)
        ctl.addWidget(box)

        box = QtWidgets.QGroupBox('Кнопки плати')
        g = QtWidgets.QGridLayout(box)
        for i, (txt, ch) in enumerate([('KEY0\nкадр / відео', 'k'), ('SW0\nконтури', 'e'),
                                       ('Поріг\n(наступний)', 't'), ('Підсилення\n(наступне)', 'g')]):
            b = QtWidgets.QPushButton(txt)
            b.clicked.connect(lambda _=False, c=ch: self.link and self.link.key(c))
            g.addWidget(b, i // 2, i % 2)
        self.lbl_state = QtWidgets.QLabel('—')
        self.lbl_state.setWordWrap(True)
        self.lbl_state.setStyleSheet('font-weight: bold; font-size: 12pt')
        g.addWidget(self.lbl_state, 2, 0, 1, 2)
        ctl.addWidget(box)

        self.btn_run = QtWidgets.QPushButton('Старт')
        self.btn_run.setCheckable(True)
        self.btn_run.setMinimumHeight(40)
        self.btn_run.toggled.connect(self.run)
        ctl.addWidget(self.btn_run)
        self.lbl_info = QtWidgets.QLabel()
        ctl.addWidget(self.lbl_info)
        ctl.addStretch(1)
        w = QtWidgets.QWidget()
        w.setLayout(ctl)
        w.setFixedWidth(280)
        lay.addWidget(w)

        glw = pg.GraphicsLayoutWidget()
        lay.addWidget(glw, 1)
        self.views = []
        for col, title in enumerate(['Камера (вхід системи)', 'Вихід плати (буфер кадру → HDMI)']):
            vb = glw.addViewBox(row=1, col=col, lockAspect=True, invertY=True)
            glw.addLabel(title, row=0, col=col)
            vb.setMouseEnabled(False, False)
            img = pg.ImageItem(axisOrder='row-major')
            vb.addItem(img)
            vb.setRange(xRange=(0, W), yRange=(0, H), padding=0.02)
            self.views.append(img)

        self.timer = QtCore.QTimer(self, interval=250)       # read-back 4 times a second
        self.timer.timeout.connect(lambda: self.link and self.link.request())
        self.resize(1300, 560)

    def run(self, on):
        if on:
            kind = ['camera', 'file', 'test'][self.cb_src.currentIndex()]
            self.cam = Camera(kind, self.ed_file.text(), self.sp_fps.value())
            self.link = Link(self.ed_port.text())
            self.link.output.connect(self.show_output)
            self.running = True
            threading.Thread(target=self._pump, daemon=True).start()
            self.timer.start()
            self.btn_run.setText('Стоп')
        else:
            self.running = False
            self.timer.stop()
            if self.cam:
                self.cam.close()
            if self.link:
                self.link.close()
            self.cam = self.link = None
            self.btn_run.setText('Старт')

    def _pump(self):
        t0 = time.time()
        while self.running and self.cam:
            img = self.cam.read()
            if img is None:
                break
            self.last_in = img
            try:
                self.link.send_frame(img)
            except Exception:
                break
            QtCore.QMetaObject.invokeMethod(self, 'show_input', QtCore.Qt.ConnectionType.QueuedConnection)
            self.fps = self.link.sent / max(1e-3, time.time() - t0)

    @QtCore.pyqtSlot() if hasattr(QtCore, 'pyqtSlot') else QtCore.Slot()
    def show_input(self):
        if self.last_in is not None:
            self.views[0].setImage(self.last_in, levels=(0, 255))
        self.lbl_info.setText('Передано кадрів: %d\n(%.1f кадр/с)' % (self.link.sent if self.link else 0,
                                                                        getattr(self, 'fps', 0)))

    def show_output(self, rgb, status):
        self.views[1].setImage(rgb, levels=(0, 255))
        video = status & 1
        edge = (status >> 1) & 1
        thr = (status >> 8) & 255
        gain = (status >> 16) & 15
        self.lbl_state.setText('%s\nконтури: %s%s' % (
            'ВІДЕО' if video else 'СТОП-КАДР',
            'увімк.' if edge else 'вимк.',
            ('\nпоріг %d, підсилення %s' % (thr, {1: '×1/4', 2: '×1/2', 4: '×1', 8: '×2'}.get(gain, gain)))
            if edge else ''))
        self.lbl_state.setStyleSheet('font-weight: bold; font-size: 12pt; color: %s' %
                                     ('#16a34a' if video else '#dc2626'))

    # ---------------------------------------------------------------- demos
    def shot(self, name):
        if self.shots_dir:
            os.makedirs(self.shots_dir, exist_ok=True)
            self.grab().save(os.path.join(self.shots_dir, name + '.png'))

    def run_steps(self, steps):
        t = 0
        for delay, action in steps:
            t += delay
            if isinstance(action, str):
                QtCore.QTimer.singleShot(t, lambda n=action: self.shot(n))
            else:
                QtCore.QTimer.singleShot(t, action)

    def demo(self, kind):
        key = lambda c: (lambda: self.link and self.link.key(c))
        if kind == 'video':                  # the program of the tutorial
            self.run_steps([(500, lambda: self.btn_run.setChecked(True)),
                            (5000, 'video'),
                            (200, key('e')), (3000, 'edge'),
                            (200, key('k')), (3000, 'edge_picture'),
                            (200, key('e')), (3000, 'picture'),
                            (200, key('k')), (3000, 'video_again')])
        elif kind == 'filter':               # the filter settings program
            steps = [(500, lambda: self.btn_run.setChecked(True)), (4000, key('e')), (3000, 'thr0_g1')]
            for t in range(1, 4):
                steps += [(200, key('t')), (3000, 'thr%d_g1' % t)]
            steps += [(200, key('t'))] * 5          # threshold back to 0
            steps += [(300, key('g')), (3000, 'thr0_g2'), (200, key('g')), (200, key('g')), (3000, 'thr0_g05')]
            self.run_steps(steps)

    def closeEvent(self, e):
        self.run(False)
        e.accept()


if __name__ == '__main__':
    app = QtWidgets.QApplication(sys.argv)
    w = Window()
    w.show()
    args = sys.argv[1:]
    if '--source' in args:
        w.cb_src.setCurrentIndex({'camera': 0, 'file': 1, 'test': 2}[args[args.index('--source') + 1]])
    if '--file' in args:
        w.ed_file.setText(args[args.index('--file') + 1])
    w.shots_dir = args[args.index('--shots') + 1] if '--shots' in args else None
    if '--start' in args:
        w.btn_run.setChecked(True)
    if '--demo' in args:
        w.demo(args[args.index('--demo') + 1])
    sys.exit(app.exec())
