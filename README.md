# Clipper external build

The formula builds the last [Clipper 6.x release](https://sourceforge.net/projects/polyclipping/files/clipper_ver6.4.2.zip/download),
6.4.2, and verifies its SHA-256 before extraction. A generated CMake driver
builds the upstream C++ source as a DLL.

Run `cmake --preset windows-debug` and `cmake --build --preset windows-debug`
from a Visual Studio developer prompt with CMake and Ninja. Use
`windows-release` for Release. The `xp-debug` and `xp-release` presets use
32-bit MinGW targeting MSVCRT. Set `CLIPPER_JOBS` to limit nested Ninja jobs.

The `clipper_build` target stages the DLL, import library,
`include/clipper/clipper.hpp`, and the MSVC Debug linker PDB in the matching
Windows storage profile. CMake consumers can link `clipper::clipper`.
The previous Visual Studio project and sources are in `_collection`.
