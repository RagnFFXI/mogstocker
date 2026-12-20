# plugin/: the native part of Mog Stocker's game-style window

`mogstocker_nui.lua` draws the window with the [nui](https://github.com/jintawk/nui) library, which uses the
game's own window frame and font. nui is C++, so it has to be built into one 32-bit DLL first. Until that
DLL exists, `//ms ui` shows the plain window instead, so nothing depends on this step.

```
 plugin/
 ├─ nui/                  the nui library, copied unchanged (version in nui/VERSION, BSD 3-Clause, see nui/LICENSE)
 ├─ MogStockerModule.cpp  the whole native side: the library's entry points under this addon's name
 ├─ exports.def           the one function the DLL exports (luaopen__mogstocker)
 ├─ build.bat             builds libs\_mogstocker.dll on Windows
 └─ build.sh              the same, for an MSYS2 / Unix shell
```

## Build it (Linux, or Windows through MSYS2)

On Linux (this is how 0.11.0's DLL was built, on Debian/Ubuntu with GCC 13):

```
sudo apt install g++-mingw-w64-i686
sh plugin/build.sh                     # or NUI_OUT=/some/where/_mogstocker.dll sh plugin/build.sh
```

The build gives no warnings. To check the result: `file libs/_mogstocker.dll` says `PE32 ... Intel 80386`, its only
imports are `KERNEL32.dll` and `msvcrt.dll`, its one export is `luaopen__mogstocker`, and
`strings libs/_mogstocker.dll | grep NUI-TAG` prints the nui version and tree hash it was built from (for 1.2.10:
`6d85d2de...2d76`, the same as nui's own `RELEASES` file).

## Build it (Windows)

1. Install [MSYS2](https://www.msys2.org/). In its **MSYS2 MinGW 32-bit** shell run:
   `pacman -S mingw-w64-i686-gcc`
2. Either work from that shell (`sh plugin/build.sh`), or add `C:\msys64\mingw32\bin` to your PATH and run
   `plugin\build.bat` from a normal command prompt.
3. The result is `libs\_mogstocker.dll` in the addon folder. It must be the **32-bit** build (`-m32`);
   the game is a 32-bit process.
4. `//lua reload mogstocker`, then `//ms ui status`: it should say `window: nui`, with nui's own one-line
   description of the hook (live, waiting, or blocked).

Rebuilding later: the game keeps a loaded DLL locked. Build to another path (`set NUI_OUT=C:\temp\_mogstocker.dll`),
`//lua unload mogstocker`, copy the file over `libs\`, then load the addon again.

## What it does and does not do (read 2026-12-20, nui 1.2.10)

`plugin/nui/` is byte for byte the `src/` folder of nui's tag `v1.2.10` (checked with `diff -r`). nui is at 1.3.1
upstream; moving to it means replacing `plugin/nui/` with the newer copy, so it waits for the player's go-ahead.
What the code itself does, from reading it and the DLL's import table:

| | |
|---|---|
| Files | Reads only (`CreateFile` with `GENERIC_READ`): the game's own art and fonts from the FFXI install, and pictures an addon asks for. Writes no file |
| Network | None: no socket, HTTP or URL function is imported or looked up |
| The game | Finds the game's renderer in `FFXiMain.dll` by a byte pattern and patches that one call (`UiHook/UiHook.h`), in executable memory of its own. If the pattern is not found it patches nothing |
| Other addons | Shares the hook and a texture cache with other nui addons (such as chronicle) through two named shared-memory blocks. Different nui versions are built to work side by side (nui's `docs/abi.md`) |
| Lua | Finds Windower's Lua functions by name in `LuaCore.dll` / `lua51.dll`; it does not link Lua |



- It patches the game's renderer call so nui can draw over the frame; nui's own documentation says it
  fails closed (if the code it expects is not there, it draws nothing and does not patch).
- It draws only. It reads no packets and sends none; all clicks, dragging and scrolling are handled in Lua.
- It is native code that runs inside the game's process, built from about 4,400 lines of C++ that were not
  written for this project. Read it, or have someone you trust read it, before you load a DLL you built.

## If it does not work

- `//ms ui status` prints why nui is not in use. The usual reasons are: no DLL in `libs\`, a 64-bit DLL,
  or the hook still waiting (it retries by itself for a while after the game starts).
- `//ms ui backend texts` always uses the plain window.
