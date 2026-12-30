#!/bin/bash
# Build the jarvispad daemon (macOS) and the xinput9_1_0.dll (Windows, via mingw-w64)
set -euo pipefail
cd "$(dirname "$0")/.."
command -v swiftc >/dev/null || { echo "swiftc not found — install Xcode Command Line Tools: xcode-select --install"; exit 1; }
command -v x86_64-w64-mingw32-gcc >/dev/null || { echo "mingw-w64 not found — brew install mingw-w64"; exit 1; }
mkdir -p build
echo "building daemon..."
swiftc -O src/jarvispad.swift -o build/jarvispad
echo "building DLL..."
x86_64-w64-mingw32-gcc -shared -O2 -D_WIN32_WINNT=0x0601 -o build/xinput9_1_0.dll src/xinput9_1_0.c -lws2_32
echo "building tester (optional)..."
x86_64-w64-mingw32-gcc -O2 -o build/test_xinput.exe src/test_xinput.c
echo "OK — artifacts in build/"
