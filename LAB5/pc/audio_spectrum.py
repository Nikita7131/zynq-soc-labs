#!/usr/bin/env python3
"""Lab 5: spectrum of the audio at the input and at the output of the board.

The board is the USB sound card "Smart ZYNQ Lab5 Audio":
  input  = what the PC plays to the card (the "microphone / LINE_IN" of the system)
  output = what the PC records from the card (the "LINE_OUT" of the system)

The program plays a test signal to the card (tone, two tones, white noise, sweep,
a WAV file or the microphone of the PC), records the card at the same time and
shows both spectra, the waveforms and the difference output - input (the
frequency response of the processing on the board, e.g. the low-pass filter).
The buttons of the board (KEY0, KEY1, the filter switch SW0) are also pressed from
here: the programs on the board take '0', '1', 'f' over the UART and send back their
state (REC / PLAY / IDLE / LIVE / LIVE FILTER).
Audio goes through aplay / arecord (ALSA), the GUI is Qt (PyQt5/PyQt6) + pyqtgraph.

    python3 pc/audio_spectrum.py [--source "Білий шум"] [--f1 500] [--f2 3000] [--start]
                                 [--demo record|live] [--shots DIR]
  --demo record : KEY0 (record a tone), then the source -> white noise, KEY1 (play)
  --demo live   : white noise and two tones, each without and with the filter
  --shots DIR   : the demo saves a picture of the window at each step into DIR
"""
import os
import re
import subprocess
import sys
import threading
import time
import wave

import numpy as np
import pyqtgraph as pg
from pyqtgraph.Qt import QtCore, QtWidgets

try:
    import serial                     # pyserial: the UART of the board
except ImportError:
    serial = None

BLOCK = 256                       # frames per write/read
FULL_SCALE = 32768.0


def find_card():
    """ALSA card number and sampling rate of the board (from /proc/asound)."""
    try:
        cards = open('/proc/asound/cards').read()
    except OSError:
        return None, None
    m = re.search(r'^\s*(\d+)\s+\[[^\]]*\]:[^\n]*Lab5', cards, re.M)
    if not m:
        return None, None
    card = int(m.group(1))
    rate = None
    try:
        s = open('/proc/asound/card%d/stream0' % card).read()
        r = re.search(r'Rates:\s*(\d+)', s)
        rate = int(r.group(1)) if r else None
    except OSError:
        pass
    return card, rate


class Ring:
    """Last N stereo frames (float, -1..1) shared between a thread and the GUI."""
    def __init__(self, n):
        self.buf = np.zeros((n, 2), np.float32)
        self.lock = threading.Lock()
        self.total = 0

    def push(self, frames):
        n = len(frames)
        with self.lock:
            if n >= len(self.buf):
                self.buf[:] = frames[-len(self.buf):]
            else:
                self.buf = np.roll(self.buf, -n, axis=0)
                self.buf[-n:] = frames
            self.total += n

    def get(self):
        with self.lock:
            return self.buf.copy()


