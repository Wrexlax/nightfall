#!/bin/bash
# build.sh <moonlight-common-c src dir> <out>
S=$1
gcc -O1 -g -w -DLC_POSIX -DHAS_SOCKLEN_T -I$S -I$S/../enet/include -I$S/../nanors -I$S/../nanors/deps/obl \
  harness.c $S/RtpVideoQueue.c $S/VideoDepacketizer.c $S/rswrapper.c $S/ByteBuffer.c $S/LinkedBlockingQueue.c stubs.c -o $2 2>&1 | grep -v "^/usr/bin/ld: warning" | head -40
