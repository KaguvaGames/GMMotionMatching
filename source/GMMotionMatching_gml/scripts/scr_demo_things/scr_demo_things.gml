// What the demo draws with: the runner's body (datafiles/runner.body, from tools/make_runner.py), simple shapes, and the marks on the ground.

/// The database and the body: loaded once
function mm_assets()
{
    static _a = undefined;
    if (_a == undefined)
    {
        vertex_format_begin();
        vertex_format_add_position_3d();
        vertex_format_add_normal();
        vertex_format_add_colour();
        vertex_format_add_texcoord();
        var _solid = vertex_format_end();
        vertex_format_begin();
        vertex_format_add_position_3d();
        vertex_format_add_normal();
        vertex_format_add_colour();
        vertex_format_add_texcoord();
        vertex_format_add_colour();
        vertex_format_add_custom(vertex_type_float4, vertex_usage_texcoord);
        var _skin = vertex_format_end();
        _a = { solid: _solid, skin: _skin, database: motion_database_load("run.motion"), body: undefined, glow: undefined };
        if (_a.database == undefined) show_debug_message("run.motion: " + motion_last_error());
        mm_body(_a);
    }
    return _a;
}

function mm_body(_a)
{
    var _b = buffer_load("runner.body");
    buffer_seek(_b, buffer_seek_start, 8);
    var _nv = buffer_read(_b, buffer_u32), _nt = buffer_read(_b, buffer_u32), _nc = buffer_read(_b, buffer_u32), _colors = [], _counts = [];
    for (var _i = 0; _i < _nc; _i++) { var _r = buffer_read(_b, buffer_u8), _g = buffer_read(_b, buffer_u8), _bl = buffer_read(_b, buffer_u8); buffer_read(_b, buffer_u8); array_push(_colors, make_colour_rgb(_r, _g, _bl)); }
    for (var _i = 0; _i < _nc; _i++) array_push(_counts, buffer_read(_b, buffer_u32));
    var _at = buffer_tell(_b), _tri = _at + _nv * 18, _t = 0;
    _a.body = vertex_create_buffer();
    _a.glow = vertex_create_buffer();
    vertex_begin(_a.body, _a.skin);
    vertex_begin(_a.glow, _a.skin);
    for (var _c = 0; _c < _nc; _c++)
    {
        var _v = _c == 5 ? _a.glow : _a.body, _col = _colors[_c], _n = _counts[_c] * 3;
        for (var _i = 0; _i < _n; _i++)
        {
            var _o = _at + buffer_peek(_b, _tri + _t * 2, buffer_u16) * 18;
            _t++;
            vertex_position_3d(_v, buffer_peek(_b, _o, buffer_s16) / 20000, buffer_peek(_b, _o + 2, buffer_s16) / 20000, buffer_peek(_b, _o + 4, buffer_s16) / 20000);
            vertex_normal(_v, buffer_peek(_b, _o + 6, buffer_s8) / 127, buffer_peek(_b, _o + 7, buffer_s8) / 127, buffer_peek(_b, _o + 8, buffer_s8) / 127);
            vertex_colour(_v, _col, 1);
            vertex_texcoord(_v, _c == 0, 0); // 1: the suit
            vertex_colour(_v, make_colour_rgb(buffer_peek(_b, _o + 9, buffer_u8), buffer_peek(_b, _o + 10, buffer_u8), buffer_peek(_b, _o + 11, buffer_u8)), buffer_peek(_b, _o + 12, buffer_u8) / 255);
            vertex_float4(_v, buffer_peek(_b, _o + 13, buffer_u8) / 255, buffer_peek(_b, _o + 14, buffer_u8) / 255, buffer_peek(_b, _o + 15, buffer_u8) / 255, buffer_peek(_b, _o + 16, buffer_u8) / 255);
        }
    }
    vertex_end(_a.body);
    vertex_end(_a.glow);
    vertex_freeze(_a.body);
    vertex_freeze(_a.glow);
    buffer_delete(_b);
}

