#!/bin/bash
# shot.sh NAME : run term_demo.py NAME in a konsole window and screenshot that window
cd "$(dirname "$0")/.."
rm -f shots/$1.done
konsole --hide-menubar --hide-tabbar -p TerminalColumns=110 -p TerminalRows=34 \
  -e python3 scripts/term_demo.py $1 &
K=$!
for i in $(seq 1 400); do [ -f shots/$1.done ] && break; sleep 1; done
sleep 1
spectacle -b -n -a -o "$PWD/shots/$1.png"
sleep 2
kill $K 2>/dev/null
ls -la shots/$1.png