class Source:
    """Test signal generator, block by block (float stereo -1..1)."""
    def __init__(self, rate):
        self.rate = rate
        self.kind = 'Тон'
        self.f1, self.f2, self.amp = 500.0, 3000.0, 0.4
        self.phase = 0
        self.wav = None
        self.mic = None
        self.rng = np.random.default_rng()

    def block(self, n):
        t = (self.phase + np.arange(n)) / self.rate
        self.phase += n
        a = self.amp
        if self.kind == 'Тон':
            x = a * np.sin(2 * np.pi * self.f1 * t)
            return np.stack([x, x], 1)
        if self.kind == 'Два тони (L / R)':
            return np.stack([a * np.sin(2 * np.pi * self.f1 * t),
                             a * np.sin(2 * np.pi * self.f2 * t)], 1)
        if self.kind == 'Сума двох тонів':
            x = a / 2 * (np.sin(2 * np.pi * self.f1 * t) + np.sin(2 * np.pi * self.f2 * t))
            return np.stack([x, x], 1)
        if self.kind == 'Білий шум':
            x = a * 0.5 * self.rng.standard_normal(n).clip(-2, 2)
            return np.stack([x, x], 1)
        if self.kind == 'Свіп 20 Гц - fs/2':
            period = 5.0                                    # s per sweep
            tt = (t % period) / period
            f0, f1 = 20.0, self.rate / 2 * 0.95
            k = np.log(f1 / f0)
            ph = 2 * np.pi * f0 * period / k * (np.exp(k * tt) - 1)
            x = a * np.sin(ph)
            return np.stack([x, x], 1)
        if self.kind == 'WAV-файл' and self.wav is not None:
            w = self.wav
            fr = w.readframes(n)
            if len(fr) < n * w.getnchannels() * 2:
                w.rewind()
                fr += w.readframes(n - len(fr) // (w.getnchannels() * 2))
            x = np.frombuffer(fr, '<i2').astype(np.float32) / FULL_SCALE
            x = x.reshape(-1, w.getnchannels())
            if x.shape[1] == 1:
                x = np.repeat(x, 2, 1)
            return x[:n, :2] * (a / 0.4)
        if self.kind == 'Мікрофон ПК' and self.mic is not None:
            data = self.mic.stdout.read(n * 4)
            x = np.frombuffer(data, '<i2').astype(np.float32) / FULL_SCALE
            return x.reshape(-1, 2) * (a / 0.4)
        return np.zeros((n, 2), np.float32)


class Audio:
    """aplay (to the board) and arecord (from the board) in two threads."""
    def __init__(self, card, rate, ring_in, ring_out, source):
        self.card, self.rate = card, rate
        self.ring_in, self.ring_out, self.source = ring_in, ring_out, source
        self.running = False
        self.procs = []
        self.monitor = None
        self.monitor_on = False

    def _alsa(self, prog, dev):
        return [prog, '-q', '-D', dev, '-t', 'raw', '-f', 'S16_LE',
                '-r', str(self.rate), '-c', '2', '--buffer-time=100000']

    def start(self):
        dev = 'hw:%d,0' % self.card
        self.play = subprocess.Popen(self._alsa('aplay', dev), stdin=subprocess.PIPE)
        self.rec = subprocess.Popen(self._alsa('arecord', dev), stdout=subprocess.PIPE)
        self.procs = [self.play, self.rec]
        if self.source.kind == 'Мікрофон ПК':
            self.source.mic = subprocess.Popen(self._alsa('arecord', 'default'), stdout=subprocess.PIPE)
            self.procs.append(self.source.mic)
        self.running = True
        threading.Thread(target=self._play_loop, daemon=True).start()
        threading.Thread(target=self._rec_loop, daemon=True).start()

    def stop(self):
        self.running = False
        for p in self.procs + ([self.monitor] if self.monitor else []):
            try:
                p.terminate()
            except Exception:
                pass
        self.procs, self.monitor, self.source.mic = [], None, None

    def set_monitor(self, on):
        """Listen to the output of the board on the speakers of the PC."""
        self.monitor_on = on
        if on and self.running and self.monitor is None:
            self.monitor = subprocess.Popen(self._alsa('aplay', 'default'), stdin=subprocess.PIPE)
        if not on and self.monitor is not None:
            self.monitor.terminate()
            self.monitor = None

    def _play_loop(self):
        while self.running:
            x = self.source.block(BLOCK)
            self.ring_in.push(x)
            pcm = (np.clip(x, -1, 1) * 32767).astype('<i2').tobytes()
            try:
                self.play.stdin.write(pcm)
                self.play.stdin.flush()
            except (BrokenPipeError, ValueError):
                break

    def _rec_loop(self):
        while self.running:
            data = self.rec.stdout.read(BLOCK * 4)
            if not data:
                break
            x = np.frombuffer(data, '<i2').astype(np.float32).reshape(-1, 2) / FULL_SCALE
            self.ring_out.push(x)
            if self.monitor is not None:
                try:
                    self.monitor.stdin.write(data)
                except (BrokenPipeError, ValueError):
                    self.monitor = None


class Board(QtCore.QObject):
    """The buttons of the board over the UART and the state the program sends back."""
    state = QtCore.pyqtSignal(str) if hasattr(QtCore, 'pyqtSignal') else QtCore.Signal(str)

    def __init__(self, port):
        super().__init__()
        self.ser = None
        self.open(port)

    def open(self, port):
        if self.ser:
            self.ser.close()
            self.ser = None
        if serial is None:
            return False
        try:
            self.ser = serial.Serial(port, 115200, timeout=0.1)
        except Exception:
            return False
        threading.Thread(target=self._reader, args=(self.ser,), daemon=True).start()
        return True

    def send(self, ch):
        if self.ser:
            self.ser.write(ch.encode())

    def _reader(self, ser):
        buf = b''
        while self.ser is ser:
            try:
                buf += ser.read(64)
            except Exception:
                break
            while b'\n' in buf:
                line, buf = buf.split(b'\n', 1)
                text = line.decode(errors='replace').strip()
                if text:
                    self.state.emit(text)


def spectrum_db(x, rate, nfft):
    """Averaged spectrum (Welch, Hann window), dB re full-scale sine."""
    win = np.hanning(nfft)
    seg = [x[i:i + nfft] for i in range(0, len(x) - nfft + 1, nfft // 2)]
    if not seg:
        return None, None
    p = np.mean([np.abs(np.fft.rfft(s * win)) ** 2 for s in seg], 0)
    amp = 2 * np.sqrt(p) / win.sum()
    f = np.fft.rfftfreq(nfft, 1 / rate)
    return f, 20 * np.log10(np.maximum(amp, 1e-7))


class Window(QtWidgets.QMainWindow):
    def __init__(self):
        super().__init__()
        self.setWindowTitle('ЛР5: спектр звуку на вході й виході системи')
        card, rate = find_card()
        self.card, self.rate = card, rate or 8000
        self.ring_in = Ring(self.rate * 2)
        self.ring_out = Ring(self.rate * 2)
        self.source = Source(self.rate)
        self.audio = None
        self.shots_dir = None

        pg.setConfigOptions(antialias=True)
        central = QtWidgets.QWidget()
        self.setCentralWidget(central)
        lay = QtWidgets.QHBoxLayout(central)

        # ---- controls
        ctl = QtWidgets.QVBoxLayout()
        box = QtWidgets.QGroupBox('Плата')
        f = QtWidgets.QFormLayout(box)
        self.lbl_dev = QtWidgets.QLabel()
        f.addRow('Пристрій:', self.lbl_dev)
        self.btn_find = QtWidgets.QPushButton('Знайти знову')
        self.btn_find.clicked.connect(self.refind)
        f.addRow(self.btn_find)
        ctl.addWidget(box)

        box = QtWidgets.QGroupBox('Сигнал на вхід (ПК → плата)')
        f = QtWidgets.QFormLayout(box)
        self.cb_src = QtWidgets.QComboBox()
        self.cb_src.addItems(['Тон', 'Два тони (L / R)', 'Сума двох тонів', 'Білий шум',
                              'Свіп 20 Гц - fs/2', 'WAV-файл', 'Мікрофон ПК'])
        self.cb_src.currentTextChanged.connect(self.src_changed)
        f.addRow('Джерело:', self.cb_src)
        self.sp_f1 = QtWidgets.QDoubleSpinBox(decimals=0, maximum=24000, value=500, suffix=' Гц')
        self.sp_f2 = QtWidgets.QDoubleSpinBox(decimals=0, maximum=24000, value=3000, suffix=' Гц')
        self.sp_f1.valueChanged.connect(lambda v: setattr(self.source, 'f1', v))
        self.sp_f2.valueChanged.connect(lambda v: setattr(self.source, 'f2', v))
        f.addRow('Частота 1:', self.sp_f1)
        f.addRow('Частота 2:', self.sp_f2)
        self.sl_amp = QtWidgets.QSlider(QtCore.Qt.Orientation.Horizontal, minimum=1, maximum=100, value=40)
        self.sl_amp.valueChanged.connect(lambda v: setattr(self.source, 'amp', v / 100))
        f.addRow('Рівень:', self.sl_amp)
        self.btn_wav = QtWidgets.QPushButton('Вибрати WAV…')
        self.btn_wav.clicked.connect(self.pick_wav)
        f.addRow(self.btn_wav)
        ctl.addWidget(box)

        box = QtWidgets.QGroupBox('Відображення')
        f = QtWidgets.QFormLayout(box)
        self.cb_ch = QtWidgets.QComboBox()
        self.cb_ch.addItems(['Лівий', 'Правий'])
        f.addRow('Канал:', self.cb_ch)
        self.cb_nfft = QtWidgets.QComboBox()
        self.cb_nfft.addItems(['1024', '2048', '4096', '8192'])
        self.cb_nfft.setCurrentText('4096')
        f.addRow('Точок FFT:', self.cb_nfft)
        self.chk_log = QtWidgets.QCheckBox('Логарифмічна шкала частот')
        self.chk_log.toggled.connect(self.set_log)
        f.addRow(self.chk_log)
        self.chk_mon = QtWidgets.QCheckBox('Слухати вихід плати на ПК')
        self.chk_mon.toggled.connect(lambda on: self.audio and self.audio.set_monitor(on))
        f.addRow(self.chk_mon)
        ctl.addWidget(box)

        box = QtWidgets.QGroupBox('Кнопки плати (UART)')
        f = QtWidgets.QFormLayout(box)
        self.ed_port = QtWidgets.QLineEdit('/dev/ttyUSB1')
        self.ed_port.editingFinished.connect(lambda: self.board.open(self.ed_port.text()))
        f.addRow('Порт:', self.ed_port)
        row = QtWidgets.QHBoxLayout()
        self.btn_k0 = QtWidgets.QPushButton('KEY0\nзапис')
        self.btn_k1 = QtWidgets.QPushButton('KEY1\nвідтворення')
        self.btn_flt = QtWidgets.QPushButton('SW0\nфільтр')
        for b, ch in ((self.btn_k0, '0'), (self.btn_k1, '1'), (self.btn_flt, 'f')):
            b.clicked.connect(lambda _=False, c=ch: self.board.send(c))
            row.addWidget(b)
        f.addRow(row)
        self.lbl_state = QtWidgets.QLabel('—')
        self.lbl_state.setStyleSheet('font-weight: bold; font-size: 14pt')
        f.addRow('Стан плати:', self.lbl_state)
        ctl.addWidget(box)

        self.btn_run = QtWidgets.QPushButton('Старт')
        self.btn_run.setCheckable(True)
        self.btn_run.setMinimumHeight(40)
        self.btn_run.toggled.connect(self.run)
        ctl.addWidget(self.btn_run)
        self.lbl_info = QtWidgets.QLabel()
        self.lbl_info.setWordWrap(True)
        ctl.addWidget(self.lbl_info)
        ctl.addStretch(1)
        w = QtWidgets.QWidget()
        w.setLayout(ctl)
        w.setFixedWidth(300)
        lay.addWidget(w)

        # ---- plots
        glw = pg.GraphicsLayoutWidget()
        lay.addWidget(glw, 1)
        self.p_spec = glw.addPlot(row=0, col=0, colspan=2, title='Спектр: вхід (синій) і вихід (червоний)')
        self.p_spec.setLabel('bottom', 'Частота', 'Гц')
        self.p_spec.setLabel('left', 'Рівень', 'дБ FS')
        self.p_spec.showGrid(x=True, y=True, alpha=0.3)
        self.p_spec.setYRange(-110, 0)
        self.p_spec.addLegend()
        self.c_in = self.p_spec.plot(pen=pg.mkPen('#3b82f6', width=1.5), name='вхід')
        self.c_out = self.p_spec.plot(pen=pg.mkPen('#ef4444', width=1.5), name='вихід')

        self.p_tf = glw.addPlot(row=1, col=0, colspan=2, title='Вихід − вхід (АЧХ обробки на платі)')
        self.p_tf.setLabel('bottom', 'Частота', 'Гц')
        self.p_tf.setLabel('left', 'Різниця', 'дБ')
        self.p_tf.showGrid(x=True, y=True, alpha=0.3)
        self.p_tf.setYRange(-70, 10)
        self.c_tf = self.p_tf.plot(pen=pg.mkPen('#16a34a', width=1.5))

        self.p_win = glw.addPlot(row=2, col=0, title='Сигнал на вході')
        self.p_wout = glw.addPlot(row=2, col=1, title='Сигнал на виході')
        for p in (self.p_win, self.p_wout):
            p.setYRange(-1, 1)
            p.setLabel('bottom', 'Час', 'мс')
            p.showGrid(x=True, y=True, alpha=0.3)
        self.c_win = self.p_win.plot(pen=pg.mkPen('#3b82f6'))
        self.c_wout = self.p_wout.plot(pen=pg.mkPen('#ef4444'))

        self.board = Board(self.ed_port.text())
        self.board.state.connect(self.on_state)
        self.board_state = ''

        self.timer = QtCore.QTimer(self, interval=100)
        self.timer.timeout.connect(self.update_plots)
        self.timer.start()
        self.show_device()
        self.src_changed(self.cb_src.currentText())
        self.resize(1400, 900)

    # ---------------------------------------------------------------- actions
    def show_device(self):
        if self.card is None:
            self.lbl_dev.setText('не знайдено (плата не підключена або програма не запущена)')
        else:
            self.lbl_dev.setText('карта %d, %d Гц, стерео 16 біт' % (self.card, self.rate))
        for sp in (self.sp_f1, self.sp_f2):
            sp.setMaximum(self.rate / 2)
        self.p_spec.setXRange(0, self.rate / 2)
        self.p_tf.setXRange(0, self.rate / 2)

    def refind(self):
        if self.btn_run.isChecked():
            self.btn_run.setChecked(False)
        card, rate = find_card()
        self.card = card
        if rate:
            self.rate = rate
            self.ring_in, self.ring_out = Ring(rate * 2), Ring(rate * 2)
            self.source = Source(rate)
            self.source.kind = self.cb_src.currentText()
            self.source.f1, self.source.f2 = self.sp_f1.value(), self.sp_f2.value()
            self.source.amp = self.sl_amp.value() / 100
        self.show_device()

    def src_changed(self, kind):
        self.source.kind = kind
        self.sp_f1.setEnabled(kind in ('Тон', 'Два тони (L / R)', 'Сума двох тонів'))
        self.sp_f2.setEnabled(kind in ('Два тони (L / R)', 'Сума двох тонів'))
        self.btn_wav.setEnabled(kind == 'WAV-файл')
        if self.btn_run.isChecked() and kind == 'Мікрофон ПК':
            self.btn_run.setChecked(False)
            self.btn_run.setChecked(True)

    def pick_wav(self):
        fn, _ = QtWidgets.QFileDialog.getOpenFileName(self, 'WAV-файл', os.path.expanduser('~'), 'WAV (*.wav)')
        if not fn:
            return
        w = wave.open(fn)
        if w.getsampwidth() != 2:
            QtWidgets.QMessageBox.warning(self, 'WAV', 'Потрібен 16-бітний WAV')
            return
        if w.getframerate() != self.rate:
            QtWidgets.QMessageBox.information(
                self, 'WAV', 'Частота файлу %d Гц, плати %d Гц: файл буде звучати з іншою швидкістю.'
                % (w.getframerate(), self.rate))
        self.source.wav = w
        self.btn_wav.setText(os.path.basename(fn))

    def set_log(self, on):
        for p in (self.p_spec, self.p_tf):
            p.setLogMode(x=on)
            p.setXRange(np.log10(20) if on else 0, np.log10(self.rate / 2) if on else self.rate / 2)

    def run(self, on):
        if on:
            if self.card is None:
                self.refind()
            if self.card is None:
                self.btn_run.setChecked(False)
                return
            self.audio = Audio(self.card, self.rate, self.ring_in, self.ring_out, self.source)
            self.audio.start()
            self.audio.set_monitor(self.chk_mon.isChecked())
            self.btn_run.setText('Стоп')
        else:
            if self.audio:
                self.audio.stop()
            self.audio = None
            self.btn_run.setText('Старт')

    # ---------------------------------------------------------------- plots
    def update_plots(self):
        if not self.btn_run.isChecked():
            return
        ch = self.cb_ch.currentIndex()
        nfft = int(self.cb_nfft.currentText())
        xi = self.ring_in.get()[:, ch]
        xo = self.ring_out.get()[:, ch]
        f, si = spectrum_db(xi, self.rate, nfft)
        _, so = spectrum_db(xo, self.rate, nfft)
        if f is None:
            return
        if self.chk_log.isChecked():
            f, si, so = f[1:], si[1:], so[1:]
        self.c_in.setData(f, si)
        self.c_out.setData(f, so)
        tf = np.where(si > -80, so - si, np.nan)          # only where the input has signal
        self.c_tf.setData(f, tf, connect='finite')
        n = int(self.rate * 0.02)                          # last 20 ms
        t = np.arange(n) * 1000 / self.rate
        self.c_win.setData(t, xi[-n:])
        self.c_wout.setData(t, xo[-n:])
        rin = 20 * np.log10(max(np.sqrt(np.mean(xi ** 2)), 1e-7))
        rout = 20 * np.log10(max(np.sqrt(np.mean(xo ** 2)), 1e-7))
        self.lbl_info.setText('RMS вхід: %.1f дБ FS\nRMS вихід: %.1f дБ FS\nПередано: %.1f с'
                              % (rin, rout, self.ring_in.total / self.rate))

    def on_state(self, text):
        self.board_state = text
        colors = {'REC': '#dc2626', 'PLAY': '#16a34a', 'IDLE': '#6b7280',
                  'LIVE': '#2563eb', 'LIVE FILTER': '#9333ea'}
        self.lbl_state.setText(text)
        self.lbl_state.setStyleSheet('font-weight: bold; font-size: 14pt; color: %s' % colors.get(text, '#000'))

    # ---------------------------------------------------------------- demos
    def shot(self, name):
        if self.shots_dir:
            os.makedirs(self.shots_dir, exist_ok=True)
            self.grab().save(os.path.join(self.shots_dir, name + '.png'))

    def run_steps(self, steps):
        """steps = [(delay_ms, action), ...]: action is a function or a picture name"""
        t = 0
        for delay, action in steps:
            t += delay
            if isinstance(action, str):
                QtCore.QTimer.singleShot(t, lambda n=action: self.shot(n))
            else:
                QtCore.QTimer.singleShot(t, action)

    def demo(self, kind):
        src = self.cb_src.setCurrentText
        if kind == 'record':
            self.run_steps([
                (500,   lambda: (src('Тон'), self.btn_run.setChecked(True))),
                (4000,  'tone_idle'),                       # the program waits: no output
                (500,   lambda: self.board.send('0')),      # KEY0: record 10 s
                (6000,  'record'),
                (6000,  lambda: src('Білий шум')),          # the recording is over
                (3000,  'noise_idle'),
                (500,   lambda: self.board.send('1')),      # KEY1: play 10 s
                (6000,  'play'),
                (6000,  'after_play')])
        elif kind == 'live':
            self.run_steps([
                (500,   lambda: (src('Білий шум'), self.btn_run.setChecked(True))),
                (5000,  'noise'),
                (500,   lambda: self.board.send('f')),      # filter on
                (5000,  'noise_lpf'),
                (500,   lambda: src('Сума двох тонів')),
                (5000,  'tones_lpf'),
                (500,   lambda: self.board.send('f')),      # filter off
                (5000,  'tones')])

    def closeEvent(self, e):
        if self.audio:
            self.audio.stop()
        e.accept()


if __name__ == '__main__':
    app = QtWidgets.QApplication(sys.argv)
    w = Window()
    w.show()
    args = sys.argv[1:]
    if '--source' in args:
        w.cb_src.setCurrentText(args[args.index('--source') + 1])
    for opt, sp in (('--f1', w.sp_f1), ('--f2', w.sp_f2)):
        if opt in args:
            sp.setValue(float(args[args.index(opt) + 1]))
    w.shots_dir = args[args.index('--shots') + 1] if '--shots' in args else None
    if '--start' in args:
        w.btn_run.setChecked(True)
    if '--demo' in args:
        w.demo(args[args.index('--demo') + 1])
    sys.exit(app.exec())