/// A runner: a motion controller and what it draws
function MmRunner(_x, _y, _yaw) constructor
{
    motion = motion_controller_create(mm_assets().database, _x, _y, _yaw);
    motion.foot_height = 0;
    skin = array_create(192 * 4, 0);
    prints = [];
    was = [false, false];
    jumps = 0;
    hops = [];
    time = 0;
    suit = undefined; // the colour of its suit

    static step = function(_dt, _vx, _vy, _look = undefined)
    {
        var _from = motion.frame;
        time += _dt;
        motion.update(_dt, _vx, _vy, _look);
        motion.write_skin(skin);
        if (motion.jumps != jumps) { array_push(hops, { from: _from, to: motion.frame, at: time }); jumps = motion.jumps; if (array_length(hops) > 8) array_delete(hops, 0, 1); }
        // a mark where each foot came down
        for (var _s = 0; _s < 2; _s++)
        {
            var _on = motion.__lock[_s].on;
            if (_on && !was[_s])
            {
                var _t = motion.database.feet[_s], _a = motion.__parent[_t], _p = motion.places;
                array_push(prints, { x: _p[_t * 3], y: _p[_t * 3 + 1], dx: _p[_t * 3] - _p[_a * 3], dy: _p[_t * 3 + 1] - _p[_a * 3 + 1], at: time, side: _s });
                if (array_length(prints) > 40) array_delete(prints, 0, 1);
            }
            was[_s] = _on;
        }
    };
    /// Inside a stage's drawing
    static draw = function(_stage)
    {
        var _a = mm_assets();
        matrix_set(matrix_world, matrix_build_identity());
        _stage.begin_things(true);
        shader_set_uniform_f_array(_stage.__u("u_joints"), skin);
        _stage.look(-1, 1, 1, 1, 1, 0, 0, 0, 0, true);
        if (suit == undefined) shader_set_uniform_f(_stage.__u("u_suit"), 0, 0, 0, 0);
        else shader_set_uniform_f(_stage.__u("u_suit"), colour_get_red(suit) / 255, colour_get_green(suit) / 255, colour_get_blue(suit) / 255, 1);
        vertex_submit(_a.body, pr_trianglelist, -1);
        _stage.look(-1, 0.3, 0.8, 1, 1, 0, 0.25, 1.5, 2.2);
        vertex_submit(_a.glow, pr_trianglelist, -1);
        shader_reset();
    };
}

