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
