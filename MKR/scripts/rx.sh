#!/bin/bash
# Receive window: set up the board's USB-UART and print everything it sends
PORT=${1:-/dev/ttyUSB1}
stty -F "$PORT" 115200 cs8 -cstopb -parenb raw -echo
echo "== RX: cat $PORT  (115200 8N1), Ctrl+C to stop"
cat "$PORT"
