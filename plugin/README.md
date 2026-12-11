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

## What it does and does not do

- It patches the game's renderer call so nui can draw over the frame; nui's own documentation says it
  fails closed (if the code it expects is not there, it draws nothing and does not patch).
- It draws only. It reads no packets and sends none; all clicks, dragging and scrolling are handled in Lua.
- It is native code that runs inside the game's process, built from about 4,400 lines of C++ that were not
  written for this project. Read it, or have someone you trust read it, before you load a DLL you built.

## If it does not work

- `//ms ui status` prints why nui is not in use. The usual reasons are: no DLL in `libs\`, a 64-bit DLL,
  or the hook still waiting (it retries by itself for a while after the game starts).
- `//ms ui backend texts` always uses the plain window.
