# The UI library that Leech uses on Linux

`pkg/ui` and `pkg/abi` of [Blood](https://github.com/anomalyco/blood) v0.0.22 (`0d07ddcf89721ce27cff19f8a346029fc0f28937`), and one change on top: the wgpu backend can register WGSL materials, as the Metal backend can with MSL. Leech needs that for its liquid map and its 3D view.

`git diff HEAD~1` on this branch is the whole change. To move to a newer Blood, replace the two folders and apply that commit again. When Blood has Linux materials of its own, Leech can use Blood directly and this branch can go.
