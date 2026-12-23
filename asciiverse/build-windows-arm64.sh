#!/bin/sh
# Windows ARM64 build, cross-compiled on x86-64 Linux (Ubuntu, with fpc
# 3.2.2 to bootstrap). Free Pascal 3.2 has no aarch64-win64 target, so
# this builds the pinned Free Pascal development compiler's aarch64-win64
# cross compiler and RTL from source (theasciiverse/supernova's and
# gearhead-2's route), with llvm-mingw's clang as its assembler and
# llvm-mingw's windres for the icon. It then builds the game, the av start
# program (asciiverse/launcher.pas) and Lua 5.1.5 as lua5.1.dll, which the
# game loads at run time as on x86-64 (upstream ships that DLL for x86-64
# only). The data files (drl.wad, core.wad) do not depend on the platform:
# the workflow takes them from the x86-64 Windows build.
#   sh asciiverse/build-windows-arm64.sh
# Leaves out-arm64/drl.exe (the game), out-arm64/launcher/drl.exe and
# out-arm64/lua5.1.dll. Everything it downloads is pinned by commit or
# sha256.
set -eu
cd "$(dirname "$0")/.."
FPC_COMMIT=d0a14166f127024ea86ab11db6027a0163c67a76
LLVM_MINGW=llvm-mingw-20261202-ucrt-ubuntu-22.04-x86_64
LLVM_MINGW_SHA256=a6e2251b0e80035795726afe6b8f5be7c095826ff28434188ce18c4b82f0802b
LUA_SHA256=2640fc56a795f29d28ef15e13c34a47e223960b0240e8cb0a82d9b0738695333
VALKYRIE_TAG=$(sed -n 's/^VALKYRIE_TAG=//p' asciiverse/build.sh)
top=$PWD
b=$top/out-arm64/build
out=$top/out-arm64
mkdir -p "$b/bin" "$out/launcher"

# llvm-mingw: clang, windres and the ARM64 Windows C runtime
lm=$b/$LLVM_MINGW
if [ ! -x "$lm/bin/clang" ]; then
  curl -fsSL --retry 5 -o "$b/llvm-mingw.tar.xz" \
    "https://github.com/mstorsjo/llvm-mingw/releases/download/20261202/$LLVM_MINGW.tar.xz"
  echo "$LLVM_MINGW_SHA256  $b/llvm-mingw.tar.xz" | sha256sum -c -
  tar -C "$b" -xJf "$b/llvm-mingw.tar.xz"
fi
# Free Pascal looks for the assembler as aarch64-win64-clang, and for
# clang and windres themselves
printf '#!/bin/sh\nexec "%s" --target=aarch64-pc-windows-gnu "$@"\n' "$lm/bin/clang" > "$b/bin/aarch64-win64-clang"
chmod 755 "$b/bin/aarch64-win64-clang"
ln -sf "$lm/bin/clang" "$b/bin/clang"
ln -sf "$lm/bin/aarch64-w64-mingw32-windres" "$b/bin/windres"
export PATH="$b/bin:$PATH"

# the Free Pascal development compiler, aarch64-win64 cross compiler and RTL
fpcdir=$b/fpc
if ! ls "$fpcdir"/lib/fpc/*/ppcrossa64 >/dev/null 2>&1; then
  rm -rf "$b/fpc-src" && mkdir -p "$b/fpc-src"
  git -C "$b/fpc-src" init -q
  git -C "$b/fpc-src" fetch -q --depth 1 https://gitlab.com/freepascal.org/fpc/source.git "$FPC_COMMIT"
  git -C "$b/fpc-src" checkout -q FETCH_HEAD
  make -C "$b/fpc-src" -j"$(nproc)" crossall CPU_TARGET=aarch64 OS_TARGET=win64 FPC=ppcx64 OPT=-gl- >/dev/null
  make -C "$b/fpc-src" crossinstall CPU_TARGET=aarch64 OS_TARGET=win64 FPC=ppcx64 INSTALL_PREFIX="$fpcdir" >/dev/null
fi
ppcdir=$(ls -d "$fpcdir"/lib/fpc/*/ | head -1)
# -n skips the system's fpc.cfg; -Sgic is what that sets for 3.2's builds
ppc() { "${ppcdir}ppcrossa64" -Twin64 -n -Sgic "-Fu${ppcdir}units/aarch64-win64/*" -O2 -Xs -v0 "$@"; }

# ChaosForge's engine, as asciiverse/build.sh takes it
v=$top/../fpcvalkyrie
if [ ! -d "$v/.git" ]; then
  git clone -q https://github.com/chaosforgeorg/fpcvalkyrie.git "$v"
fi
git -C "$v" checkout -q -f "$VALKYRIE_TAG"
git -C "$v" apply "$top/asciiverse/fpcvalkyrie.patch"

mkdir -p "$b/units" "$b/launcher-units"
ppc src/drl.pas -FE"$out" -FU"$b/units" -Fu"$v/src" -Fu"$v/libs" -Fusrc -Fisrc
ppc asciiverse/launcher.pas -FU"$b/launcher-units" -o"$out/launcher/drl.exe"

# Lua 5.1.5 as lua5.1.dll
if [ ! -f "$b/lua-5.1.5.tar.gz" ]; then
  curl -fsSL --retry 5 -o "$b/lua-5.1.5.tar.gz" https://www.lua.org/ftp/lua-5.1.5.tar.gz
fi
echo "$LUA_SHA256  $b/lua-5.1.5.tar.gz" | sha256sum -c -
rm -rf "$b/lua-5.1.5" && tar -C "$b" -xzf "$b/lua-5.1.5.tar.gz"
(cd "$b/lua-5.1.5/src" &&
  "$lm/bin/aarch64-w64-mingw32-clang" -O2 -DLUA_BUILD_AS_DLL -shared -s -o "$out/lua5.1.dll" \
    $(ls *.c | grep -v -E '^(lua|luac|print)\.c$') 2>/dev/null)

for f in "$out/drl.exe" "$out/launcher/drl.exe" "$out/lua5.1.dll"; do
  file "$f"
  # Windows' own DLLs only
  ! "$lm/bin/llvm-objdump" -p "$f" | sed -n 's/^[[:space:]]*DLL Name: //p' |
    grep -v -i -E '^(kernel32|user32|shell32|advapi32|oleaut32|api-ms-win-.*)\.dll$'
done