/// Vertices for the stage: boxes, shapes that turn around z, and balls
function MmShapes() constructor
{
    buffer = vertex_create_buffer();
    vertex_begin(buffer, mm_assets().solid);
    static point = function(_x, _y, _z, _nx, _ny, _nz, _c)
    {
        vertex_position_3d(buffer, _x, _y, _z);
        vertex_normal(buffer, _nx, _ny, _nz);
        vertex_colour(buffer, _c, 1);
        vertex_texcoord(buffer, 0, 0);
    };
    static quad = function(_a, _b, _c, _d, _nx, _ny, _nz, _col)
    {
        point(_a[0], _a[1], _a[2], _nx, _ny, _nz, _col); point(_b[0], _b[1], _b[2], _nx, _ny, _nz, _col); point(_c[0], _c[1], _c[2], _nx, _ny, _nz, _col);
        point(_a[0], _a[1], _a[2], _nx, _ny, _nz, _col); point(_c[0], _c[1], _c[2], _nx, _ny, _nz, _col); point(_d[0], _d[1], _d[2], _nx, _ny, _nz, _col);
    };
    /// A tile with a slanted edge, from z down to low
    static tile = function(_x, _y, _r, _z, _low, _c, _side)
    {
        var _e = 0.035, _i = _r - _e, _k = 0.7071, _t = _z - _e;
        quad([_x - _i, _y - _i, _z], [_x + _i, _y - _i, _z], [_x + _i, _y + _i, _z], [_x - _i, _y + _i, _z], 0, 0, 1, _c);
        for (var _q = 0; _q < 4; _q++)
        {
            var _nx = _q == 0 ? 1 : (_q == 2 ? -1 : 0), _ny = _q == 1 ? 1 : (_q == 3 ? -1 : 0), _ux = -_ny, _uy = _nx;
            quad([_x + _nx * _i - _ux * _i, _y + _ny * _i - _uy * _i, _z], [_x + _nx * _r - _ux * _r, _y + _ny * _r - _uy * _r, _t], [_x + _nx * _r + _ux * _r, _y + _ny * _r + _uy * _r, _t], [_x + _nx * _i + _ux * _i, _y + _ny * _i + _uy * _i, _z], _nx * _k, _ny * _k, _k, _c);
            quad([_x + _nx * _r - _ux * _r, _y + _ny * _r - _uy * _r, _t], [_x + _nx * _r - _ux * _r, _y + _ny * _r - _uy * _r, _low], [_x + _nx * _r + _ux * _r, _y + _ny * _r + _uy * _r, _low], [_x + _nx * _r + _ux * _r, _y + _ny * _r + _uy * _r, _t], _nx, _ny, 0, _side);
        }
    };
    static lathe = function(_x, _y, _z, _profile, _sides, _c)
    {
        static _order = [0, 1, 2, 2, 1, 3];
        for (var _p = 0; _p + 3 < array_length(_profile); _p += 2)
        {
            var _r0 = _profile[_p], _h0 = _profile[_p + 1], _r1 = _profile[_p + 2], _h1 = _profile[_p + 3], _dr = _r1 - _r0, _dh = _h1 - _h0, _l = max(0.00001, point_distance(0, 0, _dr, _dh)), _nr = _dh / _l, _nz = -_dr / _l;
            for (var _i = 0; _i < _sides; _i++) for (var _k = 0; _k < 6; _k++)
            {
                var _o = _order[_k], _a = 360 * (_i + (_o & 1)) / _sides, _r = _o < 2 ? _r0 : _r1;
                point(_x + dcos(_a) * _r, _y + dsin(_a) * _r, _z + (_o < 2 ? _h0 : _h1), dcos(_a) * _nr, dsin(_a) * _nr, _nz, _c);
            }
        }
    };
    static ball = function(_x, _y, _z, _rx, _ry, _rz, _c, _low = undefined, _sides = 14, _rows = 9)
    {
        static _order = [0, 1, 2, 2, 1, 3];
        for (var _j = 0; _j < _rows; _j++) for (var _i = 0; _i < _sides; _i++) for (var _k = 0; _k < 6; _k++)
        {
            var _o = _order[_k], _a = 360 * (_i + (_o & 1)) / _sides, _b = -90 + 180 * (_j + (_o >> 1)) / _rows, _nx = dcos(_a) * dcos(_b), _ny = dsin(_a) * dcos(_b), _nz = dsin(_b);
            point(_x + _nx * _rx, _y + _ny * _ry, _z + _nz * _rz, _nx, _ny, _nz, _low == undefined ? _c : merge_colour(_low, _c, _nz * 0.5 + 0.5));
        }
    };
    /// A gate: a tube bent over the way. way: the direction one runs through it
    static gate = function(_x, _y, _way, _wide, _tall, _thick, _c)
    {
        static _order = [0, 1, 2, 2, 1, 3];
        var _sx = dcos(_way), _sy = dsin(_way);
        for (var _i = 0; _i < 30; _i++) for (var _j = 0; _j < 8; _j++) for (var _k = 0; _k < 6; _k++)
        {
            var _o = _order[_k], _a = 180 * (_i + (_o & 1)) / 30, _b = 45 * (_j + (_o >> 1)), _n = dcos(_b), _q = power(abs(dcos(_a)), 0.55) * sign(dcos(_a)), _h = power(dsin(_a), 0.55), _u = _q * (_wide + _n * _thick), _v = _h * (_tall + _n * _thick), _w = dsin(_b) * _thick;
            point(_x + _sx * _u - _sy * _w, _y + _sy * _u + _sx * _w, _v, _sx * dcos(_a) * _n - _sy * dsin(_b), _sy * dcos(_a) * _n + _sx * dsin(_b), dsin(_a) * _n, _c);
        }
    };
    static done = function() { vertex_end(buffer); vertex_freeze(buffer); return buffer; };
}

