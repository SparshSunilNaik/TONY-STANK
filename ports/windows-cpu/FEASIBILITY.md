# Windows CPU port: feasibility

Question: can the existing Godot game run on Windows with every game pixel drawn by the CPU, or does it need a new renderer?

**Decision: keep Godot.** The game runs on Mesa's LLVMpipe through Godot's own Compatibility renderer. Once its geometry is trimmed for that renderer it is playable, so there is no second engine to write and all flight, combat, audio and settings code stays shared.

## Test machine

Windows 11 Home (build 26200), Intel Core i7-13700HX (16 cores, 24 threads), 16 GB RAM, 1920×1200 display. No graphics driver, BIOS or security setting was changed. The baseline is commit `3ba8934`.

## Unmodified game, Low preset, 960×540, editor build

| Renderer | Downtown | Street | Notes |
|---|---|---|---|
| **LLVMpipe 26.3.2**, Compatibility | **8.2 fps** | **7.5 fps** | No GPU engine used by the process |
| Lavapipe 26.3.2, Forward+ | 6.9 fps | 5.8 fps | Vulkan on the CPU |
| Lavapipe 26.3.2, Mobile | 6.7 fps | not measured | |
| Microsoft WARP, Forward+ | 5.0 fps | 4.2 fps | About 14 busy threads |
| Microsoft WARP, Mobile | 2.5 fps | 2.3 fps | Corrupted pixels in the window |

LLVMpipe was fastest and is also the simplest to ship: three DLLs beside the game, no launcher, no environment variables, nothing installed.

## Where the time goes

LLVMpipe shades pixels on all cores but prepares triangles on one. An isolated test with 60,000 triangles measured:

| Work | Time |
|---|---|
| Vertices only (off screen, or facing away) | 4 to 5 ms |
| Triangles facing the camera | 16 to 20 ms, even when smaller than a pixel |
| The same, plus a four-split sun shadow | 49 ms |

Limiting LLVMpipe to 8 threads did not slow the game measurably. The unmodified scene submits 350,000 to 430,000 triangles, so the port needs a geometry budget, not fewer pixels.

## Obstacle: Mesa refuses the engine's window

Godot sets a window's pixel format twice. Windows drivers accept the repeat; Mesa rejects it and Godot reports that OpenGL is unavailable. `opengl32_shim.c` is a small forwarding DLL that accepts a repeat of the format already set. The engine itself is the official, unmodified build.

## What the port changes

The macOS build is unaffected: everything below sits behind `Lean.on`, which is set by the `windows_cpu` export feature, by a software OpenGL adapter, or by the `--cpu` argument.

| Area | On the CPU renderer |
|---|---|
| Armor | One skinned mesh per suit with fewer sides on round parts: about 27,000 triangles become 7,000. A test keeps every part within 2.5 cm and every colour present |
| City | Same 328 blocks and collisions. Hidden blocks are skipped, street furniture is drawn only nearby, landmarks always in full |
| Traffic | Same cars on the same timetable. Only the nearest are drawn |
| Lighting | Sun shadow and glow only on High. The hangar keeps its key light's shadow. Wingmen have no thruster lights |
| Shaders | Same sources with cheaper branches, converted to the colour space the Compatibility renderer expects |
| Loading | Each shader is drawn once behind the loading fade, so it does not stall in flight |
| Resolution | The 3D view is drawn smaller and enlarged. Menus and HUD stay at window resolution. Settings and the frame-rate readout show the real 3D size |

Flight, landing, combat, damage, audio and input code is shared and still runs at 120 Hz.

City generation runs on one worker thread instead of all of them. Godot 4.8 marks its cached GDScript operators ready before filling them in, so parallel generation called a null function about once in a hundred launches. One thread takes 0.9 s.

`nvapi_stub.c` builds an empty `nvapi64.dll` that sits beside the game. Without it, Godot saves a profile for the game in the NVIDIA driver's settings on every PC that has one, although this build never uses the GPU.

## Final measurements

Packaged game, same machine, frame cap off, 10 seconds per scene. Flights circle over the city. "Drawn at" is the real 3D resolution. Menus and HUD are at window resolution.

Default Low preset, 1600×900 window, drawn at 800×450:

| Scene | Average fps | Median ms | 95% ms | 99% ms | Worst ms |
|---|---|---|---|---|---|
| Main menu | 33.7 | 27.8 | 31.0 | 33.3 | 517 |
| Rooftop hover | 38.0 | 26.2 | 28.4 | 29.3 | 34 |
| Street flight | 39.5 | 25.0 | 27.9 | 29.5 | 31 |
| Overdrive | 33.2 | 29.9 | 32.4 | 34.1 | 34 |
| Dense city | 38.1 | 25.7 | 30.9 | 32.9 | 34 |
| Through the Halo | 41.1 | 24.4 | 27.2 | 32.2 | 35 |
| Thunderstorm | 30.9 | 32.2 | 34.7 | 36.2 | 39 |
| Midnight | 32.6 | 30.5 | 32.8 | 34.0 | 36 |
| Flock | 30.8 | 31.6 | 34.6 | 36.0 | 271 |
| Helmet view, overdrive | 31.8 | 31.3 | 34.0 | 35.2 | 36 |
| Training combat | 34.7 | 29.0 | 31.6 | 33.1 | 34 |

The two large worst frames happen once per session: when the menu first appears, and shortly after the flock is first called.

| Drawn at | Settings | Street | Overdrive | Flock |
|---|---|---|---|---|
| 640×360 | Low detail | 57.6 fps | 48.5 fps | 40.4 fps |
| 960×540 | Low detail | 41.6 fps | 36.9 fps | 31.7 fps |
| 1200×675 | Medium preset | 29.9 fps | 26.7 fps | 25.1 fps |
| 1280×720 | Low detail | 31.1 fps | 28.4 fps | 25.9 fps |
| 1600×900 | High preset | 14.5 fps | 14.4 fps | 13.5 fps |
| 1920×1080 | Low detail | 18.0 fps | 16.9 fps | 16.1 fps |

**Long run.** 1,008 seconds cycling every flight scene and both modes, six laps: no crash, no error, and no scene more than 0.7 fps slower on the last lap than on the first. Object and node counts stayed level. Private memory peaked at 942 MB, and at 1,190 MB in shorter runs. It used about 8 of 24 logical cores on average. Temperatures were not measured.

**CPU only.** The game reports `llvmpipe` as its renderer, and Windows listed no GPU engine for the process in any run. Windows itself still uses the GPU to put the finished window on the screen.
