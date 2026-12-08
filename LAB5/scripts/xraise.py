#!/usr/bin/env python3
"""Ask the window manager to activate (raise + focus) an X11 window: xraise.py 0xWINDOWID
Sends _NET_ACTIVE_WINDOW with source indication 2 (pager), which KWin/Mutter honour."""
import ctypes, sys
x = ctypes.cdll.LoadLibrary('libX11.so.6')
x.XOpenDisplay.restype = ctypes.c_void_p
x.XOpenDisplay.argtypes = [ctypes.c_char_p]
x.XInternAtom.restype = ctypes.c_ulong
x.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
x.XDefaultRootWindow.restype = ctypes.c_ulong
x.XDefaultRootWindow.argtypes = [ctypes.c_void_p]

class XClientMessageEvent(ctypes.Structure):
    _fields_ = [('type', ctypes.c_int), ('serial', ctypes.c_ulong), ('send_event', ctypes.c_int),
                ('display', ctypes.c_void_p), ('window', ctypes.c_ulong), ('message_type', ctypes.c_ulong),
                ('format', ctypes.c_int), ('data', ctypes.c_long * 5)]
class XEvent(ctypes.Union):
    _fields_ = [('xclient', XClientMessageEvent), ('pad', ctypes.c_long * 24)]

x.XSendEvent.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_long, ctypes.POINTER(XEvent)]
dpy = x.XOpenDisplay(None)
win = int(sys.argv[1], 16)
root = x.XDefaultRootWindow(dpy)
ev = XEvent()
ev.xclient.type = 33                       # ClientMessage
ev.xclient.send_event = 1
ev.xclient.window = win
ev.xclient.message_type = x.XInternAtom(dpy, b'_NET_ACTIVE_WINDOW', 0)
ev.xclient.format = 32
ev.xclient.data[0] = 2                     # source: pager
ev.xclient.data[1] = 0                     # CurrentTime
mask = (1 << 19) | (1 << 20)               # SubstructureRedirect | SubstructureNotify
x.XSendEvent(dpy, root, 0, mask, ctypes.byref(ev))
x.XRaiseWindow = x.XRaiseWindow; x.XRaiseWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
x.XRaiseWindow(dpy, win)
x.XFlush.argtypes = [ctypes.c_void_p]; x.XFlush(dpy)
