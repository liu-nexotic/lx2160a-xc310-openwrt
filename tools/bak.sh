#!/bin/sh
dd if=/dev/mtd0 of=/tmp/backup.bin bs=64k 2>/dev/null
ls -la /tmp/backup.bin; md5sum /tmp/backup.bin
