#!/bin/sh
# Developer tool. Rebuild on x86_64 Linux with GCC 14, GNU binutils 2.44 (PE support), LLVM 19, Python 3.
set -eu
cd "$(dirname "$0")"
src=$PWD
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
cd "$temp"
# Generate linker import libraries from public Win32 exports. No SDK files redistributed.
imports() {
  dll="$1"
  shift
  printf 'LIBRARY %s.dll\nEXPORTS\n' "$dll" > "$dll.def"
  for sym in "$@"; do
    echo "$sym" >> "$dll.def"
    printf '.globl %s\n%s: ret\n' "$sym" "$sym"
  done > "$dll.s"
  as --64 "$dll.s" -o stub.o
  objcopy -O pe-x86-64 stub.o stub.obj
  ld -mi386pep --dll --no-insert-timestamp --entry 0 -o "$dll.dll" "$dll.def" stub.obj --out-implib "$dll.a"
}
imports kernel32 GetModuleHandleA ExitProcess Sleep
imports user32 CreateWindowExA UpdateWindow DestroyWindow
imports d3d11 D3D11CreateDeviceAndSwapChain
gcc -std=c11 -Wall -Wextra -Werror -Os -mabi=ms -maccumulate-outgoing-args -mno-red-zone -ffreestanding \
  -fno-stack-protector -fno-asynchronous-unwind-tables -fno-ident -fPIC -S "$src/graphics-check.c" -o check.s
python3 "$src/coff.py" check.s check.obj
ld -mi386pep --subsystem console --entry probe_start --no-insert-timestamp --dynamicbase --nxcompat -s \
   -o "$src/../Resources/GraphicsCheck.exe" check.obj d3d11.a user32.a kernel32.a
chmod 644 "$src/../Resources/GraphicsCheck.exe"
