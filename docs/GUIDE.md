# Guide

## What motion matching is

Usually a character has some animations and a chart of which one follows which: stand, start, walk, run, turn left, turn right, stop. Someone draws that chart, and every new move makes it bigger.

Motion matching has no chart. It has recordings, some minutes of a person who runs about. Ten times a second it asks: *in which moment of the recordings did the actor stand as my character stands now, and then
go where my player wants to go?* It goes on from that moment. Starts, stops and sharp turns come from the recordings by themselves.

Each frame of a recording is described by 27 numbers: where the path goes in the next second and which way the actor looks on it, where the feet are, how fast feet and hips move. The search compares these numbers.

Four things make it a game character:

1. **The goal point.** A point follows the stick smoothly. It answers in the same way every time, so a game can count on it. The character is never farther from it than `follow_most`.
2. **Fading.** After a jump to another moment, the difference between the two poses is kept and made to fade away. Only one recording is read at a time.
3. **Feet.** Recordings are never exactly as fast as the character. A foot that stands is held, and the leg is bent to reach it.
4. **Time.** Everything counts in seconds: 30, 60 or 120 frames a second give the same way.

## A character on your screen

`runner.body` and the script `scr_demo_things` of the demo are one example: a mesh whose corners know their bones, `write_skin`, and a shader. That is the fastest way.

To put things on bones, use `bone_matrix`:

```gml
matrix_set(matrix_world, hero.bone_matrix("RightWrist"));
vertex_submit(sword, pr_trianglelist, -1);
matrix_set(matrix_world, matrix_build_identity());
```

## With a character of GMglTF

Any skinned `.glb`, or a VRM character:

```gml
// Create
database = motion_database_load("run.motion");
hero = motion_controller_create(database);
model = gltf_load_included("hero.glb", GltfAxes.ZUpLeftHanded, 0);
pose = gltf_pose_create(model);
fit = motion_retarget_create(hero, gltf_model_info(model).nodes, motion_map_mixamo());

// Step. Speeds in the size of the recorded actor
hero.update(delta_time / 1000000, vx / fit.size, vy / fit.size);
fit.update();
for (var _i = 0; _i < array_length(fit.used); _i++)
{
    var _b = fit.used[_i], _t = _b * 4;
    gltf_pose_set_rotation(pose, _b, fit.turns[_t], fit.turns[_t + 1], fit.turns[_t + 2], fit.turns[_t + 3]);
}
gltf_pose_set_translation(pose, fit.hips_bone, fit.hips[0], fit.hips[1], fit.hips[2]);

// Draw
placement = matrix_build(hero.x * fit.size, hero.y * fit.size, hero.z, 0, 0, hero.yaw, 1, 1, 1);
```

Bones that the map leaves out, such as fingers, stay at rest against their parents. The skeleton should rest with its feet on the ground and look to +y.

## With GMOzz

GMOzz plays animations of its own and has no function that takes a pose from outside, so a controller can't move a GMOzz character directly. What works is the other way: use the animations that you
have there as recordings. `ozz_joints_write` gives matrices; put them into arrays for `motion_clip_from_matrices`.

## Your own database

```gml
var _run = motion_bvh_load("run.bvh"), _stand = motion_bvh_load("stand.bvh");
database = motion_database_build([_run, _stand.cut(120, 900)], { mirror: true, info: "Who recorded it, and its licence" });
motion_database_save(database, "my.motion");
```

- **Record everything the player can ask for:** standing, walking, running, starts, stops, turns of all sizes, both ways. `mirror` doubles what you have.
- **Cut away** the actor's resting pose and walks to the start.
- **All clips need the same skeleton.**
- If the character answers too late, make `respond` smaller. If feet slip, make it larger, or add recordings of quick turns.
- If it does something odd, show `clip_name()` and `frame` on the screen: that moment of the recordings is where to look, and perhaps to cut.

`tools/bake/bake.js` makes `run.motion` with Node: it runs the extension's own GML, so no GameMaker is needed.

## The motion that comes with it

`run.motion` is made from **100STYLE** by Ian Mason, Sebastian Starke and Taku Komura (the styles Neutral and Rushed), <https://zenodo.org/records/8127870>, under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). You may use it in games you sell; name it in your credits, for example:

> Motion data: 100STYLE by Ian Mason, Sebastian Starke and Taku Komura, CC BY 4.0, changed

It is also in the file itself: `database.info`.
