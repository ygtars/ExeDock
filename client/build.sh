#!/bin/bash
cd "$(dirname "$0")"; export PKG_CONFIG_PATH=/opt/homebrew/opt/freerdp/lib/pkgconfig:/opt/homebrew/lib/pkgconfig
F=$(pkg-config --cflags freerdp3 winpr3 2>/dev/null) || F="-I/opt/homebrew/opt/freerdp/include/freerdp3 -I/opt/homebrew/opt/freerdp/include/winpr3"
K="-fobjc-arc -O2 -w -framework Cocoa -framework QuartzCore"
clang $K -o Ilerleme ilerleme.m & clang $K -o Yuz yuz.m $F & clang $K -o Cekirdek cekirdek.m $F -L/opt/homebrew/opt/freerdp/lib -lfreerdp3 -lfreerdp-client3 -lwinpr3 & wait
