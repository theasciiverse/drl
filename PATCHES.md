# Changes from upstream

This is the Asciiverse packaging of DRL 0.10.13, ChaosForge's roguelike
by Kornel Kisielewicz (code GPL-2.0; art CC BY-SA 4.0, not used here),
for the terminal. The branch `asciiverse` sits on upstream's tag
`0_10_13` (github.com/chaosforgeorg/drl), merged on 2026-12-21; the
engine, fpcvalkyrie, is built from its tag `0_10_13` with
`asciiverse/fpcvalkyrie.patch`.

The game itself is unchanged but for one build fix (below). It runs in
its own console mode (`--console`), which the engine draws through
ncurses on Linux and macOS, and through Free Pascal's video and keyboard
units (the Windows console) on Windows.

## Engine (asciiverse/fpcvalkyrie.patch)

All small and meant to be offered upstream.

- **Centered in bigger terminals.** The curses console told ncurses the
  terminal was exactly 80x25 (resize_term), so the game sat in the top
  left corner of any bigger window. It now keeps the real size and draws
  its 80x25 screen in the middle, moving it when the terminal is resized.
  Upstream's own check for a terminal smaller than 80x25 stays.
- **Settings with the other writable files.** `--write-path` moved the
  saves, scores and logs but not settings.lua, which DRL writes on first
  start next to the binary. With `--write-path` given, settings.lua now
  goes there too, so DRL runs from a read-only install.

- **Builds with Free Pascal 3.2.4.** Its `sysutils` brings a
  `TAnsiStringArray` of its own. `vsteam.pas` and `vstoreinterface.pas`
  use `sysutils` in their implementation, after `vutil` in their
  interface, so the method bodies there named the other type and no
  longer matched their declarations ("function header doesn't match").
  The implementation sections now say `vutil.TAnsiStringArray`. The game's
  `src/dfhof.pas` has the same pattern and the same fix, on our branch.
  Free Pascal 3.2.2 builds either way.

Two earlier changes are upstream's own since 0_10_13: the SDL3 bindings
no longer link X11 on Linux, nor SDL 1.2's libSDLmain on macOS.

## Packaging (new files)

- `asciiverse/build.sh`: fetches fpcvalkyrie at its tag, applies the
  patch, builds drl and drlwad, packs the data into drl.wad and core.wad.
- `asciiverse/drl`, `asciiverse/stage.sh`: av's start script and the
  archive layout. The start script runs `--console --no-sound` and points
  `--write-path` and `--score-path` at `${XDG_DATA_HOME:-~/.local/share}/drl`.
- `asciiverse/launcher.pas`: av's start program on Windows, `drl.exe`
  at the top of the zip, doing what the start script does: it changes
  into `lib\`, runs the game there with `--console --no-sound`, points
  `--write-path` and `--score-path` at `%APPDATA%\drl`, and switches the
  console to code page 437 for DRL's line drawing while the game runs (as
  upstream's `drl_console.bat` does). On Windows the centering above does
  not apply: the engine's Windows console draws the 80x25 screen in the
  top left corner.
- `asciiverse/record-preview.py`: records the catalog preview through
  tmux and asciinema 3: a new game, then a simple marine that fires,
  reloads and explores. Fights are random; the kept take,
  `asciiverse/drl.cast`, is the best of eleven (four kills).
- `asciiverse/nfpm.yaml`: .deb, .rpm and Arch packages (the av layout
  in /usr/lib/drl, /usr/bin/drl linked to its start script).
- `.github/workflows/asciiverse-release.yml`: builds all of it on a
  `v*` tag, Windows x86-64 with Free Pascal from Lazarus (as upstream's CI
  does) and upstream's `ext/windows/lua5.1.dll` (upstream's own CI,
  `ci.yml`, is left as it is).

## Windows ARM64 (from v0.10.13-av.4)

- `asciiverse/build-windows-arm64.sh`: cross-compiles on x86-64 Linux.
  Free Pascal 3.2 has no Windows ARM64 target, so it builds the Free
  Pascal development compiler (3.3.1, pinned by commit) as an
  aarch64-win64 cross compiler from source, bootstrapped by Ubuntu's fpc
  3.2.2, with llvm-mingw's clang as its assembler and llvm-mingw's
  windres for the icon. It builds the game and the start program
  (`asciiverse/launcher.pas`) with it, and Lua 5.1.5 from lua.org's
  source as `lua5.1.dll` (upstream's `ext/windows` has it for x86-64
  only), which the game loads at run time as on x86-64: it exports every
  function fpcvalkyrie's `vlualibrary.pas` looks up. All three import
  only Windows' own DLLs. Downloads are pinned by commit or sha256.
- The workflow's `windows-arm64` job packs them into the x86-64 Windows
  archive in place of its programs and DLL: `drl.wad`, `core.wad`,
  `config.lua` and the rest do not depend on the platform.
- `src/dfplayer.pas`: `TPlayer`'s fields before its first section are
  marked `public`. Free Pascal 3.2 made them public; 3.3 publishes them,
  as the class is compiled in `$M+`, and records and arrays cannot be
  published. Nothing changes for 3.2 builds.
- The macOS archives of this release are those of v0.10.13-av.3,
  unchanged: GitHub's Mac runners were oversubscribed and the release
  changes nothing on the Mac side (`macos-carry` in the workflow).

## Not built

- The graphical (SDL3) version, sound and music.
