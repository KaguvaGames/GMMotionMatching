# Functions of GMMotionMatching

Space everywhere: **z is up**, a character with yaw 0 **looks to +y**, places are in metres. Yaw is in degrees and grows against the clock, seen from above. Turns are quaternions in the order
x, y, z, w. That is GameMaker's usual 3D, and GMglTF's `GltfAxes.ZUpLeftHanded`.

A function that can't do its work gives `undefined` (or `false`), and `motion_last_error()` says why. Wrong input never stops the game.

## Clips: recorded motion

| Function | What it does |
|---|---|
| `motion_bvh_load(filename, [scale], [z_up])` | Reads motion capture. `scale` 0.01 is for files in centimetres. `z_up`: the file is z up already |
| `motion_bvh_parse(text, [name], [scale], [z_up])` | The same from a string |
| `motion_clip_from_matrices(name, bones, fps, frames, [root])` | A clip from anything that gives matrices: the animations of a model, a physics body. `bones`: array of `{ name, parent }`. `frames`: for each frame an array with 16 numbers for each bone, as `matrix_build` gives them. `root`: the name of the hips |
| `new MotionClip(name, bones, fps, frames)` | From your own numbers. `bones`: array of `{ name, parent, offset: [x, y, z] }`, parents first, the hips are number 0. A frame: x, y, z of the hips, then x, y, z, w of every bone against its parent |

A `MotionClip` has `name`, `bones`, `rate` (frames a second), `frames`, and gives new clips:

| | |
|---|---|
| `clip.cut(from, to)` | Only these frames, without `to` |
| `clip.resample(fps)` | Another number of frames a second |
| `clip.mirror()` | Left and right changed. Bones are paired by their names: `left` / `right`, `l_` / `r_`, `_l` / `_r`, `.l` / `.r` |

## Databases: motion to choose from

| Function | What it does |
|---|---|
| `motion_database_build(clips, [options])` | Makes a database. All clips need the same bones. Slow: do it once, with your tools, and save it |
| `motion_database_save(database, filename)`, `motion_database_save_buffer(database)` | Saves it. A game that loads a saved database needs no `.bvh` |
| `motion_database_load(filename)`, `motion_database_load_buffer(buffer)` | Loads it |

| Option | Without it | Meaning |
|---|---|---|
| `rate` | 30 | Frames a second in the database |
| `left_foot`, `right_foot` | looked for | Names of the toes |
| `mirror` | false | Every clip a second time with left and right changed |
| `info` | "" | A text that stays in the file: where the motion comes from |
| `weight_feet`, `weight_speed`, `weight_path`, `weight_way` | 1, 1, 1, 1.5 | What matters more in a search: the feet's places, all speeds, the path ahead, where it looks along the path |
| `smooth` | 0.2 | Seconds: how calm the point under the hips is |

A `MotionDatabase` has `count` (frames), `rate` (of them a second), `clips` (`{ name, start, count }`), `bones`, `info`, and

| | |
|---|---|
| `database.bone(name)` | Its number, or -1. Capitals don't count |
| `database.search(query, [keep], [best], [cost])` | The frame that is nearest to 27 numbers: `[frame, cost]`. Above 3000 frames it looks at every second one, then at the neighbours of the best. The controller does this for you |
| `database.destroy()` | Frees its memory |

## Controllers: characters

`motion_controller_create(database, [x], [y], [yaw])` gives a `MotionController`. Any number of them can share a database.

| | |
|---|---|
| `c.update(seconds, vx, vy, [look])` | Every frame. `vx`, `vy`: where the player wants to go, in metres a second. `look`: the yaw to look at while it goes there; without it, it looks where it goes |
| `c.teleport(x, y, [yaw])` | Somewhere else, at once |
| `c.wanted_at(seconds)`, `c.matched_at(seconds)` | `[x, y, yaw]` of the path that is asked for, and of the recording that plays, 0 to 1 s ahead |
| `c.clip_name()` | The recording that plays |
| `c.bone_matrix(bone)` | A matrix for `matrix_set`: something in its hand. `bone`: a number or a name |
| `c.write_skin(array, at)` | 12 numbers for each bone, three rows of a matrix, for a shader: from a mesh made on the resting skeleton (no turns, hips at 0, 0, 0) into the room |
| `c.write_pose(buffer, offset)` | 40 bytes for each bone: place, turn and size against its parent, as `f32` |

What comes out of `update`: `x`, `y`, `z`, `yaw`; `pose` (turns against the parents), `turns` and `places` (in the room), `hips` (seen from x, y, z and yaw); `goal`, the point that follows the stick;
`feet_down`; `frame`, `cost`, `jumps`, `searches`.

| Setting | Without it | Meaning |
|---|---|---|
| `search_every` | 0.1 | Seconds between two searches. A sudden other wish is answered at once |
| `respond`, `respond_turn` | 0.27, 0.20 | Seconds until half of a change of speed or direction is done. Smaller = quicker, and farther from what the actor did |
| `blend` | 0.09 | Seconds until half of the difference after a jump in the recordings is gone |
| `follow`, `follow_most` | 0.20, 0.30 | How the character is pulled to its goal point: seconds, and the most metres between them |
| `foot_lock` | true | Standing feet stay where they are |
| `foot_reach` | 0.25 | Metres: a foot that would have to stay behind farther is let go |
| `foot_height` | 0 | Metres: for thick soles |
| `ground` | undefined | `function(x, y)` that gives the height of the floor |

## Other skeletons

| Function | What it does |
|---|---|
| `motion_retarget_create(controller, bones, map)` | Puts the controller's pose on a skeleton with other bones, sizes and resting pose. `bones`: array of `{ name, parent, translation, rotation }` at rest; `gltf_model_info(model).nodes` of GMglTF is one. `map`: `{ our bone: its bone }` |
| `motion_map_vrm()`, `motion_map_mixamo([before])` | Ready maps from the bones of `run.motion` |

A `MotionRetarget` has `update()`, to call after the controller's, and then `turns` (x, y, z, w of each bone against its parent), `hips` (its place against its parent), `hips_bone`, `used` (the numbers of the
bones that move) and `size` (how tall it is against the actor).
