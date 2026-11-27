#!/bin/bash
IMG=/tmp/v4.img
DEV=/dev/sde
SIZE=$(stat -c %s $IMG)
CHUNK=$((16*1024*1024))
FULL=$(( SIZE / CHUNK ))
TAIL=$(( SIZE % CHUNK ))
BAD=0
for ((i=0;i<FULL;i++)); do
  a=$(dd if=$DEV bs=$CHUNK skip=$i count=1 iflag=direct 2>/dev/null | sha256sum | cut -d' ' -f1)
  b=$(dd if=$IMG bs=$CHUNK skip=$i count=1 2>/dev/null | sha256sum | cut -d' ' -f1)
  [ "$a" != "$b" ] && { echo "DIFF chunk $i offset $((i*CHUNK))"; BAD=$((BAD+1)); }
done
if [ $TAIL -gt 0 ]; then
  tsec=$(( TAIL / 512 ))
  fsec=$(( FULL * CHUNK / 512 ))
  a=$(dd if=$DEV bs=512 skip=$fsec count=$tsec iflag=direct 2>/dev/null | sha256sum | cut -d' ' -f1)
  b=$(dd if=$IMG bs=512 skip=$fsec count=$tsec 2>/dev/null | sha256sum | cut -d' ' -f1)
  [ "$a" != "$b" ] && { echo "DIFF tail at sector $fsec len $tsec"; BAD=$((BAD+1)); }
fi
echo "chunks=$FULL tail=$TAIL bad=$BAD"
