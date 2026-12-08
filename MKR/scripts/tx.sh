#!/bin/bash
# Transmit window: send the first command, then leave a shell for more:
#   printf '%s' '$1,12,34;' > /dev/ttyUSB1
PORT=${PORT:-/dev/ttyUSB1}
CMD=${1:-'$2,5;'}
echo "== TX to $PORT (115200 8N1). Send more with:  printf '%s' '\$1,12,34;' > $PORT"
echo "\$ printf '%s' '$CMD' > $PORT"
printf '%s' "$CMD" > "$PORT"
exec bash -i
