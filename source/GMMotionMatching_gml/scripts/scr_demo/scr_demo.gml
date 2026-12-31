// The demo's pages.

#macro DEMO_LINE "Characters that run, stop and turn like recorded people. No animation graph: the best moment is found while you play."

function demo_pages()
{
    return [
        { name: "course", title: "The course", make: function() { return new PageCourse(); } },
        { name: "moments", title: "The moments it finds", make: function() { return new PageMoments(); } },
        { name: "play", title: "Run yourself, over hills", make: function() { return new PagePlay(); } },
        { name: "feet", title: "Feet: with and without the lock", make: function() { return new PageFeet(); } },
        { name: "crowd", title: "A crowd", make: function() { return new PageCrowd(); } },
        { name: "smallest", title: "The smallest example: sticks", make: function() { return new PageSmallest(); } }
    ];
}

/// What the pages with the stage share
function PageStage() : DemoPage() constructor
{
    stage = new MmStage();
    marks = new MmMarks(stage);
    dust = new MmDust();
    seed = 11;
    time = 0;
    eye = [4, -4, 2.4];
    aim = [0, 0, 1];
    buffers = [];
    stage.sun = [-0.62, 0.52, -0.50];
    stage.gold = [2.0, 1.32, 0.86];
    stage.low = [0.80, 0.50, 0.52];
    stage.high = [0.17, 0.20, 0.50];
    stage.haze = 85;
    stage.radius = 9;
    stage.stars = 0.25;
    stage.clouds = 0.7;
    stage.bloom = 0.42;
    stage.bloom_from = 0.80;
    stage.rays = 0.30;
    stage.outside = 0.018;
    static chance = function() { seed = (seed * 16807) mod 2147483647; return seed / 2147483647; };
    static between = function(_a, _b) { return _a + (_b - _a) * chance(); };
    static keep = function(_b) { array_push(buffers, _b); return _b; };
    static mesh_solid = function(_b) { stage.look(-1, 1, 1, 1, 1, 0, 0, 0, 0, true); vertex_submit(_b, pr_trianglelist, -1); };
    static shine = function(_b, _r, _g, _bl) { stage.look(-1, 0.4, 0.4, 0.4, 1, 0, _r, _g, _bl); vertex_submit(_b, pr_trianglelist, -1); };
    static things = function() { };
    static late = function() { };
    static view = function(_dt, _ex, _ey, _ez, _tx, _ty, _tz, _soft = 3)
    {
        var _k = _dt <= 0 ? 1 : 1 - exp(-_soft * _dt), _q = _dt <= 0 ? 1 : 1 - exp(-_soft * 2 * _dt);
        eye[0] = lerp(eye[0], _ex, _k); eye[1] = lerp(eye[1], _ey, _k); eye[2] = lerp(eye[2], _ez, _k);
        aim[0] = lerp(aim[0], _tx, _q); aim[1] = lerp(aim[1], _ty, _q); aim[2] = lerp(aim[2], _tz, _q);
    };
    static draw = function()
    {
        stage.time = time;
        stage.eye = eye;
        stage.target = aim;
        stage.focus = [aim[0], aim[1], 0];
        // the size of the picture that is drawn on: more pixels in a film
        stage.render(surface_get_width(application_surface), surface_get_height(application_surface), method(self, things), method(self, late));
        demo_flat();
        draw_clear(c_black);
        gpu_set_blendenable(false);
        draw_surface_stretched(stage.surfaces[0], 0, 0, DEMO_W, DEMO_H);
        gpu_set_blendenable(true);
    };
    static clean = function() { stage.destroy(); for (var _i = 0; _i < array_length(buffers); _i++) vertex_delete_buffer(buffers[_i]); buffers = []; };
    /// Clouds below
    static heaven = function(_x, _y, _many)
    {
        var _s = new MmShapes();
        for (var _i = 0; _i < _many; _i++)
        {
            var _a = between(0, 360), _d = 22 + 130 * power(chance(), 1.3), _px = _x + dcos(_a) * _d, _py = _y + dsin(_a) * _d, _big = 1.8 + _d * 0.075;
            repeat (3) { var _k = between(0.7, 1.3) * _big; _s.ball(_px + between(-1.6, 1.6) * _big, _py + between(-1.1, 1.1) * _big, -9 + between(-0.4, 0.5) * _big, _k * 1.6, _k * 1.35, _k * 0.6, #ffe6da, #a58ab8, 12, 7); }
        }
        return keep(_s.done());
    };
}

/// The strip of recorded motion with the place where the runner is, and its last jumps
function demo_strip(_runner, _x, _y, _w, _text = "")
{
    var _d = _runner.motion.database, _k = _w / _d.count;
    static _names = { ID: "standing", FW: "walking", TR1: "changes of pace", FR: "running", SR: "sideways" };
    static _cols = [ #6c7cc8, #58a8e0, #56c8b0, #ff8a5c, #f0b050, #9a86e0, #e0709c];
    demo_panel(_x - 14, _y - 34, _x + _w + 14, _y + (_text == "" ? 38 : 60), #0c1024, 0.62);
    for (var _i = 0; _i < array_length(_d.clips); _i++)
    {
        var _c = _d.clips[_i], _p = string_split(_c.name, "_"), _n = _names[$ _p[array_length(_p) - 1]] ?? "", _x0 = _x + _c.start * _k, _x1 = _x + (_c.start + _c.count) * _k - 1;
        draw_set_alpha(0.75);
        draw_set_colour(_cols[_i mod 7]);
        draw_rectangle(_x0, _y, _x1, _y + 9, false);
        draw_set_alpha(1);
        if (_x1 - _x0 > 70) demo_text((_x0 + _x1) / 2, _y + 13, _n, 14, #c8d4f0, fa_center);
    }
    for (var _i = 0; _i < array_length(_runner.hops); _i++)
    {
        var _h = _runner.hops[_i], _a = 1 - (_runner.time - _h.at) / 0.9;
        if (_a <= 0) continue;
        var _x0 = _x + _h.from * _k, _x1 = _x + _h.to * _k, _r = min(26, 6 + abs(_x1 - _x0) * 0.09);
        draw_set_alpha(_a);
        draw_set_colour(#ffd070);
        draw_primitive_begin(pr_trianglestrip);
        for (var _j = 0; _j <= 24; _j++) { var _u = _j / 24, _px = lerp(_x0, _x1, _u), _py = _y - 2 - _r * 4 * _u * (1 - _u); draw_vertex(_px, _py - 1.2); draw_vertex(_px, _py + 1.2); }
        draw_primitive_end();
        draw_set_alpha(1);
    }
    if (_text != "") demo_text(_x + _w / 2, _y + 35, _text, 15, #e8ecff, fa_center);
    var _m = _x + _runner.motion.frame * _k;
    draw_set_colour(c_white);
    draw_rectangle(_m - 1.5, _y - 7, _m + 1.5, _y + 15, false);
    draw_circle(_m, _y - 8, 5, false);
}

// ----------------------------------------------------------------------------------------------------------------------------- the course
/// The way: x, y, speed there, seconds to stop there
function mm_course()
{
    return [[0, 7.5, 2.7, 0], [1.7, 10.2, 2.7, 0], [-1.5, 12.6, 2.7, 0], [1.7, 15.0, 2.7, 0], [0.2, 18, 2.7, 0], [0.2, 23.6, 2.8, 0], [6.4, 19.4, 2.7, 0], [6.4, 14.2, 2.6, 0.9], [10.6, 14.2, 1.6, 0], [10.6, 8.6, 2.7, 0], [5.6, 8.6, 2.7, 0], [5.6, 3.0, 2.7, 0], [9.4, 3.0, 2.7, 5]];
}

/// Follows a list of places: gives the wanted speed
function MmDriver(_way) constructor
{
    way = _way;
    now = 0;
    wait = 0.8;
    done = false;
    static step = function(_dt, _x, _y)
    {
        if (wait > 0) { wait -= _dt; return [0, 0]; }
        if (now >= array_length(way)) { done = true; return [0, 0]; }
        var _p = way[now], _dx = _p[0] - _x, _dy = _p[1] - _y, _l = max(0.001, point_distance(0, 0, _dx, _dy));
        if (_l < (_p[3] > 0 ? 0.95 : 0.6)) { now++; wait = _p[3]; if (wait > 0) return [0, 0]; }
        return [_dx / _l * _p[2], _dy / _l * _p[2]];
    };
}

function PageCourse() : PageStage() constructor
{
    film_seconds = 30;
    film_captions = true;
    shot_frames = 330;
    ahead = [0, 1];
    demo_button(20, 68, 170, "Camera", function() { global.demo.camera = (global.demo.camera + 1) mod 4; });
    way = mm_course();
    runner = new MmRunner(0, 0, 0);
    driver = new MmDriver(way);
    lit = array_create(8, 0);
    gates = [[0, 4.6, 0], [0.2, 20.4, 0], [6.4, 17.0, 180], [10.6, 11.4, 180], [8.2, 8.6, 90], [5.6, 5.8, 180]];
    poles = [[0.35, 9.9], [-0.25, 12.6], [0.45, 15.1], [1.6, 23.3], [10.0, 13.5], [10.0, 9.3], [6.2, 8.0], [6.2, 3.7]];

    static far_from_way = function(_x, _y)
    {
        var _best = 1000, _ax = 0, _ay = -1.5;
        for (var _i = 0; _i < array_length(way); _i++)
        {
            var _bx = way[_i][0], _by = way[_i][1], _dx = _bx - _ax, _dy = _by - _ay, _t = clamp(((_x - _ax) * _dx + (_y - _ay) * _dy) / max(0.001, _dx * _dx + _dy * _dy), 0, 1);
            _best = min(_best, point_distance(_x, _y, _ax + _dx * _t, _ay + _dy * _t));
            _ax = _bx; _ay = _by;
        }
        return _best;
    };
    static build = function()
    {
        var _s = new MmShapes();
        for (var _y = -4; _y <= 28; _y++) for (var _x = -5; _x <= 15; _x++)
        {
            var _d = far_from_way(_x + 0.5, _y + 0.5), _edge = 2.3 + between(-0.35, 0.5);
            if (_d > _edge) continue;
            var _c = merge_colour(#6478b8, #8494cc, chance());
            if (_d < 0.72) _c = merge_colour(#a9b6e4, #c2ccf2, chance());
            _s.tile(_x + 0.5, _y + 0.5, 0.488, _d > 1.9 ? -0.0 : 0, -0.5 - between(0, 1.4) * (_d > 1.4), _c, #3c4684);
        }
        // little islands of tiles around
        for (var _i = 0; _i < 46; _i++)
        {
            var _x = between(-14, 24), _y = between(-10, 36);
            if (far_from_way(_x, _y) < 4.2) continue;
            var _z = between(-3.5, 2.6), _r = between(0.25, 0.8);
            _s.tile(_x, _y, _r, _z, _z - _r * between(0.6, 2.4), merge_colour(#6478b8, #a8a0d8, chance()), #3c4684);
        }
        for (var _i = 0; _i < array_length(poles); _i++)
            _s.lathe(poles[_i][0], poles[_i][1], 0, [0.20, 0, 0.20, 0.03, 0.17, 0.05, 0.045, 0.07, 0.03, 0.95, 0, 0.97], 14, #cfc8e2);
        for (var _i = 0; _i < array_length(gates); _i++) _s.gate(gates[_i][0], gates[_i][1], gates[_i][2], 1.25, 2.25, 0.085, #c8c2dc);
        floor_ = keep(_s.done());
        _s = new MmShapes();
        for (var _i = 0; _i < array_length(poles); _i++) { _s.ball(poles[_i][0], poles[_i][1], 1.05, 0.085, 0.085, 0.085, c_white); _s.lathe(poles[_i][0], poles[_i][1], 0, [0.0375, 0.45, 0.036, 0.62], 10, c_white); }
        balls = keep(_s.done());
        rings = [];
        for (var _i = 0; _i < array_length(gates); _i++) { _s = new MmShapes(); _s.gate(gates[_i][0], gates[_i][1], gates[_i][2], 1.14, 2.14, 0.035, c_white); array_push(rings, keep(_s.done())); }
        clouds = heaven(5, 12, stage.small ? 60 : 170);
    };
    build();

    static step = function(_dt)
    {
        time += _dt;
        var _v = driver.step(_dt, runner.motion.goal.x, runner.motion.goal.y), _m = runner.motion;
        runner.step(_dt, _v[0], _v[1]);
        if (driver.done && global.demo.film == "") { runner = new MmRunner(0, 0, 0); driver = new MmDriver(way); time = 0; for (var _i = 0; _i < 8; _i++) lit[_i] = 0; }
        for (var _i = 0; _i < array_length(gates); _i++)
        {
            if (point_distance(_m.x, _m.y, gates[_i][0], gates[_i][1]) < 0.45 && lit[_i] <= 0.4)
            {
                lit[_i] = 3;
                repeat (70)
                {
                    var _a = between(0, 180), _q = power(abs(dcos(_a)), 0.55) * sign(dcos(_a)) * 1.14, _h = power(dsin(_a), 0.55) * 2.14, _w = gates[_i][2];
                    dust.add(gates[_i][0] + dcos(_w) * _q, gates[_i][1] + dsin(_w) * _q, _h, between(-0.7, 0.7), between(-0.7, 0.7), between(-0.3, 0.9), between(0.5, 1.4), between(0.02, 0.06), #ffd890, 0.9, 0.7, 0.02);
                }
            }
            lit[_i] = lit[_i] > 0 ? max(0.4, lit[_i] - _dt * 3) : 0;
        }
        dust.step(_dt);
        // the camera: from the side and behind, lower and nearer when it is slow
        static _shots = [[0, 128, 3.0, 1.15], [1.9, 128, 3.3, 1.2], [4.2, 158, 4.4, 1.5], [8.6, 200, 4.6, 1.9], [11.0, 236, 4.6, 1.7], [13.5, 300, 4.8, 1.9], [16.0, 332, 3.8, 1.25], [19.0, 318, 3.8, 1.3], [21.5, 392, 4.7, 1.9], [24.5, 430, 4.7, 2.0], [26.0, 452, 3.8, 1.4], [28, 470, 3.0, 1.15], [60, 470, 3.0, 1.15]];
        var _i = 0;
        while (_i < array_length(_shots) - 2 && time > _shots[_i + 1][0]) _i++;
        var _u = clamp((time - _shots[_i][0]) / (_shots[_i + 1][0] - _shots[_i][0]), 0, 1), _a = lerp(_shots[_i][1], _shots[_i + 1][1], _u), _r = lerp(_shots[_i][2], _shots[_i + 1][2], _u), _z = lerp(_shots[_i][3], _shots[_i + 1][3], _u);
        var _start = time < 0.05 ? 0 : _dt;
        switch (global.demo.camera)
        {
            case 0: view(_start, _m.x + dcos(_a) * _r, _m.y + dsin(_a) * _r, _z, _m.x + _v[0] * 0.18, _m.y + _v[1] * 0.18, 0.78, 3.2); break;
            case 1: view(_start, _m.x + 3.3, _m.y - 1.9, 0.62, _m.x + _v[0] * 0.15, _m.y + _v[1] * 0.15, 0.80, 4); break; // low, from the side
            case 2: // it runs towards the camera
                var _k = 1 - exp(-1.5 * _dt);
                ahead[0] = lerp(ahead[0], -dsin(_m.yaw), _k);
                ahead[1] = lerp(ahead[1], dcos(_m.yaw), _k);
                var _l = max(0.05, point_distance(0, 0, ahead[0], ahead[1]));
                view(_start, _m.x + ahead[0] / _l * 3.5 + 0.7, _m.y + ahead[1] / _l * 3.5, 1.0, _m.x, _m.y, 0.85, 4);
                break;
            default: view(_start, _m.x - 0.6, _m.y - 2.6, 6.6, _m.x + _v[0] * 0.3, _m.y + _v[1] * 0.3, 0.2, 3); // from above
        }
    };
    static things = function()
    {
        stage.begin_things();
        matrix_set(matrix_world, matrix_build_identity());
        mesh_solid(floor_);
        if (stage.pass == 1)
        {
            mesh_solid(clouds);
            shine(balls, 2.4, 0.75, 0.40);
            for (var _i = 0; _i < array_length(rings); _i++) { var _l = lit[_i]; shine(rings[_i], 0.10 + _l * 0.9, 0.42 + _l * 0.55, 0.75 + _l * 0.15); }
        }
        runner.draw(stage);
    };
    static late = function()
    {
        marks.begin_marks();
        marks.ring(6.4, 14.2, 0.95, 0.09, #fff0c8, 0.8);
        marks.ring(9.4, 3.0, 0.95, 0.09, #fff0c8, 0.8);
        marks.footprints(runner);
        marks.paths(runner);
        marks.finish();
        gpu_set_blendmode_ext(bm_src_alpha, bm_one);
        dust.draw(stage, 1);
    };
    static gui = function()
    {
        demo_strip(runner, 190, 646, 900, "6 minutes of recorded motion. White mark: the moment that is played. Arc: a jump to a better one");
        if (global.demo.film != "") return;
        demo_text(210, 24, "Blue: where it is told to go. Orange: where the recording goes. Marks: where the feet stand.", 17, #e8ecff);
    };
}

// ------------------------------------------------------------------------------------------------------------------------------- moments
/// The moments that fitted best in the last search of a controller, the best first: [frame, ...]. They are at least 0.4 s apart
function mm_moments(_motion, _many)
{
    static _g = -1;
    var _d = _motion.database, _w = _d.__wide - 1, _list = [], _near = ceil(_d.rate * 0.4 / _d.__step);
    if (!ds_exists(_g, ds_type_grid) || ds_grid_width(_g) != _w + 1) _g = ds_grid_create(_w + 1, 1);
    ds_grid_set_grid_region(_g, _d.__sum, 0, 0, _w, 0, 0, 0);
    repeat (_many)
    {
        var _at = ds_grid_value_x(_g, 0, 0, _w, 0, ds_grid_get_min(_g, 0, 0, _w, 0));
        if (_at < 0) break;
        array_push(_list, _at * _d.__step);
        ds_grid_set_region(_g, max(0, _at - _near), 0, min(_w, _at + _near), 0, 1000000000);
    }
    return _list;
}

/// What the search sees: the recorded moments that fit now. A line for the way each of them goes in the next second, and for the best one
/// and four others that go to other places a figure with the pose they have by then. Orange: the one that is played
function PageMoments() : PageStage() constructor
{
    shot_frames = 200;
    runner = new MmRunner(0, 0, 0);
    figures = 5;
    // night, so that the figures shine
    stage.gold = [0.40, 0.44, 0.62];
    stage.low = [0.085, 0.075, 0.20];
    stage.high = [0.018, 0.026, 0.095];
    stage.stars = 1;
    stage.clouds = 0.35;
    stage.bloom_from = 0.62;
    ways = stage.small ? 8 : 16;
    sets = [];
    wait = 0.3;
    body = motion_controller_create(mm_assets().database, 0, 0, 0); // for the poses of the figures
    way = [];
    for (var _i = 0; _i < 7; _i++) array_push(way, [dsin(_i * 360 * 3 / 7) * 5.4, dcos(_i * 360 * 3 / 7) * 5.4, 2.7, _i == 4 ? 0.7 : 0]); // a star of seven points: sharp turns
    driver = new MmDriver(way);
    driver.wait = 0.2;
    static build = function()
    {
        var _s = new MmShapes();
        for (var _y = -10; _y < 10; _y++) for (var _x = -10; _x < 10; _x++) if (point_distance(0, 0, _x + 0.5, _y + 0.5) < 9.3) _s.tile(_x + 0.5, _y + 0.5, 0.488, 0, -0.6 - between(0, 0.8), merge_colour(#5c6cb0, #7080c4, chance()), #3c4684);
        land = keep(_s.done());
        clouds = heaven(0, 0, stage.small ? 50 : 110);
    };
    build();
    /// The way of a moment from where the runner is: [x, y, yaw] after some seconds
    static future = function(_frame, _seconds)
    {
        var _m = runner.motion, _a = _m.__root(_frame), _b = _m.__root(min(_frame + _seconds * _m.database.rate, _m.database.last[_frame])), _t = _m.yaw - _a[2], _c = dcos(_t), _s = dsin(_t), _dx = _b[0] - _a[0], _dy = _b[1] - _a[1];
        return [_m.x + _dx * _c - _dy * _s, _m.y + _dx * _s + _dy * _c, _m.yaw + _b[2] - _a[2]];
    };
    static step = function(_dt)
    {
        time += _dt;
        var _m = runner.motion, _v = driver.step(_dt, _m.goal.x, _m.goal.y), _before = _m.searches;
        if (driver.done) { driver = new MmDriver(way); driver.wait = 0; }
        runner.step(_dt, _v[0], _v[1]);
        wait -= _dt;
        if (wait <= 0 && _m.searches != _before)
        {
            wait = 0.55;
            var _list = mm_moments(_m, ways), _set = { at: time, lines: [], skins: [] };
            for (var _i = 0; _i < array_length(_list); _i++)
            {
                var _p = [];
                for (var _k = 0; _k <= 12; _k++) array_push(_p, future(_list[_i], _k / 12));
                array_push(_set.lines, _p);
            }
            var _used = [];
            for (var _n = 0; _n < min(figures, array_length(_list)); _n++)
            {
                // the best one, then always the one that ends farthest from those before
                var _i = 0, _most = -1;
                for (var _k = 0; _k < array_length(_list) && _n > 0; _k++)
                {
                    var _near = 1000;
                    for (var _u = 0; _u < _n; _u++) _near = min(_near, point_distance(_set.lines[_k][12][0], _set.lines[_k][12][1], _set.lines[_used[_u]][12][0], _set.lines[_used[_u]][12][1]));
                    if (_near > _most) { _most = _near; _i = _k; }
                }
                array_push(_used, _i);
                var _skin = array_create(192 * 4, 0), _e = _set.lines[_i][12];
                body.teleport(_e[0], _e[1], _e[2]);
                body.frame = min(_list[_i] + _m.database.rate, _m.database.last[_list[_i]]);
                body.__pose(0);
                body.write_skin(_skin);
                array_push(_set.skins, _skin);
            }
            array_push(sets, _set);
        }
        while (array_length(sets) > 0 && time - sets[0].at > 1.1) array_delete(sets, 0, 1);
        var _a = 212 + time * 9;
        view(time < 0.05 ? 0 : _dt, _m.x * 0.8 + dcos(_a) * 3.9, _m.y * 0.8 + dsin(_a) * 3.9, 2.3, _m.x + _v[0] * 0.25, _m.y + _v[1] * 0.25, 0.65, 2.6);
    };
    static things = function()
    {
        stage.begin_things();
        matrix_set(matrix_world, matrix_build_identity());
        mesh_solid(land);
        if (stage.pass == 1) mesh_solid(clouds);
        runner.draw(stage);
    };
    static late = function()
    {
        marks.begin_marks();
        for (var _s = 0; _s < array_length(sets); _s++)
        {
            var _t = (time - sets[_s].at) / 1.1, _k = min(1, _t * 6) * (1 - _t), _l = sets[_s].lines;
            for (var _i = array_length(_l) - 1; _i > 0; _i--) marks.line(_l[_i], 0.07, #58c8ff, 0.95 * _k, 0.8 * _k, true, 0.012);
        }
        marks.paths(runner);
        marks.finish();
        matrix_set(matrix_world, matrix_build_identity());
        gpu_set_blendmode_ext(bm_src_alpha, bm_one);
        for (var _s = 0; _s < array_length(sets); _s++)
        {
            var _t = (time - sets[_s].at) / 1.1, _k = min(1, _t * 6) * (1 - _t), _f = sets[_s].skins;
            for (var _i = 0; _i < array_length(_f); _i++)
            {
                stage.begin_things(true); // (0: the best)
                shader_set_uniform_f_array(stage.__u("u_joints"), _f[_i]);
                if (_i == 0) stage.look(-1, 0.05, 0.05, 0.05, 0.40 * _k, 0, 0.42, 0.13, 0);
                else stage.look(-1, 0.05, 0.05, 0.05, 0.34 * _k, 0, 0.02, 0.18, 0.42);
                vertex_submit(mm_assets().body, pr_trianglelist, -1);
                shader_reset();
            }
        }
        gpu_set_blendmode(bm_normal);
    };
    static gui = function()
    {
        demo_strip(runner, 190, 662, 900);
        demo_text(640, 24, "The recorded moments that fit best now, and where each would be soon. Orange: the one that is played", 17, #e8ecff, fa_center);
    };
}

// ------------------------------------------------------------------------------------------------------------------------------- play it
function mm_hills(_x, _y) { return 0.45 * (dsin(_x * 34) * dcos(_y * 29) + 0.6 * dsin(_x * 17 + _y * 23)) * clamp((point_distance(0, 0, _x, _y) - 1.5) / 4, 0, 1); }

function PagePlay() : PageStage() constructor
{
    shot_frames = 200;
    runner = new MmRunner(0, 0, 0);
    runner.motion.ground = mm_hills;
    marks.ground = mm_hills;
    stick = undefined;
    turn = 215;
    speed = 2.7;
    eye = [3, 5, 2];
    demo_slider(40, 90, 220, "Speed", 0.8, 2.9, 2.7, method(self, function(_v) { speed = _v; }));
    demo_button(40, 146, 220, "Feet stay", method(self, function() { runner.motion.foot_lock = !runner.motion.foot_lock; }), method(self, function() { return runner.motion.foot_lock; }));
    demo_button(40, 198, 220, "Jumps fade", method(self, function() { runner.motion.blend = runner.motion.blend > 0.01 ? 0.001 : 0.09; }), method(self, function() { return runner.motion.blend > 0.01; }));
    static build = function()
    {
        var _s = new MmShapes(), _n = 88, _h = 0.5, _g = method(_s, function(_x, _y, _c) { var _e = 0.05, _nx = mm_hills(_x - _e, _y) - mm_hills(_x + _e, _y), _ny = mm_hills(_x, _y - _e) - mm_hills(_x, _y + _e), _l = sqrt(_nx * _nx + _ny * _ny + 4 * _e * _e); point(_x, _y, mm_hills(_x, _y), _nx / _l, _ny / _l, 2 * _e / _l, _c); });
        for (var _i = -_n / 2; _i < _n / 2; _i++) for (var _j = -_n / 2; _j < _n / 2; _j++)
        {
            var _x = _i * _h, _y = _j * _h, _c = ((_i div 2) + (_j div 2) + 400) mod 2 == 0 ? #7f8fcc : #98a6de;
            if (point_distance(0, 0, _x, _y) > 21) continue;
            _g(_x, _y, _c); _g(_x + _h, _y, _c); _g(_x + _h, _y + _h, _c); _g(_x, _y, _c); _g(_x + _h, _y + _h, _c); _g(_x, _y + _h, _c);
        }
        land = keep(_s.done());
        clouds = heaven(0, 0, stage.small ? 50 : 130);
    };
    build();
    static step = function(_dt)
    {
        time += _dt;
        var _d = global.demo, _x = 0, _y = 0, _m = runner.motion;
        if (_d.testing || _d.film != "") { var _way = time * 60; _x = dsin(_way) * (time > 0.4); _y = dcos(_way) * (time > 0.4); }
        else
        {
            _x = (keyboard_check(vk_right) || keyboard_check(ord("D"))) - (keyboard_check(vk_left) || keyboard_check(ord("A")));
            _y = (keyboard_check(vk_up) || keyboard_check(ord("W"))) - (keyboard_check(vk_down) || keyboard_check(ord("S")));
            for (var _i = 0; _i < gamepad_get_device_count(); _i++) if (gamepad_is_connected(_i) && point_distance(0, 0, gamepad_axis_value(_i, gp_axislh), gamepad_axis_value(_i, gp_axislv)) > 0.25) { _x = gamepad_axis_value(_i, gp_axislh); _y = -gamepad_axis_value(_i, gp_axislv); }
            if (_d.pressed && !_d.over_ui) stick = [_d.mx, _d.my];
            if (!_d.held) stick = undefined;
            if (stick != undefined) { _x = (_d.mx - stick[0]) / 90; _y = (stick[1] - _d.my) / 90; }
        }
        var _l = point_distance(0, 0, _x, _y);
        if (_l > 1) { _x /= _l; _y /= _l; }
        // seen from the camera
        var _fx = aim[0] - eye[0], _fy = aim[1] - eye[1], _fl = max(0.001, point_distance(0, 0, _fx, _fy));
        _fx /= _fl; _fy /= _fl;
        var _vx = (_fx * _y - _fy * _x) * speed, _vy = (_fy * _y + _fx * _x) * speed;
        // not over the edge
        if (point_distance(0, 0, _m.x, _m.y) > 18 && _m.x * _vx + _m.y * _vy > 0) { _vx = -_m.x * 0.1; _vy = -_m.y * 0.1; }
        runner.step(_dt, _vx, _vy);
        var _back = point_direction(_m.x, -_m.y, eye[0], -eye[1]);
        view(time < 0.05 ? 0 : _dt, _m.x + dcos(_back) * 3.9, _m.y + dsin(_back) * 3.9, _m.z + 1.75, _m.x, _m.y, _m.z + 0.8, 3.5);
        eye[2] = max(eye[2], mm_hills(eye[0], eye[1]) + 0.4);
    };
    static things = function()
    {
        stage.begin_things();
        matrix_set(matrix_world, matrix_build_identity());
        mesh_solid(land);
        if (stage.pass == 1) mesh_solid(clouds);
        runner.draw(stage);
    };
    static late = function() { marks.begin_marks(); marks.footprints(runner); marks.paths(runner); marks.finish(); };
    static gui = function()
    {
        demo_strip(runner, 190, 662, 900);
        demo_text(640, 24, "Arrow keys or WASD, a gamepad's stick, or drag anywhere", 18, #e8ecff, fa_center);
        if (stick != undefined) { draw_set_alpha(0.4); draw_circle(stick[0], stick[1], 90, true); draw_circle(clamp(global.demo.mx, stick[0] - 90, stick[0] + 90), clamp(global.demo.my, stick[1] - 90, stick[1] + 90), 26, false); draw_set_alpha(1); }
    };
}

// ---------------------------------------------------------------------------------------------------------------------------------- feet
function PageFeet() : PageStage() constructor
{
    shot_frames = 110;
    film_captions = true;
    apart = 1.05;
    left = new MmRunner(-apart, 0, -90);
    right = new MmRunner(apart, 0, -90);
    right.motion.foot_lock = false;
    left.suit = #14b08c;
    right.suit = #f0603c;
    slides = [[], []]; // of the last second, each standing foot in each step: [when, metres, seconds]
    shown = [0, 0];    // cm a second
    before = [undefined, undefined];
    drifts = [];       // where a standing foot came down and where it is now
    stands = [[undefined, undefined], [undefined, undefined]];
    static build = function()
    {
        var _s = new MmShapes();
        for (var _y = -7; _y < 7; _y++) for (var _x = -7; _x < 7; _x++) if (point_distance(0, 0, _x + 0.5, _y + 0.5) < 6.8) _s.tile(_x + 0.5, _y + 0.5, 0.488, 0, -0.6 - between(0, 0.8), merge_colour(#7c8cc8, #98a6de, chance()), #3c4684);
        land = keep(_s.done());
        clouds = heaven(0, 0, stage.small ? 50 : 110);
    };
    build();
    static step = function(_dt)
    {
        time += _dt;
        // the same orders for both: walk, stand, turn on the spot, walk back
        var _t = time mod 9.4, _half = _t < 4.7 ? 0 : 1, _u = _t - _half * 4.7, _side = _half == 0 ? 1 : -1, _v = _u < 2.3 ? 1.15 * _side : 0, _both = [left, right];
        var _look = -90 * _side * (1 - 2 * clamp((_u - 3.1) / 1.2, 0, 1));
        for (var _i = 0; _i < 2; _i++)
        {
            var _r = _both[_i], _m = _r.motion, _hx = (_i == 0 ? -apart : apart) + (min(_u, 2.3) - 1.15) * 1.15 * _side;
            _r.step(_dt, _v + (_hx - _m.goal.x) * 0.45 * (_v != 0), -_m.goal.y * 0.45 * (_v != 0), _look);
            var _p = [];
            for (var _s = 0; _s < 2; _s++)
            {
                var _n = _m.database.feet[_s] * 3, _x = _m.places[_n], _y = _m.places[_n + 1];
                array_push(_p, [_x, _y]);
                if (_m.feet_down[_s])
                {
                    if (before[_i] != undefined) array_push(slides[_i], [time, point_distance(_x, _y, before[_i][_s][0], before[_i][_s][1]), _dt]);
                    if (stands[_i][_s] == undefined) { stands[_i][_s] = { x: _x, y: _y, to_x: _x, to_y: _y, at: time, who: _i }; array_push(drifts, stands[_i][_s]); }
                    var _d = stands[_i][_s];
                    _d.to_x = _x; _d.to_y = _y; _d.at = time;
                }
                else stands[_i][_s] = undefined;
            }
            before[_i] = _p;
            while (array_length(slides[_i]) > 0 && time - slides[_i][0][0] > 1) array_delete(slides[_i], 0, 1);
            var _far = 0, _long = 0;
            for (var _k = 0; _k < array_length(slides[_i]); _k++) { _far += slides[_i][_k][1]; _long += slides[_i][_k][2]; }
            if (_long > 0) shown[_i] = _far / _long * 100;
        }
        for (var _i = array_length(drifts) - 1; _i >= 0; _i--) if (time - drifts[_i].at > 1.5) array_delete(drifts, _i, 1);
        var _cx = (left.motion.x + right.motion.x) / 2;
        view(time < 0.05 ? 0 : _dt, _cx * 0.9 + 0.2, 2.75, 0.80, _cx * 0.95, 0, 0.20, 3.5);
    };
    static things = function()
    {
        stage.begin_things();
        matrix_set(matrix_world, matrix_build_identity());
        mesh_solid(land);
        if (stage.pass == 1) mesh_solid(clouds);
        left.draw(stage);
        right.draw(stage);
    };
    static late = function()
    {
        marks.begin_marks();
        // a ring where a foot came down, and a line to where it is now: for both runners
        for (var _i = 0; _i < array_length(drifts); _i++)
        {
            var _d = drifts[_i], _a = 0.95 * clamp(1.5 - (time - _d.at), 0, 1), _c = _d.who == 0 ? #0c9474 : #e03c20;
            marks.ring(_d.x, _d.y, 0.075, 0.022, _c, _a);
            if (point_distance(_d.x, _d.y, _d.to_x, _d.to_y) > 0.01) marks.line([[_d.x, _d.y], [_d.to_x, _d.to_y]], 0.05, _c, _a, _a, false, 0.014);
        }
        marks.finish();
    };
    static gui = function()
    {
        for (var _i = 0; _i < 2; _i++)
        {
            var _x = _i == 0 ? 130 : 690, _c = _i == 0 ? #2cd8ac : #ff7850;
            demo_panel(_x, 602, _x + 460, 700, #0c1024, 0.72);
            demo_text(_x + 22, 612, _i == 0 ? "With foot lock" : "Without foot lock", 24, c_white);
            demo_text(_x + 438, 608, "slides " + string(round(shown[_i])) + " cm/s", 30, _c, fa_right);
            draw_set_colour(#2c3454);
            draw_roundrect_ext(_x + 22, 662, _x + 438, 682, 10, 10, false);
            draw_set_colour(_c);
            draw_roundrect_ext(_x + 22, 662, _x + 34 + 404 * clamp(shown[_i] / 80, 0, 1), 682, 10, 10, false);
            draw_set_colour(c_white);
        }
    };
}

// --------------------------------------------------------------------------------------------------------------------------------- crowd
function PageCrowd() : PageStage() constructor
{
    shot_frames = 200;
    many = stage.small ? 8 : 24;
    runners = [];
    ways = [];
    took = 0;
    stage.radius = 13;
    // Six courses, stars of four points with sharp turns, and four runners on each. The courses cross. Nobody looks out for the others:
    // the times are chosen so that two runners stay 0.7 m apart or more
    suits = [ #18a890, #f0583c, #f4b020, #8450e8, #48b838, #2c80f0];
    pace = 2.4;
    /// Where the runner of a way should be: [x, y, and the direction]
    static place = function(_way, _time)
    {
        var _at = (_way.start + _time * pace) mod _way.long, _k = 1, _p = _way.points;
        while (_k < 8 && _p[_k][2] < _at) _k++;
        var _a = _p[_k - 1], _b = _p[_k], _l = _b[2] - _a[2], _u = (_at - _a[2]) / _l;
        return [lerp(_a[0], _b[0], _u), lerp(_a[1], _b[1], _u), (_b[0] - _a[0]) / _l, (_b[1] - _a[1]) / _l];
    };
    for (var _i = 0; _i < many; _i++)
    {
        var _n = (_i div 4) * (stage.small ? 3 : 1), _way = [], _far = 0;
        for (var _k = 0; _k <= 8; _k++)
        {
            var _a = _n * 60 + _k * 45, _q = _k mod 2 == 0 ? 3.8 : 1.71, _x = dcos(_n * 60) * 6.4 + dcos(_a) * _q, _y = dsin(_n * 60) * 6.4 + dsin(_a) * _q;
            if (_k > 0) _far += point_distance(_way[_k - 1][0], _way[_k - 1][1], _x, _y);
            array_push(_way, [_x, _y, _far]);
        }
        array_push(ways, { points: _way, long: _far, start: ((_i mod 4) / 4 + (_n mod 2) / 8) * _far });
        var _p = place(ways[_i], 0), _r = new MmRunner(_p[0], _p[1], darctan2(-_p[2], _p[3]));
        _r.motion.search_every = 0.2;
        _r.motion.__wait = _i / many * 0.2; // not all in the same frame
        _r.suit = suits[stage.small ? _i mod 6 : _i div 4];
        array_push(runners, _r);
    }
    static build = function()
    {
        var _s = new MmShapes();
        for (var _y = -12; _y < 12; _y++) for (var _x = -12; _x < 12; _x++) if (point_distance(0, 0, _x + 0.5, _y + 0.5) < 11.6) _s.tile(_x + 0.5, _y + 0.5, 0.488, 0, -0.6 - between(0, 0.8), merge_colour(#7c8cc8, #98a6de, chance()), #3c4684);
        land = keep(_s.done());
        clouds = heaven(0, 0, stage.small ? 50 : 110);
    };
    build();
    static step = function(_dt)
    {
        time += _dt;
        var _t = get_timer();
        for (var _i = 0; _i < many; _i++)
        {
            var _m = runners[_i].motion, _p = place(ways[_i], time);
            runners[_i].step(_dt, _p[2] * pace + (_p[0] - _m.goal.x) * 0.8, _p[3] * pace + (_p[1] - _m.goal.y) * 0.8);
        }
        took = lerp(took, (get_timer() - _t) / 1000, time < 0.2 ? 1 : 0.05);
        view(time < 0.05 ? 0 : _dt, dcos(time * 5 + 66) * 13.4, dsin(time * 5 + 66) * 13.4, 3.7, 0, 0, 0.1);
    };
    static things = function()
    {
        stage.begin_things();
        matrix_set(matrix_world, matrix_build_identity());
        mesh_solid(land);
        if (stage.pass == 1) mesh_solid(clouds);
        for (var _i = 0; _i < many; _i++) runners[_i].draw(stage);
    };
    static late = function() { marks.begin_marks(); for (var _i = 0; _i < many; _i++) marks.paths(runners[_i], 0.7); marks.finish(); };
    static gui = function() { demo_text(640, 684, string(many) + " runners, one database: " + string_format(took, 1, 1) + " ms of GML a frame for runners", 18, #e8ecff, fa_center); };
}

// ------------------------------------------------------------------------------------------------------------------------------ smallest
/// All that is needed: a database, a controller, a wanted speed, and the places of the bones
function PageSmallest() : DemoPage() constructor
{
    shot_frames = 100;
    database = motion_database_load("run.motion");
    runner = motion_controller_create(database, 0, 0, 0);
    time = 0;
    static step = function(_dt)
    {
        time += _dt;
        var _vx = keyboard_check(vk_right) - keyboard_check(vk_left), _vy = keyboard_check(vk_up) - keyboard_check(vk_down);
        if (_vx == 0 && _vy == 0 && time mod 8 < 5) { _vx = dsin(time * 70); _vy = dcos(time * 70); } // by itself
        runner.update(_dt, _vx * 2.6, _vy * 2.6);
    };
    static draw = function()
    {
        draw_clear(#18203c);
        // seen from the side, as flat lines
        var _p = runner.places;
        for (var _i = 1; _i < array_length(database.bones); _i++)
        {
            var _a = database.bones[_i].parent * 3, _b = _i * 3;
            draw_set_colour(string_pos("Left", database.bones[_i].name) ? #60c0ff : (string_pos("Right", database.bones[_i].name) ? #ff8a70 : c_white));
            draw_line_width(640 + _p[_a] * 90 + _p[_a + 1] * 40, 560 - _p[_a + 2] * 210 - _p[_a + 1] * 26, 640 + _p[_b] * 90 + _p[_b + 1] * 40, 560 - _p[_b + 2] * 210 - _p[_b + 1] * 26, 7);
        }
        draw_set_colour(c_white);
    };
    static gui = function() { demo_text(640, 660, "database = motion_database_load(...)   runner = motion_controller_create(database)   runner.update(seconds, vx, vy)", 18, #b8c8f0, fa_center); };
    static clean = function() { database.destroy(); };
}