/// Lines and marks on the ground, drawn after the solid things
function MmMarks(_stage) constructor
{
    stage = _stage;
    ground = undefined;
    buffer = -1;
    static begin_marks = function() { buffer = vertex_create_buffer(); vertex_begin(buffer, stage.format); };
    static at = function(_x, _y, _c, _a, _up = 0.012)
    {
        vertex_position_3d(buffer, _x, _y, _up + (ground == undefined ? 0 : ground(_x, _y)));
        vertex_colour(buffer, _c, _a);
        vertex_texcoord(buffer, 0.5, 0.5);
    };
    static four = function(_ax, _ay, _bx, _by, _cx, _cy, _dx, _dy, _col, _a0, _a1, _up = 0.012)
    {
        at(_ax, _ay, _col, _a0, _up); at(_bx, _by, _col, _a0, _up); at(_cx, _cy, _col, _a1, _up);
        at(_ax, _ay, _col, _a0, _up); at(_cx, _cy, _col, _a1, _up); at(_dx, _dy, _col, _a1, _up);
    };
    /// points: [x, y] ...; it fades from a0 to a1, with a soft edge and an arrow at its end
    static line = function(_p, _wide, _col, _a0, _a1, _arrow = true, _up = 0.012)
    {
        var _n = array_length(_p), _ox = 0, _oy = 0;
        if (_n < 2) return;
        var _nx = array_create(_n, 0), _ny = array_create(_n, 0);
        for (var _i = 0; _i < _n; _i++)
        {
            var _a = _p[max(0, _i - 1)], _b = _p[min(_n - 1, _i + 1)], _l = point_distance(_a[0], _a[1], _b[0], _b[1]);
            if (_l > 0.004) { _ox = -(_b[1] - _a[1]) / _l; _oy = (_b[0] - _a[0]) / _l; }
            _nx[_i] = _ox;
            _ny[_i] = _oy;
        }
        for (var _i = 0; _i < _n - 1; _i++)
        {
            var _a = _p[_i], _b = _p[_i + 1], _u = lerp(_a0, _a1, _i / (_n - 1)), _v = lerp(_a0, _a1, (_i + 1) / (_n - 1));
            for (var _s = 0; _s < 3; _s++)
            {
                var _w0 = _wide * [-0.5, -0.3, 0.3][_s], _w1 = _wide * [-0.3, 0.3, 0.5][_s], _k0 = _s == 0 ? 0 : 1, _k1 = _s == 2 ? 0 : 1;
                var _x0 = _a[0] + _nx[_i] * _w0, _y0 = _a[1] + _ny[_i] * _w0, _x1 = _a[0] + _nx[_i] * _w1, _y1 = _a[1] + _ny[_i] * _w1, _x2 = _b[0] + _nx[_i + 1] * _w1, _y2 = _b[1] + _ny[_i + 1] * _w1, _x3 = _b[0] + _nx[_i + 1] * _w0, _y3 = _b[1] + _ny[_i + 1] * _w0;
                at(_x0, _y0, _col, _u * _k0, _up); at(_x1, _y1, _col, _u * _k1, _up); at(_x2, _y2, _col, _v * _k1, _up);
                at(_x0, _y0, _col, _u * _k0, _up); at(_x2, _y2, _col, _v * _k1, _up); at(_x3, _y3, _col, _v * _k0, _up);
            }
        }
        if (!_arrow || (_ox == 0 && _oy == 0)) return;
        var _e = _p[_n - 1], _tx = _oy, _ty = -_ox, _r = _wide * 1.5;
        at(_e[0] + _ox * _r, _e[1] + _oy * _r, _col, _a1, _up); at(_e[0] - _ox * _r, _e[1] - _oy * _r, _col, _a1, _up); at(_e[0] + _tx * _r * 1.6, _e[1] + _ty * _r * 1.6, _col, _a1, _up);
    };
    /// The shape of a shoe; x, y are the toes
    static shoe = function(_m, _now, _life, _col)
    {
        var _a = 0.85 * clamp(1 - (_now - _m.at) / _life, 0, 1), _l = max(0.0001, point_distance(0, 0, _m.dx, _m.dy)), _fx = _m.dx / _l, _fy = _m.dy / _l, _sx = -_fy, _sy = _fx;
        if (_a <= 0) return;
        static _parts = [[0.045, 0, 0.038, 0.105], [-0.145, 0, 0.034, 0.075]]; // sole and heel: along, across, half width, half length
        for (var _i = 0; _i < 2; _i++)
        {
            var _q = _parts[_i], _cx = _m.x + _fx * (_q[0] - 0.03), _cy = _m.y + _fy * (_q[0] - 0.03);
            for (var _k = 0; _k < 14; _k++)
            {
                var _g = _k * 360 / 14, _h = (_k + 1) * 360 / 14, _p0 = dcos(_g) * _q[3], _r0 = dsin(_g) * _q[2], _p1 = dcos(_h) * _q[3], _r1 = dsin(_h) * _q[2];
                at(_cx, _cy, _col, _a, 0.009); at(_cx + _fx * _p0 + _sx * _r0, _cy + _fy * _p0 + _sy * _r0, _col, _a, 0.009); at(_cx + _fx * _p1 + _sx * _r1, _cy + _fy * _p1 + _sy * _r1, _col, _a, 0.009);
            }
        }
    };
    static ring = function(_x, _y, _r, _wide, _col, _a, _from = 0, _to = 360)
    {
        var _p = [];
        for (var _i = 0; _i <= 40; _i++) { var _g = lerp(_from, _to, _i / 40); array_push(_p, [_x + dcos(_g) * _r, _y + dsin(_g) * _r]); }
        line(_p, _wide, _col, _a, _a, false, 0.007);
    };
    static finish = function()
    {
        vertex_end(buffer);
        gpu_set_blendmode(bm_normal);
        shader_set(shd_mm_stage_dot);
        shader_set_uniform_f(shader_get_uniform(shd_mm_stage_dot, "u_shape"), 0);
        vertex_submit(buffer, pr_trianglelist, -1);
        shader_reset();
        vertex_delete_buffer(buffer);
        buffer = -1;
    };
    /// Where it is told to go (blue) and where the recording goes (orange)
    static paths = function(_runner, _seconds = 1)
    {
        var _a = [], _b = [], _m = _runner.motion;
        for (var _i = 0; _i <= 16; _i++) { array_push(_a, _m.wanted_at(_i / 16 * _seconds)); array_push(_b, _m.matched_at(_i / 16 * _seconds)); }
        if (point_distance(_a[0][0], _a[0][1], _a[16][0], _a[16][1]) > 0.15) line(_a, 0.20, #38c8ff, 0.95, 0.75, true, 0.013);
        if (point_distance(_b[0][0], _b[0][1], _b[16][0], _b[16][1]) > 0.15) line(_b, 0.10, #ffb038, 1, 0.9, true, 0.017);
    };
    static footprints = function(_runner, _col = #fff0c8) { for (var _i = 0; _i < array_length(_runner.prints); _i++) shoe(_runner.prints[_i], _runner.time, 7, _col); };
}
