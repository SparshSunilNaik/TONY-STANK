<div align="center">

<img src="docs/images/banner.jpg" alt="TONY STANK. The suit fits. The name doesn't. A blue armored figure streaks over a city at sunset." width="100%">

<br><br>

![Version 0.1.0](https://img.shields.io/badge/version-0.1.0-F2934B?style=flat-square)
![macOS on Apple Silicon](https://img.shields.io/badge/macOS-Apple_Silicon-1F3FA8?style=flat-square&logo=apple&logoColor=white)
![Windows x64, drawn on the CPU](https://img.shields.io/badge/Windows_x64-CPU_rendered-8C4A2F?style=flat-square)
![Made with Godot 4.8](https://img.shields.io/badge/made_with-Godot_4.8-478CBF?style=flat-square&logo=godotengine&logoColor=white)
![Offline, single player](https://img.shields.io/badge/offline-single_player-3A3F5C?style=flat-square)

**A powered-armor flight game about one very good evening above the city.**

[Flight](#flight) · [Modes](#two-ways-to-fly) · [The Rookery](#the-rookery) · [The city](#the-city) · [Controls](#controls) · [Install](#install-and-play) · [Performance](#performance) · [Credits](#credits)

</div>

---

The sun is going down. You are standing on a rooftop 196 meters up, in a suit that hums when you breathe.

Press **F**. The thrusters catch. The roof falls away, and the whole city is suddenly *below* you.

Lean forward. Hold the boost a little longer than is sensible. Somewhere past six hundred kilometers an hour the air gives up with a crack, the skyline smears into gold, and there is nothing left to do but pick a gap between two towers and mean it.

<img src="docs/images/flyby.jpg" alt="Kestrel boosting over downtown, with the ring tower on the left and the suspension bridge on the right" width="100%">

## Flight

Flying is the point. Everything else in the game exists to give you somewhere to do it.

At low speed the suit goes where you push it, so you can hover beside a window or settle onto a ledge. As you speed up it starts to carve: it banks into turns, carries its momentum, and asks you to think a street ahead.

<table>
<tr>
<td width="50%" valign="top"><img src="docs/images/takeoff.jpg" alt="Taking off from the home rooftop"><br><b>Lift</b><br>Straight up off the pad, thrusters lit.</td>
<td width="50%" valign="top"><img src="docs/images/overdrive.jpg" alt="Banking hard over the park at 643 km/h"><br><b>Overdrive</b><br>Keep holding boost and the suit breaks into overdrive with a shockwave.</td>
</tr>
<tr>
<td width="50%" valign="top"><img src="docs/images/street.jpg" alt="Hovering between buildings above an avenue"><br><b>Thread</b><br>Drop between the buildings and follow the avenues.</td>
<td width="50%" valign="top"><img src="docs/images/landing.jpg" alt="Landing on one knee in a burst of sparks"><br><b>Land</b><br>Touch down softly, or hold descend all the way for the one-knee version.</td>
</tr>
</table>

- **Hover, cruise, boost, overdrive, brake.** Each one handles differently.
- **Any flat roof is a landing pad.** The river is not.
- **Two flight styles.** Casual keeps you steady. Advanced keeps more of your momentum.
- **A short first-flight tutorial** teaches each move as you make it.

## Two ways to fly

<table>
<tr>
<td width="50%" valign="top"><img src="docs/images/halo.jpg" alt="Hovering near the ring tower at golden hour"></td>
<td width="50%" valign="top"><img src="docs/images/combat.jpg" alt="Fighting training drones, with target markers and an incoming bolt"></td>
</tr>
<tr>
<td valign="top"><h3>Free Flight</h3>The whole city, no enemies and unlimited energy. No timer, no score. Go and look at things.</td>
<td valign="top"><h3>Training</h3>Waves of drones that grow as you clear them, with heavier units from wave three. Boosting drains your energy here, so speed becomes a choice. Accuracy and wave times are tracked, and there are three difficulty levels.</td>
</tr>
</table>

You carry two weapons. The **pulse** is quick and light. The **lance** charges while you hold it, then lets go all at once.

## The Rookery

Four armors live in the hangar. Choose one from the menu, or switch in the middle of a flight with a suit call.

<table>
<tr>
<td width="25%"><img src="docs/images/suit-kestrel.jpg" alt="Kestrel, in cobalt, ivory and copper"></td>
<td width="25%"><img src="docs/images/suit-bastion.jpg" alt="Bastion, broad and heavily plated in olive and brass"></td>
<td width="25%"><img src="docs/images/suit-swift.jpg" alt="Swift, slim, in white and teal"></td>
<td width="25%"><img src="docs/images/suit-nightjar.jpg" alt="Nightjar, dark with violet lights"></td>
</tr>
<tr>
<td valign="top"><h3>Kestrel</h3><b>Standard</b><br><br><i>The one that started it. Balanced, honest, and happiest at full throttle.</i></td>
<td valign="top"><h3>Bastion</h3><b>Heavy</b><br><br><i>A flying wall. Slow to turn, hard to stop, and it hits like a dropped safe.</i></td>
<td valign="top"><h3>Swift</h3><b>Light</b><br><br><i>All wing, no patience. The quickest off the pad and the sharpest through a gap.</i></td>
<td valign="top"><h3>Nightjar</h3><b>Stealth</b><br><br><i>Matte plates and a whisper of thrust. Drones notice it late.</i></td>
</tr>
</table>

| | Kestrel | Bastion | Swift | Nightjar |
|:--|:-:|:-:|:-:|:-:|
| **Cruise** | 173 km/h | 151 km/h | 202 km/h | 180 km/h |
| **Boost** | 414 km/h | 360 km/h | 461 km/h | 403 km/h |
| **Overdrive** | 702 km/h | 619 km/h | **785 km/h** | 684 km/h |
| **Agility** | 1.00 | 0.68 | **1.35** | 1.15 |
| **Armor** | 100 | **190** | 65 | 80 |
| **Pulse damage** | 14 | **24** | 10 | 13 |
| **Lance damage** | 90 | **170** | 65 | 120 |
| **Noise** | 1.00 | 1.25 | 0.90 | **0.40** |

<sub>These are the design values the game uses. Lower noise means drones notice you later.</sub>

### Call the flock

Press **G** and the other three armors come and fly with you.

<img src="docs/images/flock.jpg" alt="All four armors flying together toward the setting sun" width="100%">

## The city

An original waterfront city of 328 blocks, with a river, a park and a far bank to cross to. Cars stop at the lights, aircraft and an airship pass overhead, and most of the skyline is close enough to touch.

<table>
<tr>
<td width="50%" valign="top"><img src="docs/images/bridge.jpg" alt="The suspension bridge over the river"></td>
<td width="50%" valign="top"><img src="docs/images/park.jpg" alt="The park, its glass conservatory and long evening shadows"></td>
</tr>
</table>

**Worth finding:** Halo Tower, whose ring you can fly through. The Meridian Spire. The twin towers and the bridge between them. The clock tower, the stadium, the construction crane, the park conservatory, and the pier with its big wheel.

### Eight skies

<table>
<tr>
<td width="25%" align="center"><img src="docs/images/sky-golden.jpg" alt="Golden hour"><br>Golden hour</td>
<td width="25%" align="center"><img src="docs/images/sky-sunrise.jpg" alt="Sunrise"><br>Sunrise</td>
<td width="25%" align="center"><img src="docs/images/sky-day.jpg" alt="Clear day"><br>Day</td>
<td width="25%" align="center"><img src="docs/images/sky-blue.jpg" alt="Blue hour"><br>Blue hour</td>
</tr>
<tr>
<td width="25%" align="center"><img src="docs/images/sky-midnight.jpg" alt="Midnight"><br>Midnight</td>
<td width="25%" align="center"><img src="docs/images/sky-rain.jpg" alt="Rain"><br>Rain</td>
<td width="25%" align="center"><img src="docs/images/sky-storm.jpg" alt="Thunderstorm"><br>Storm</td>
<td width="25%" align="center"><img src="docs/images/sky-fog.jpg" alt="Fog"><br>Fog</td>
</tr>
</table>

### Three ways to see it

<img src="docs/images/helmet.jpg" alt="The view from inside the helmet, with speed, altitude and heading on the visor" width="100%">

- **Chase** follows behind the suit and widens as you speed up.
- **Helmet** puts you behind the visor, with speed, altitude and heading in view.
- **Cinematic** picks its own angles along your path.

Camera distance, shake and motion effects can all be turned down.

## Controls

| Action | Key |
|:--|:--|
| Move, fly where you look | <kbd>W</kbd> <kbd>A</kbd> <kbd>S</kbd> <kbd>D</kbd> and mouse |
| Take off or land | <kbd>F</kbd> |
| Climb | <kbd>Space</kbd> |
| Descend | <kbd>C</kbd> or <kbd>Ctrl</kbd> |
| Boost, or run on the ground | <kbd>Shift</kbd>, held longer for overdrive |
| Brake | <kbd>X</kbd> |
| Pulse | Left click |
| Charged lance | Hold right click or <kbd>E</kbd> |
| Lock target | <kbd>Q</kbd> |
| Change camera | <kbd>V</kbd> |
| Suit call | <kbd>Tab</kbd> |
| Call the flock | <kbd>G</kbd> |
| Return to the last safe spot | <kbd>R</kbd> |
| Pause and free the mouse | <kbd>Esc</kbd> |

Keys can be changed in **Settings › Controls**. Gamepad controls are mapped but have not been tried on real hardware.

## Install and play

TONY STANK runs on macOS, and on 64-bit Windows without needing a graphics card. There is no ready-made download yet, so for now you build it yourself. It only takes a few commands.

### macOS

**1. Get the tools.** Install [Godot 4.8](https://godotengine.org/download), open it once, and add the macOS export template from **Editor › Manage Export Templates**.

**2. Build the app.** Replace `godot` with the path to your copy if it is not on your command line, for example `/Applications/Godot.app/Contents/MacOS/Godot`.

```sh
git clone https://github.com/SparshSunilNaik/TONY-STANK.git
cd TONY-STANK && mkdir -p build
godot --headless --path . --import
godot --headless --path . --export-release "macOS" "build/TONY STANK.app"
```

**3. Fly.** Double-click **TONY STANK** in the `build` folder, or move it to Applications first. Choose **Free Flight**, press <kbd>F</kbd>, then hold <kbd>W</kbd> and <kbd>Shift</kbd>.

> [!NOTE]
> The app is not notarized by Apple. If a copy reaches your Mac over the internet, macOS will block it the first time. If you trust where it came from, allow it in **System Settings › Privacy & Security**.

### Windows, without a graphics card

The Windows version draws everything on the processor. It is the same game, engine and flight code, rendered through [Mesa LLVMpipe](https://docs.mesa3d.org/drivers/llvmpipe.html) with lighter geometry, shadows and glow.

**1. Build it.** You need Git and Python 3.10 or newer.

```bat
git clone https://github.com/SparshSunilNaik/TONY-STANK.git
cd TONY-STANK
python ports\windows-cpu\build.py
```

The script downloads pinned, checksum-verified tools into a `toolchain` folder beside the repository. It installs nothing on the system.

**2. Extract it.** Unpack all of `build\windows-cpu\TONY-STANK-v0.1.0-windows-x64-cpu.zip`. The game needs the files next to it.

**3. Fly.** Open **TONY STANK.exe** and choose **Free Flight**. If it feels slow, choose **Low** in **Settings › Graphics**, then lower **Render scale** or use a smaller window.

> [!NOTE]
> The game is not digitally signed, so Windows SmartScreen may warn the first time. Continue only if you built it yourself or trust where it came from.

[How the CPU renderer works and why it was chosen](ports/windows-cpu/FEASIBILITY.md)

<details>
<summary><b>Run from source, run the tests, or regenerate the sounds</b></summary>

<br>

```sh
godot --path .                          # play without building an app
GODOT=/path/to/Godot tests/run.sh       # run every test
python3 tools/synth_audio.py            # regenerate the sound files
```

| Folder | What lives there |
|:--|:--|
| `scripts/player` | Flight, landing and recovery |
| `scripts/suit` | The four armors and how they move |
| `scripts/city`, `scripts/world` | The city, skies and hangar |
| `scripts/combat` | Weapons, drones and training waves |
| `scripts/ui`, `scripts/camera`, `scripts/audio` | Menus, HUD, views and sound |
| `ports/windows-cpu` | Windows build script and CPU rendering notes |
| `tests` | Automated tests |

</details>

## System requirements

| | macOS | Windows |
|:--|:--|:--|
| **Tested on** | MacBook Air M4, 24 GB memory, macOS 27.2 | One laptop: Intel Core i7-13700HX, 16 GB memory, Windows 11 |
| **Not tested** | Other Apple Silicon Macs. Intel Macs, though the app includes them | Windows 10 and other processors. Fewer cores will be slower |
| **Graphics** | Drawn by the GPU | Drawn by the CPU. No graphics card needed |
| **Free memory** | Not measured | About 1.5 GB |
| **Disk space** | About 145 MB | About 170 MB |
| **Internet** | Not needed to play | Not needed to play |

## Performance

### macOS

Measured in the built app on the M4 MacBook Air above, using the default Medium settings. The display limits the game to 60 frames per second, so 60 is the ceiling here.

| Scene | Resolution | Average | Slowest 1% of frames |
|:--|:-:|:-:|:-:|
| 11 city viewpoints, camera still | 2560 × 1600 | 60 fps | 17 ms |
| Training combat | 1600 × 900 | 60.0 fps | 17 ms |
| Overdrive across the city | 1600 × 900 | 59.7 fps | 22–25 ms |

A steady 60 fps is about 16.7 ms per frame. At full speed an occasional frame takes longer, up to 31 ms in these runs. Each sample lasted from under a second to about twelve seconds, so they say nothing about heat or long sessions.

### Windows, on the CPU

Measured in the packaged game on the laptop above, using the default Low settings. The city is drawn at 800 × 450 and enlarged to a 1600 × 900 window. Menus and HUD stay sharp.

| Scene | Average | Slowest 1% of frames |
|:--|:-:|:-:|
| Street flight | 39.5 fps | 30 ms |
| Over the dense city | 38.1 fps | 33 ms |
| Training combat | 34.7 fps | 33 ms |
| Overdrive across the city | 33.2 fps | 34 ms |
| Midnight | 32.6 fps | 34 ms |
| Thunderstorm | 30.9 fps | 36 ms |
| With the flock | 30.8 fps | 36 ms |

These are averages over ten seconds, not a locked 30. Medium runs at about 25–30 fps and High at about 14. A 17-minute run finished without errors or slowing down. Temperatures were not measured. [All measurements](ports/windows-cpu/FEASIBILITY.md#final-measurements)

## Tests

All **98 checks pass** on both macOS and Windows.

| Area | Checks | Covers |
|:--|:-:|:--|
| Flight | 31 | Takeoff, hover, boost, braking, landing, recovery, high-speed collisions |
| City | 8 | City generation, rooftops, overdrive runs into downtown |
| Combat | 18 | Pulse, lance, drones, waves |
| Whole game | 22 | Menus, both modes, pausing, suits, cameras, flock, settings, key changes |
| CPU rendering | 19 | Same city, collisions, traffic and armor shapes as the full renderer |

Both built games were also launched and flown by a scripted pilot, from takeoff to landing and through a training wave.

## Known limitations

- Most testing has relied on automated checks and a scripted pilot. Mouse and trackpad feel, sound balance, fullscreen and long sessions still need more time in human hands.
- Gamepads and Intel Macs are untested. Windows has been tested on one PC.
- On Windows the city looks softer than on a Mac. Sun shadows and glow appear only on High, and street detail and traffic are drawn only nearby.
- On Windows, Free Flight takes about ten seconds to load. The first menu and the first call to the flock can each cause a brief stall.
- Traffic does not cross the bridge.
- The low edges around rooftops are not solid.
- The hangar is a backdrop for the menu. You cannot walk around in it.

## Credits

**TONY STANK** is a personal, noncommercial passion project by [SparshSunilNaik](https://github.com/SparshSunilNaik).

The armors, city, drones, sounds and music are original and generated by code in this repository. No outside models, textures or recordings were used.

| Third-party work | By | License |
|:--|:--|:--|
| [Godot Engine](https://godotengine.org) | Juan Linietsky, Ariel Manzur and Godot contributors | [MIT](https://godotengine.org/license) |
| [Mesa 3D](https://mesa3d.org) with [LLVM](https://llvm.org), in the Windows build | Mesa and LLVM contributors | [MIT and others](https://docs.mesa3d.org/license.html), [Apache 2.0 with LLVM exceptions](https://llvm.org/LICENSE.txt) |
| [Chakra Petch](https://fonts.google.com/specimen/Chakra+Petch) typeface | Cadson Demak | [SIL Open Font License 1.1](assets/fonts/ChakraPetch-OFL.txt) |

Every image on this page is a real capture from the game. Some are cropped, and the title and shading on the top banner were added afterward.

<sub>TONY STANK is an unofficial, independent project. It is not affiliated with, endorsed by or connected to any film studio, comics publisher or toy company.</sub>

<div align="center">
<br>

***The suit fits. The name doesn't.***

</div>
