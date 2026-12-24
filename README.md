# The UI library that Leech uses

`pkg/ui` and `pkg/abi` of [Blood](https://github.com/anomalyco/blood) v0.0.22 (`0d07ddcf89721ce27cff19f8a346029fc0f28937`), with the changes that Leech needs on top. `git log` on this branch has one commit for each:

- **WGSL materials on Linux.** The wgpu backend can register materials, as the Metal backend can with MSL. The liquid map and the 3D view need them.
- **HLSL materials on Windows.** The same for Direct3D 12. `blood_win_register_material` compiles the shader with the `d3dcompiler_47.dll` of the system. It returns 0 when a shader does not compile, and the slot then draws as a plain quad. Building this file needs Clang 19 or later for `#embed`.
- **System libraries only from System32.** `shcore.dll`, `uiautomationcore.dll` and `d3dcompiler_47.dll` are never searched for next to the program.
- **Right clicks and the Menu key.** Every desktop host sends right clicks to `on_input`. The Menu key arrives as Shift+F10.
- **Fonts from memory on Windows.** `blood_win_register_font` draws a face with the bytes of a font file. It can also replace the faces of the system.
- **The icon of the program on Windows.** The window shows the icon with ID 1 of the program.
- **Drawing goes on while a window moves on Windows.** Moving, resizing and the system menu no longer stop the program until the user lets go.

The HLSL materials, System32 and the right clicks are by Nour Eddine Hamaidi, from [HenkDz/leech](https://github.com/HenkDz/leech) (MIT License).

`git diff 35acb67 -- pkg` on this branch is the whole change. To move to a newer Blood, replace the two folders and apply those commits again. When Blood has custom materials on Linux and Windows and sends right clicks, Leech can use Blood directly and this branch can go.
