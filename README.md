# GMMotionMatching

Characters that move like people, without an animation chart. You tell a character where to go; ten times a second it finds the moment in recorded motion that fits best and goes on from there. Every function starts with `motion_`.

![A runner takes a sharp turn on a course above the clouds, with the matched path drawn on the ground](docs/course.jpg)

[The film](docs/course.mp4) (30 seconds): slalom, sharp turns, a stop, on again. No animation was picked by hand. The blue line is the way that is asked for, the orange one is the recording that fits.

- **Runs, stops and turns** come from recordings by themselves. No states, no transitions to draw.
- **Answers the stick:** a goal point that behaves the same way every time, and a character that is never far from it.
- **No jumps to be seen:** what differs after a change fades away in a tenth of a second.
- **Feet stay where they stand**, on flat ground and on slopes.
- **Motion included:** six minutes of standing, walking, running, stepping sideways and changes of pace, free to use in games you sell (CC BY 4.0, name its makers).
- **Your own motion:** `.bvh` files, or the animations of a model.
- **Other characters:** put the motion on a Mixamo, VRM or any other skeleton.
- **Only GML:** nothing to install, no extension files, all platforms. The same choices everywhere.

```gml
// Create
database = motion_database_load("run.motion");
hero = motion_controller_create(database, x, y, 0);

// Step: where the player wants to go, in metres a second
hero.update(delta_time / 1000000, stick_x * 2.7, stick_y * 2.7);

// Draw, with your 3D camera set
matrix_set(matrix_world, hero.bone_matrix("Head"));
vertex_submit(hat, pr_trianglelist, -1);
```

## With it, and without it

| | An animation chart in plain GML | GMMotionMatching |
|---|---|---|
| Clips to cut and name by hand | one for each start, stop, turn and speed, both ways | 7 long recordings |
| Rules that say when to change | grow with every clip | none |
| A sharp turn at full speed | runs on while the model turns, or needs its own clip | found in the recordings |
| Feet that stand slide (32 s of starts, stops and turns) | 47 cm a second without foot lock | **15 cm a second** |
| Finding the best of 10,841 moments | 171 ms when a loop looks at each | **2.4 ms** |
| One character, everything, each frame | | 1.4 ms running, 1.2 ms with a sharp turn every 0.7 s |

Measured on a Windows PC with the self-test, a VM build; a Mac mini (M1) and the two phones below need less than half: about 0.5 ms a frame. The search looks at every second moment, then at the neighbours of the best, so its answer can be up to 5% worse than the very best one (checked by the self-test). Without a chart of your own to compare with, there is no fair time for the left column's last row.

Use something else when a move must be exactly the same each time, such as an attack: play an ordinary animation for it. And a crowd of hundreds is too much for GML: 24 runners cost 24 times as much as one, about 30 ms a frame on that PC, 12 ms on a Mac mini. There, let the far ones update every second frame.

## How to start

1. Copy the script `GMMotionMatching` into your project, and `run.motion` into its included files.
2. To draw a whole body, look at `MmRunner` in `scr_demo_things`: a mesh, `write_skin`, and the shader `shd_mm_skin`. For models of GMglTF the [guide](docs/GUIDE.md) has the lines you need.
3. Name the motion's makers in your credits, see [LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt).

[All functions](docs/API.md) · [Guide](docs/GUIDE.md): how it works, other characters, your own recordings

## The demo

Open `source/GMMotionMatching_gml/GMMotionMatching.yyp`. **Course** is the film, and the button Camera shows it from four sides. **The moments it finds**: the recorded moments that fit best now as lines, and five of them as figures. **Play**: run yourself, with the keys, a gamepad or a finger. **Feet**: the foot lock on and off side by side, with the measured slide of each. **Crowd**: 24 runners on six courses that cross; the courses are timed so that nobody touches, the extension itself does not avoid collisions.
**Smallest**: a stick figure in 20 lines. "Back to menu" is at the top.

## Tested

| Platform | Result |
|---|---|
| Windows (Direct3D 11) | 237 of 237 checks |
| macOS (Mac mini, M1) | 237 of 237 |
| Linux (Ubuntu 24.04, virtual machine) | 236 of 236 |
| HTML5 (headless Edge, drawn in software) | 237 of 237, 0.94 ms a frame. Not tried: Firefox, Safari, phone browsers |
| iOS simulator (iPhone, iOS 27) | 236 of 236 |
| Android emulator (Android 15, arm64) | 236 of 236 |
| iPhone 13 | 236 of 236, 0.49 ms a frame running, 0.54 ms with a sharp turn every 0.7 s |
| Pixel 9 | 236 of 236, 0.54 ms and 0.58 ms |

The self-test compares the database with numbers worked out by a separate Python program from the recordings (42 frames, at most 0.11 mm apart), the search with a loop over every frame, the skin matrices with GameMaker's own, 30 with 60 and 120 frames a second, and
prints which moments were chosen: the same list on each platform.

236 or 237: the newer demo has one page more. The phones ran one short test each: a warm phone is slower. Not tested: YYC builds, gamepads other than by code.

`GMMOTION_AUTOTEST=1`, or `?autotest=1` in a browser, runs it and quits. `GMMOTION_SHOW=course` saves the film as pictures; `GMMOTION_FILM=side+moments` saves pages without words, as raw pictures (the names are in `demo_films`).

## Files

| | |
|---|---|
| `scripts/GMMotionMatching` | The extension |
| `datafiles/run.motion` | The motion: 10,841 frames, 2.9 MB |
| `tools/bake/bake.js` | Makes `run.motion` from the recordings, with the extension's own GML in Node |
| `tools/make_reference.py`, `make_runner.py`, `gen_project.py` | The test's numbers, the runner's body, the project files |

## Licence

Free to use, also in games you sell. Your game's credits must say "Uses GMMotionMatching by Kaguva". See [LICENSE](LICENSE). The motion has its own line: [LICENSE-THIRD-PARTY.txt](LICENSE-THIRD-PARTY.txt).

If it helps your game, you can support Kaguva on Ko-fi: https://ko-fi.com/kaguva. Never required.
