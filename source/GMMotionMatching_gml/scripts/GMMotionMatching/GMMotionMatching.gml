/// GMMotionMatching: motion matching for GameMaker, in pure GML.
/// A database holds recorded motion. A controller is told where a character wants to go; a few times a second it looks for the moment in the
/// recordings that fits best (the same feet, the same speed, the same path ahead), and goes on from there without a visible jump.
/// Space: z up, +y is the front of a character with yaw 0, metres; as matrices of GameMaker's 3D and GMglTF's GltfAxes.ZUpLeftHanded have it.
/// Rotations are quaternions x, y, z, w. Uses GMMotionMatching by Kaguva. See LICENSE.

#macro MOTION_VERSION "1.0.0"
#macro MOTION_FEATURES 27
global.__motion_error = "";

/// @desc Why the last motion_ function gave undefined or false
function motion_last_error() { return global.__motion_error; }
/// @ignore
function __motion_fail(_text) { global.__motion_error = _text; return undefined; }

// ---------------------------------------------------------------------------------------------------------------------------------- numbers
// GameMaker takes numbers less than 0.00001 apart for equal: "x < 0.0000001" is false for x = 0. So nothing here compares with less than 0.0001
/// @ignore a * b: first b, then a
function __motion_mul(_a, _b)
{
    return [_a[3] * _b[0] + _a[0] * _b[3] + _a[1] * _b[2] - _a[2] * _b[1], _a[3] * _b[1] - _a[0] * _b[2] + _a[1] * _b[3] + _a[2] * _b[0], _a[3] * _b[2] + _a[0] * _b[1] - _a[1] * _b[0] + _a[2] * _b[3], _a[3] * _b[3] - _a[0] * _b[0] - _a[1] * _b[1] - _a[2] * _b[2]];
}
/// @ignore
function __motion_turn(_q, _x, _y, _z)
{
    var _tx = 2 * (_q[1] * _z - _q[2] * _y), _ty = 2 * (_q[2] * _x - _q[0] * _z), _tz = 2 * (_q[0] * _y - _q[1] * _x);
    return [_x + _q[3] * _tx + _q[1] * _tz - _q[2] * _ty, _y + _q[3] * _ty + _q[2] * _tx - _q[0] * _tz, _z + _q[3] * _tz + _q[0] * _ty - _q[1] * _tx];
}
/// @ignore a quaternion as a turn: axis times angle, radians
function __motion_log(_q)
{
    var _s = _q[3] < 0 ? -1 : 1, _l = sqrt(_q[0] * _q[0] + _q[1] * _q[1] + _q[2] * _q[2]);
    if (_l < 0.0001) return [2 * _s * _q[0], 2 * _s * _q[1], 2 * _s * _q[2]];
    var _k = 2 * arctan2(_l, abs(_q[3])) / _l * _s;
    return [_q[0] * _k, _q[1] * _k, _q[2] * _k];
}
/// @ignore
function __motion_exp(_x, _y, _z)
{
    var _a = sqrt(_x * _x + _y * _y + _z * _z);
    if (_a < 0.0001) return [_x / 2, _y / 2, _z / 2, 1];
    var _k = sin(_a / 2) / _a;
    return [_x * _k, _y * _k, _z * _k, cos(_a / 2)];
}
/// @ignore the shortest turn from one direction to another
function __motion_between(_ax, _ay, _az, _bx, _by, _bz)
{
    var _w = _ax * _bx + _ay * _by + _az * _bz + sqrt((_ax * _ax + _ay * _ay + _az * _az) * (_bx * _bx + _by * _by + _bz * _bz)), _x = _ay * _bz - _az * _by, _y = _az * _bx - _ax * _bz, _z = _ax * _by - _ay * _bx, _l = sqrt(_x * _x + _y * _y + _z * _z + _w * _w);
    if (_l < 0.0001) return [0, 0, 1, 0];
    return [_x / _l, _y / _l, _z / _l, _w / _l];
}
/// @ignore an angle between -180 and 180
function __motion_wrap(_a) { return _a - 360 * floor((_a + 180) / 360); }

// ------------------------------------------------------------------------------------------------------------------------------------ clips
/// @desc A recorded motion. bones: array of { name, parent, offset: [x, y, z] }, parents first, the first one is the hips.
/// frames is an array; every frame an array: the hips' place (3 numbers), then 4 for the rotation of each bone against its parent
function MotionClip(_name, _bones, _fps, _frames) constructor
{
    name = _name;
    bones = _bones;
    rate = _fps;
    frames = _frames;
    /// @desc Only the frames from a up to b (not b)
    static cut = function(_a, _b)
    {
        _a = clamp(floor(_a), 0, array_length(frames));
        _b = clamp(floor(_b), _a, array_length(frames));
        var _f = array_create(_b - _a);
        array_copy(_f, 0, frames, _a, _b - _a);
        return new MotionClip(name, bones, rate, _f);
    };
    /// @desc The same motion at another number of frames a second
    static resample = function(_fps)
    {
        if (!is_numeric(_fps) || _fps <= 0 || _fps == rate) return self;
        var _n = array_length(frames), _count = max(1, floor((_n - 1) / rate * _fps + 0.001) + 1), _out = array_create(_count), _size = array_length(bones) * 4 + 3;
        for (var _i = 0; _i < _count; _i++)
        {
            var _at = min(_i / _fps * rate, _n - 1), _k = min(floor(_at), max(0, _n - 2)), _u = _at - _k, _a = frames[_k], _b = frames[min(_k + 1, _n - 1)], _f = array_create(_size);
            for (var _j = 0; _j < 3; _j++) _f[_j] = lerp(_a[_j], _b[_j], _u);
            for (var _j = 3; _j < _size; _j += 4)
            {
                var _s = _a[_j] * _b[_j] + _a[_j + 1] * _b[_j + 1] + _a[_j + 2] * _b[_j + 2] + _a[_j + 3] * _b[_j + 3] < 0 ? -_u : _u, _v = 1 - _u;
                var _x = _a[_j] * _v + _b[_j] * _s, _y = _a[_j + 1] * _v + _b[_j + 1] * _s, _z = _a[_j + 2] * _v + _b[_j + 2] * _s, _w = _a[_j + 3] * _v + _b[_j + 3] * _s, _l = 1 / max(0.0000001, sqrt(_x * _x + _y * _y + _z * _z + _w * _w));
                _f[_j] = _x * _l;
                _f[_j + 1] = _y * _l;
                _f[_j + 2] = _z * _l;
                _f[_j + 3] = _w * _l;
            }
            _out[_i] = _f;
        }
        return new MotionClip(name, bones, _fps, _out);
    };
    /// @desc The same motion with left and right changed. Bones are paired by "left" and "right" (or "l_" / "r_", "_l" / "_r") in their names
    static mirror = function()
    {
        var _n = array_length(bones), _pair = array_create(_n, 0), _flat = array_create(_n), _other = array_create(_n);
        for (var _i = 0; _i < _n; _i++) _flat[_i] = string_lower(bones[_i].name);
        for (var _i = 0; _i < _n; _i++)
        {
            _pair[_i] = _i;
            var _m = __motion_other_side(_flat[_i]);
            for (var _j = 0; _j < _n; _j++) if (_flat[_j] == _m) _pair[_i] = _j;
        }
        var _count = array_length(frames), _out = array_create(_count);
        for (var _f = 0; _f < _count; _f++)
        {
            var _a = frames[_f], _b = array_create(_n * 4 + 3);
            _b[0] = -_a[0];
            _b[1] = _a[1];
            _b[2] = _a[2];
            for (var _i = 0; _i < _n; _i++)
            {
                var _to = _i * 4 + 3, _from = _pair[_i] * 4 + 3;
                _b[_to] = _a[_from];
                _b[_to + 1] = -_a[_from + 1];
                _b[_to + 2] = -_a[_from + 2];
                _b[_to + 3] = _a[_from + 3];
            }
            _out[_f] = _b;
        }
        return new MotionClip(name + " mirrored", bones, rate, _out);
    };
}
/// @ignore
function __motion_other_side(_s)
{
    if (string_pos("left", _s) > 0) return string_replace(_s, "left", "right");
    if (string_pos("right", _s) > 0) return string_replace(_s, "right", "left");
    var _n = string_length(_s), _a = string_copy(_s, 1, 2), _b = string_copy(_s, _n - 1, 2);
    if (_a == "l_") return "r_" + string_delete(_s, 1, 2);
    if (_a == "r_") return "l_" + string_delete(_s, 1, 2);
    if (_b == "_l" || _b == ".l") return string_copy(_s, 1, _n - 1) + "r";
    if (_b == "_r" || _b == ".r") return string_copy(_s, 1, _n - 1) + "l";
    return _s;
}

/// @desc A clip from places and turns that something else worked out: the animations of a model, a physics body, another program.
/// bones: array of { name, parent }. frames: one array for each frame with 16 numbers for each bone, its matrix in the world as matrix_build gives them
/// (z up, the character looking to +y, metres). root: the name of the hips; only what hangs on them is taken. undefined and motion_last_error() when it can't
function motion_clip_from_matrices(_name, _bones, _fps, _frames, _root = undefined)
{
    if (!is_array(_bones) || !is_array(_frames) || array_length(_bones) == 0 || array_length(_frames) == 0) return __motion_fail("no bones or no frames");
    if (!is_numeric(_fps) || !(_fps >= 1 && _fps <= 1000)) return __motion_fail("rate must be 1 to 1000");
    var _n = array_length(_bones), _from = -1;
    for (var _i = 0; _i < _n; _i++)
    {
        if (!is_struct(_bones[_i]) || !is_numeric(_bones[_i][$ "parent"])) return __motion_fail($"bone {_i} needs name and parent");
        if (_from < 0 && (_root == undefined ? _bones[_i].parent < 0 : string(_bones[_i][$ "name"]) == string(_root))) _from = _i;
    }
    if (_from < 0) return __motion_fail("no such root");
    for (var _f = 0; _f < array_length(_frames); _f++) if (!is_array(_frames[_f]) || array_length(_frames[_f]) < _n * 16) return __motion_fail($"frame {_f} has too few numbers");
    // parents before children
    var _order = [_from], _new = array_create(_n, -1), _out = [], _rows = [];
    _new[_from] = 0;
    for (var _k = 0; _k < array_length(_order); _k++) for (var _i = 0; _i < _n; _i++) if (_new[_i] < 0 && _bones[_i].parent == _order[_k]) { _new[_i] = array_length(_order); array_push(_order, _i); }
    var _count = array_length(_order), _turns = array_create(_count);
    for (var _f = 0; _f < array_length(_frames); _f++)
    {
        var _m = _frames[_f], _o = _from * 16, _row = array_create(3 + _count * 4);
        for (var _k = 0; _k < 3; _k++) _row[_k] = _m[_o + 12 + _k];
        for (var _k = 0; _k < _count; _k++)
        {
            var _i = _order[_k], _q = __motion_of_matrix(_m, _i * 16), _p = _k == 0 ? -1 : _new[_bones[_i].parent];
            _turns[_k] = _q;
            if (_p >= 0) { var _u = _turns[_p]; _q = __motion_mul([-_u[0], -_u[1], -_u[2], _u[3]], _q); }
            array_copy(_row, 3 + _k * 4, _q, 0, 4);
            if (_f > 0) continue;
            var _at = [0, 0, 0];
            if (_p >= 0) { var _a = _i * 16, _b = _bones[_i].parent * 16, _u = _turns[_p]; _at = __motion_turn([-_u[0], -_u[1], -_u[2], _u[3]], _m[_a + 12] - _m[_b + 12], _m[_a + 13] - _m[_b + 13], _m[_a + 14] - _m[_b + 14]); }
            array_push(_out, { name: string(_bones[_i][$ "name"]), parent: _p, offset: _at });
        }
        array_push(_rows, _row);
    }
    return new MotionClip(string(_name), _out, _fps, _rows);
}

/// @ignore the turn in a matrix, whatever its size
function __motion_of_matrix(_m, _o)
{
    var _a = _m[_o], _b = _m[_o + 1], _c = _m[_o + 2], _d = _m[_o + 4], _e = _m[_o + 5], _f = _m[_o + 6], _g = _m[_o + 8], _h = _m[_o + 9], _i = _m[_o + 10];
    var _l = max(0.0000001, sqrt(_a * _a + _b * _b + _c * _c)), _k = max(0.0000001, sqrt(_d * _d + _e * _e + _f * _f)), _j = max(0.0000001, sqrt(_g * _g + _h * _h + _i * _i)), _x, _y, _z, _w, _s;
    _a /= _l; _b /= _l; _c /= _l; _d /= _k; _e /= _k; _f /= _k; _g /= _j; _h /= _j; _i /= _j;
    if (_a + _e + _i > 0) { _s = 2 * sqrt(1 + _a + _e + _i); _w = _s / 4; _x = (_f - _h) / _s; _y = (_g - _c) / _s; _z = (_b - _d) / _s; }
    else if (_a > _e && _a > _i) { _s = 2 * sqrt(max(0.000001, 1 + _a - _e - _i)); _w = (_f - _h) / _s; _x = _s / 4; _y = (_b + _d) / _s; _z = (_g + _c) / _s; }
    else if (_e > _i) { _s = 2 * sqrt(max(0.000001, 1 + _e - _a - _i)); _w = (_g - _c) / _s; _x = (_b + _d) / _s; _y = _s / 4; _z = (_f + _h) / _s; }
    else { _s = 2 * sqrt(max(0.000001, 1 + _i - _a - _e)); _w = (_b - _d) / _s; _x = (_g + _c) / _s; _y = (_f + _h) / _s; _z = _s / 4; }
    return [_x, _y, _z, _w];
}

/// @desc Reads a .bvh file (motion capture). undefined and motion_last_error() when it can't.
/// scale: 0.01 for files in centimetres. z_up: true when the file is z up already
function motion_bvh_load(_filename, _scale = 0.01, _z_up = false)
{
    if (!is_string(_filename) || !file_exists(_filename)) return __motion_fail("no such file: " + string(_filename));
    var _b = buffer_load(_filename), _text = _b >= 0 ? buffer_read(_b, buffer_text) : "";
    if (_b >= 0) buffer_delete(_b);
    return motion_bvh_parse(_text, filename_change_ext(filename_name(_filename), ""), _scale, _z_up);
}

/// @desc The same, from a string
function motion_bvh_parse(_text, _name = "motion", _scale = 0.01, _z_up = false)
{
    if (!is_string(_text)) return __motion_fail("a .bvh file is a text");
    var _cut = string_pos("MOTION", _text);
    if (_cut <= 0 || string_pos("HIERARCHY", _text) <= 0) return __motion_fail("not a .bvh file");
    var _lines = string_split_ext(string_copy(_text, 1, _cut - 1), ["\n", "\r"], true), _bones = [], _stack = [], _channels = [], _now = -1, _end = false, _total = 0;
    for (var _i = 0; _i < array_length(_lines); _i++)
    {
        var _w = string_split_ext(_lines[_i], [" ", "\t"], true), _n = array_length(_w);
        if (_n == 0) continue;
        switch (_w[0])
        {
            case "ROOT": case "JOINT":
                if (_n < 2) return __motion_fail("a joint without a name");
                if (array_length(_bones) > 0 && array_length(_stack) == 0) return __motion_fail("more than one skeleton in the file");
                array_push(_bones, { name: _w[1], parent: array_length(_stack) > 0 ? _stack[array_length(_stack) - 1] : -1, offset: [0, 0, 0] });
                array_push(_channels, []);
                _now = array_length(_bones) - 1;
                _end = false;
                break;
            case "End": _end = true; break;
            case "{": array_push(_stack, _now); break;
            case "}": if (array_length(_stack) == 0) return __motion_fail("brackets do not fit"); array_pop(_stack); _end = false; break;
            case "OFFSET":
                if (_n < 4 || _now < 0) return __motion_fail("an OFFSET needs three numbers");
                if (_end) break;
                var _x = __motion_number(_w[1]) * _scale, _y = __motion_number(_w[2]) * _scale, _z = __motion_number(_w[3]) * _scale;
                _bones[_now].offset = _z_up ? [_x, -_y, _z] : [_x, _z, _y];
                break;
            case "CHANNELS":
                if (_now < 0 || _n < 3) return __motion_fail("CHANNELS without a joint");
                for (var _k = 2; _k < _n; _k++)
                {
                    var _p = array_get_index(["Xposition", "Yposition", "Zposition", "Xrotation", "Yrotation", "Zrotation"], _w[_k]);
                    if (_p < 0) return __motion_fail("unknown channel " + _w[_k]);
                    array_push(_channels[_now], _p);
                    _total++;
                }
                break;
        }
    }
    var _n = array_length(_bones);
    if (_n == 0 || _total == 0) return __motion_fail("no joints in the file");
    var _rows = string_split_ext(string_delete(_text, 1, _cut + 5), ["\n", "\r"], true), _frames = [], _time = 0;
    for (var _i = 0; _i < array_length(_rows); _i++)
    {
        var _w = string_split_ext(_rows[_i], [" ", "\t"], true);
        if (array_length(_w) == 0 || _w[0] == "Frames:") continue;
        if (_w[0] == "Frame") { _time = __motion_number(_w[array_length(_w) - 1]); continue; }
        if (array_length(_w) < _total) return __motion_fail($"frame {array_length(_frames)} has {array_length(_w)} numbers, {_total} are needed");
        var _f = array_create(_n * 4 + 3, 0), _at = 0;
        for (var _j = 0; _j < _n; _j++)
        {
            var _c = _channels[_j], _q = [0, 0, 0, 1], _p = [0, 0, 0];
            for (var _k = 0; _k < array_length(_c); _k++)
            {
                var _v = __motion_number(_w[_at]);
                _at++;
                if (_c[_k] < 3) { _p[_c[_k]] = _v * _scale; continue; }
                var _h = degtorad(_v) / 2, _r = [0, 0, 0, cos(_h)];
                _r[_c[_k] - 3] = sin(_h);
                _q = __motion_mul(_q, _r);
            }
            if (_j == 0)
            {
                _f[0] = _p[0];
                _f[1] = _z_up ? -_p[1] : _p[2];
                _f[2] = _z_up ? _p[2] : _p[1];
            }
            // the other hand: a turn goes the other way
            var _o = _j * 4 + 3;
            _f[_o] = -_q[0];
            _f[_o + 1] = _z_up ? _q[1] : -_q[2];
            _f[_o + 2] = _z_up ? -_q[2] : -_q[1];
            _f[_o + 3] = _q[3];
        }
        array_push(_frames, _f);
    }
    if (_time <= 0 || array_length(_frames) == 0) return __motion_fail("no frames in the file");
    return new MotionClip(_name, _bones, round(100 / _time) / 100, _frames);
}
/// @ignore a number from a file; 0 for what is none
function __motion_number(_s) { try { return real(_s); } catch (_e) { return 0; } }

// --------------------------------------------------------------------------------------------------------------------------------- database
/// @ignore Use motion_database_build or motion_database_load
function MotionDatabase() constructor
{
    bones = [];          // { name, parent, offset }
    rate = 30;
    count = 0;           // frames
    clips = [];          // { name, start, count }
    feet = [-1, -1];     // the toes, left and right
    info = "";           // where the motion comes from: say so in your game if its licence asks for it
    roots = [];          // per frame: x, y, yaw in degrees
    hips = [];           // per frame: where the hips are, seen from the root
    contacts = [];       // per frame: 1 left foot stands, 2 right foot stands
    turns = -1;          // buffer: per frame and bone x, y, z, w as s16
    features = [];       // per frame MOTION_FEATURES numbers, ready to compare
    average = [];
    scale = [];
    last = [];           // per frame: the last frame of its clip
    __grid = -1; __size = -1; __sum = -1; __step = 1; __wide = 0; __kept = -1;

    /// @desc The number of a bone, or -1. Capitals don't count
    static bone = function(_name)
    {
        _name = string_lower(string(_name));
        for (var _i = 0; _i < array_length(bones); _i++) if (string_lower(bones[_i].name) == _name) return _i;
        return -1;
    };
    /// @desc Frees its memory
    static destroy = function()
    {
        if (turns >= 0) buffer_delete(turns);
        if (__grid >= 0) { ds_grid_destroy(__grid); ds_grid_destroy(__size); ds_grid_destroy(__sum); }
        turns = -1;
        __grid = -1;
        count = 0;
    };

    /// @ignore for search(): the features in a DS grid (every second frame in a long database), because GameMaker works on whole rows of a
    /// grid at once, many times faster than a loop in GML
    static __prepare = function()
    {
        var _f = MOTION_FEATURES, _fe = features;
        __step = count > 3000 ? 2 : 1;
        __wide = ceil(count / __step);
        __grid = ds_grid_create(__wide, _f);
        __size = ds_grid_create(__wide, 1);
        __sum = ds_grid_create(__wide, 1);
        __kept = -1;
        for (var _i = 0; _i < __wide; _i++)
        {
            var _o = _i * __step * _f, _g = __grid;
            for (var _j = 0; _j < _f; _j++) _g[# _i, _j] = _fe[_o + _j];
        }
        last = array_create(count, 0);
        for (var _i = 0; _i < array_length(clips); _i++) for (var _k = 0; _k < clips[_i].count; _k++) last[clips[_i].start + _k] = clips[_i].start + clips[_i].count - 1;
    };
    /// @ignore the squares' sum of every column; huge for frames that are too near to the end of their clip
    static __keep = function(_keep)
    {
        __kept = _keep;
        ds_grid_clear(__size, 0);
        for (var _j = 0; _j < MOTION_FEATURES; _j++)
        {
            ds_grid_set_grid_region(__sum, __grid, 0, _j, __wide - 1, _j, 0, 0);
            ds_grid_multiply_grid_region(__sum, __grid, 0, _j, __wide - 1, _j, 0, 0);
            ds_grid_add_grid_region(__size, __sum, 0, 0, __wide - 1, 0, 0, 0);
        }
        for (var _i = 0; _i < array_length(clips); _i++)
        {
            var _to = clips[_i].start + clips[_i].count, _from = max(clips[_i].start, _to - max(0, ceil(_keep)));
            for (var _k = ceil(_from / __step); _k * __step < _to; _k++) __size[# _k, 0] = 1000000000;
        }
    };

    /// @desc The frame that is nearest to a query (MOTION_FEATURES numbers in the units of features). Frames nearer than "keep" to the end of
    /// their clip are not taken. best and cost: a frame to beat. Gives [frame, cost]. In a database of more than 3000 frames every second
    /// frame is looked at, and then the neighbours of the best
    static search = function(_query, _keep = 10, _best = -1, _cost = infinity)
    {
        if (count < 1) return [_best, _cost];
        if (_keep != __kept) __keep(_keep);
        // cost = q*q - 2*q*f + f*f. All q*f at once: ((f0 * q0/q1 + f1) * q1/q2 + f2) ... * q26
        var _f = MOTION_FEATURES, _w = __wide - 1, _s = __sum, _g = __grid, _old = 1;
        for (var _j = 0; _j < _f; _j++)
        {
            var _v = _query[_j];
            if (abs(_v) < 0.001) _v = 0.001;
            if (_j == 0) ds_grid_set_grid_region(_s, _g, 0, 0, _w, 0, 0, 0);
            else
            {
                ds_grid_multiply_region(_s, 0, 0, _w, 0, _old / _v);
                ds_grid_add_grid_region(_s, _g, 0, _j, _w, _j, 0, 0);
            }
            _old = _v;
        }
        ds_grid_multiply_region(_s, 0, 0, _w, 0, -2 * _old);
        ds_grid_add_grid_region(_s, __size, 0, 0, _w, 0, 0, 0);
        var _at = max(0, ds_grid_value_x(_s, 0, 0, _w, 0, ds_grid_get_min(_s, 0, 0, _w, 0))) * __step, _fe = features;
        for (var _n = max(0, _at - __step + 1); _n < min(count, _at + __step); _n++)
        {
            if (_n + _keep > last[_n]) continue;
            var _o = _n * _f, _c = 0;
            for (var _j = 0; _j < _f; _j++) { var _d = _query[_j] - _fe[_o + _j]; _c += _d * _d; }
            if (_c < _cost) { _cost = _c; _best = _n; }
        }
        return [_best, _cost];
    };
}

/// @desc Makes a database of clips (MotionClip, all with the same bones).
/// options: rate (30), left_foot, right_foot (names of the toes; looked for when not given), mirror (false: true adds every clip with left and
/// right changed), info (text), weight_feet (1), weight_speed (1), weight_path (1), weight_way (1.5), smooth (0.2: seconds)
function motion_database_build(_clips, _options = {})
{
    if (!is_array(_clips) || array_length(_clips) == 0) return __motion_fail("no clips");
    if (!is_struct(_options)) _options = {};
    var _d = new MotionDatabase(), _fps = _options[$ "rate"] ?? 30, _first = _clips[0], _all = [];
    if (!is_numeric(_fps) || _fps < 5 || _fps > 240) return __motion_fail("rate has to be between 5 and 240");
    for (var _i = 0; _i < array_length(_clips); _i++)
    {
        var _c = _clips[_i];
        if (!is_struct(_c) || _c[$ "frames"] == undefined || array_length(_c.bones) != array_length(_first.bones)) return __motion_fail($"clip {_i} has other bones than the first one");
        if (array_length(_c.frames) < 2) return __motion_fail($"clip {_i} is empty");
        _c = _c.resample(_fps);
        array_push(_all, _c);
        if (_options[$ "mirror"] ?? false) array_push(_all, _c.mirror());
    }
    _d.bones = _first.bones;
    _d.rate = _fps;
    _d.info = string(_options[$ "info"] ?? "");
    var _nb = array_length(_d.bones), _toes = [_options[$ "left_foot"], _options[$ "right_foot"]];
    for (var _s = 0; _s < 2; _s++)
    {
        if (_toes[_s] != undefined) _d.feet[_s] = _d.bone(_toes[_s]);
        else
        {
            var _side = _s == 0 ? "left" : "right", _tries = ["toe", "toebase", "toes", "foot", "ankle"];
            for (var _k = 0; _k < array_length(_tries) && _d.feet[_s] < 0; _k++) _d.feet[_s] = _d.bone(_side + _tries[_k]);
        }
        if (_d.feet[_s] < 0) return __motion_fail("which bones are the feet? Give left_foot and right_foot");
        var _up = _d.bones[_d.feet[_s]].parent;
        if (_up < 0 || _d.bones[_up].parent < 0) return __motion_fail("a foot needs a knee and a hip above it");
    }
    for (var _i = 0; _i < array_length(_all); _i++) { array_push(_d.clips, { name: _all[_i].name, start: _d.count, count: array_length(_all[_i].frames) }); _d.count += array_length(_all[_i].frames); }
    var _n = _d.count, _f = MOTION_FEATURES;
    _d.roots = array_create(_n * 3, 0);
    _d.hips = array_create(_n * 3, 0);
    _d.contacts = array_create(_n, 0);
    _d.features = array_create(_n * _f, 0);
    _d.turns = buffer_create(_n * _nb * 8, buffer_fixed, 2);
    var _toe = array_create(_n * 6, 0), _reach = max(1, round((_options[$ "smooth"] ?? 0.2) * _fps));
    for (var _i = 0; _i < array_length(_all); _i++)
    {
        var _start = _d.clips[_i].start, _len = _d.clips[_i].count, _fr = _all[_i].frames, _x = array_create(_len), _y = array_create(_len), _dx = array_create(_len), _dy = array_create(_len);
        // the root: under the hips, calm: hips swing with every step
        for (var _k = 0; _k < _len; _k++)
        {
            var _a = _fr[_k], _front = __motion_turn([_a[3], _a[4], _a[5], _a[6]], 0, 1, 0), _l = max(0.00001, point_distance(0, 0, _front[0], _front[1]));
            _x[_k] = _a[0]; _y[_k] = _a[1]; _dx[_k] = _front[0] / _l; _dy[_k] = _front[1] / _l;
        }
        for (var _k = 0; _k < _len; _k++)
        {
            var _sw = 0, _sx = 0, _sy = 0, _sdx = 0, _sdy = 0;
            for (var _j = -_reach * 2; _j <= _reach * 2; _j++)
            {
                // past the ends a clip goes on as it was
                var _at = clamp(_k + _j, 0, _len - 1), _more = _k + _j - _at, _g = exp(-2 * sqr(_j / _reach)), _p = _more < 0 ? 0 : _len - 2;
                _sw += _g;
                _sx += _g * (_x[_at] + (_more == 0 ? 0 : _more * (_x[_p + 1] - _x[_p])));
                _sy += _g * (_y[_at] + (_more == 0 ? 0 : _more * (_y[_p + 1] - _y[_p])));
                _sdx += _g * _dx[_at];
                _sdy += _g * _dy[_at];
            }
            var _o = (_start + _k) * 3;
            _d.roots[_o] = _sx / _sw;
            _d.roots[_o + 1] = _sy / _sw;
            _d.roots[_o + 2] = darctan2(-_sdx, _sdy);
        }
        // poses seen from the root
        for (var _k = 0; _k < _len; _k++)
        {
            var _a = _fr[_k], _o = (_start + _k) * 3, _yaw = _d.roots[_o + 2], _c = dcos(_yaw), _s = dsin(_yaw), _rx = _a[0] - _d.roots[_o], _ry = _a[1] - _d.roots[_o + 1];
            _d.hips[_o] = _rx * _c + _ry * _s;
            _d.hips[_o + 1] = _ry * _c - _rx * _s;
            _d.hips[_o + 2] = _a[2];
            var _q = __motion_mul([0, 0, dsin(-_yaw / 2), dcos(_yaw / 2)], [_a[3], _a[4], _a[5], _a[6]]), _b = (_start + _k) * _nb * 8;
            for (var _j = 0; _j < _nb; _j++) for (var _m = 0; _m < 4; _m++) buffer_poke(_d.turns, _b + _j * 8 + _m * 2, buffer_s16, clamp(round((_j == 0 ? _q[_m] : _a[_j * 4 + 3 + _m]) * 32767), -32767, 32767));
            for (var _side = 0; _side < 2; _side++)
            {
                var _p = __motion_place(_d, _start + _k, _d.feet[_side]), _t = (_start + _k) * 6 + _side * 3;
                _toe[_t] = _p[0]; _toe[_t + 1] = _p[1]; _toe[_t + 2] = _p[2];
            }
        }
    }
    __motion_features(_d, _toe);
    // every kind of number gets the same say, times its weight
    _d.average = array_create(_f, 0);
    _d.scale = array_create(_f, 1);
    var _wf = _options[$ "weight_feet"] ?? 1, _ws = _options[$ "weight_speed"] ?? 1, _wp = _options[$ "weight_path"] ?? 1, _ww = _options[$ "weight_way"] ?? 1.5;
    var _groups = [[0, 6, _wp], [6, 6, _ww], [12, 3, _wf], [15, 3, _wf], [18, 3, _ws], [21, 3, _ws], [24, 3, _ws]];
    for (var _g = 0; _g < array_length(_groups); _g++)
    {
        var _from = _groups[_g][0], _many = _groups[_g][1], _sum = 0;
        for (var _j = _from; _j < _from + _many; _j++)
        {
            var _s = 0, _q = 0;
            for (var _i = 0; _i < _n; _i++) _s += _d.features[_i * _f + _j];
            _s /= _n;
            for (var _i = 0; _i < _n; _i++) _q += sqr(_d.features[_i * _f + _j] - _s);
            _d.average[_j] = _s;
            _sum += sqrt(_q / _n);
        }
        for (var _j = _from; _j < _from + _many; _j++) _d.scale[_j] = _groups[_g][2] / max(0.0001, _sum / _many);
    }
    for (var _i = 0; _i < _n; _i++) for (var _j = 0; _j < _f; _j++) _d.features[_i * _f + _j] = clamp((_d.features[_i * _f + _j] - _d.average[_j]) * _d.scale[_j], -15.9, 15.9);
    _d.__prepare();
    return _d;
}

/// @ignore where a bone is in a frame, seen from the root
function __motion_place(_d, _frame, _bone)
{
    var _p = [0, 0, 0], _b = _bone, _t = _d.turns, _o = _frame * array_length(_d.bones) * 8;
    for (var _guard = 0; _guard < 200 && _b > 0; _guard++)
    {
        var _off = _d.bones[_b].offset, _up = _d.bones[_b].parent, _q = _o + _up * 8;
        _p[0] += _off[0]; _p[1] += _off[1]; _p[2] += _off[2];
        _p = __motion_turn([buffer_peek(_t, _q, buffer_s16) / 32767, buffer_peek(_t, _q + 2, buffer_s16) / 32767, buffer_peek(_t, _q + 4, buffer_s16) / 32767, buffer_peek(_t, _q + 6, buffer_s16) / 32767], _p[0], _p[1], _p[2]);
        _b = _up;
    }
    return [_p[0] + _d.hips[_frame * 3], _p[1] + _d.hips[_frame * 3 + 1], _p[2] + _d.hips[_frame * 3 + 2]];
}

/// @ignore what is compared, for each frame: 0-5 the path (x, y after 1/3, 2/3 and 1 s), 6-11 the way it looks then (x, y), 12-17 the feet's
/// places, 18-23 their speeds, 24-26 the hips' speed. All seen from the root. And which foot stands
function __motion_features(_d, _toe)
{
    var _fps = _d.rate, _r = _d.roots, _h = _d.hips, _fe = _d.features;
    for (var _i = 0; _i < array_length(_d.clips); _i++)
    {
        var _start = _d.clips[_i].start, _len = _d.clips[_i].count, _end = _start + _len - 1;
        for (var _n = _start; _n <= _end; _n++)
        {
            var _o = _n * MOTION_FEATURES, _x = _r[_n * 3], _y = _r[_n * 3 + 1], _yaw = _r[_n * 3 + 2], _c = dcos(_yaw), _s = dsin(_yaw);
            for (var _k = 0; _k < 3; _k++)
            {
                var _t = min(_end, _n + round((_k + 1) * _fps / 3)), _dx = _r[_t * 3] - _x, _dy = _r[_t * 3 + 1] - _y, _a = _r[_t * 3 + 2] - _yaw;
                _fe[_o + _k * 2] = _dx * _c + _dy * _s;
                _fe[_o + _k * 2 + 1] = _dy * _c - _dx * _s;
                _fe[_o + 6 + _k * 2] = -dsin(_a);
                _fe[_o + 7 + _k * 2] = dcos(_a);
            }
            // speeds: over the frames before and after, places in the space of this frame's root
            var _a = max(_start, _n - 1), _b = min(_end, _n + 1), _dt = max(1, _b - _a) / _fps;
            for (var _p = 0; _p < 3; _p++)
            {
                var _from = [0, 0, 0], _to = [0, 0, 0];
                for (var _e = 0; _e < 2; _e++)
                {
                    var _w = _e == 0 ? _a : _b, _px, _py, _pz;
                    if (_p < 2) { _px = _toe[_w * 6 + _p * 3]; _py = _toe[_w * 6 + _p * 3 + 1]; _pz = _toe[_w * 6 + _p * 3 + 2]; }
                    else { _px = _h[_w * 3]; _py = _h[_w * 3 + 1]; _pz = _h[_w * 3 + 2]; }
                    var _wc = dcos(_r[_w * 3 + 2]), _ws = dsin(_r[_w * 3 + 2]), _qx = _px * _wc - _py * _ws + _r[_w * 3] - _x, _qy = _px * _ws + _py * _wc + _r[_w * 3 + 1] - _y, _g = _e == 0 ? _from : _to;
                    _g[@ 0] = _qx * _c + _qy * _s;
                    _g[@ 1] = _qy * _c - _qx * _s;
                    _g[@ 2] = _pz;
                }
                var _v = _o + (_p < 2 ? 18 + _p * 3 : 24);
                for (var _j = 0; _j < 3; _j++) { _fe[_v + _j] = (_to[_j] - _from[_j]) / _dt; if (_p < 2) _fe[_o + 12 + _p * 3 + _j] = _toe[_n * 6 + _p * 3 + _j]; }
            }
        }
    }
    // a foot stands when its toes are low and hardly move
    for (var _p = 0; _p < 2; _p++)
    {
        var _heights = array_create(_d.count);
        for (var _n = 0; _n < _d.count; _n++) _heights[_n] = _toe[_n * 6 + _p * 3 + 2];
        array_sort(_heights, true);
        var _ground = _heights[floor(_d.count * 0.05)];
        for (var _n = 0; _n < _d.count; _n++)
        {
            var _o = _n * MOTION_FEATURES + 18 + _p * 3;
            if (_toe[_n * 6 + _p * 3 + 2] < _ground + 0.06 && sqrt(sqr(_fe[_o]) + sqr(_fe[_o + 1]) + sqr(_fe[_o + 2])) < 0.45) _d.contacts[_n] |= 1 << _p;
        }
    }
    _d.features = _fe;
}

/// @desc Writes a database into a file, so that a game needs no .bvh and no building. false when it can't
function motion_database_save(_database, _filename)
{
    var _b = motion_database_save_buffer(_database);
    if (_b == undefined || !is_string(_filename)) return false;
    buffer_save(_b, _filename);
    buffer_delete(_b);
    return true;
}
/// @desc The same into a new buffer: delete it when done
function motion_database_save_buffer(_database)
{
    if (!is_instanceof(_database, MotionDatabase) || _database.turns < 0) return __motion_fail("no database");
    var _d = _database, _b = buffer_create(1024, buffer_grow, 1), _n = array_length(_d.bones);
    buffer_write(_b, buffer_u32, 0x444D4D4B);
    buffer_write(_b, buffer_u32, 1);
    buffer_write(_b, buffer_f32, _d.rate);
    buffer_write(_b, buffer_u32, _d.count);
    buffer_write(_b, buffer_u16, _n);
    buffer_write(_b, buffer_u16, array_length(_d.clips));
    buffer_write(_b, buffer_s16, _d.feet[0]);
    buffer_write(_b, buffer_s16, _d.feet[1]);
    buffer_write(_b, buffer_string, _d.info);
    for (var _i = 0; _i < _n; _i++)
    {
        buffer_write(_b, buffer_string, _d.bones[_i].name);
        buffer_write(_b, buffer_s16, _d.bones[_i].parent);
        for (var _k = 0; _k < 3; _k++) buffer_write(_b, buffer_f32, _d.bones[_i].offset[_k]);
    }
    for (var _i = 0; _i < array_length(_d.clips); _i++) { buffer_write(_b, buffer_string, _d.clips[_i].name); buffer_write(_b, buffer_u32, _d.clips[_i].count); }
    for (var _i = 0; _i < MOTION_FEATURES; _i++) { buffer_write(_b, buffer_f32, _d.average[_i]); buffer_write(_b, buffer_f32, _d.scale[_i]); }
    for (var _i = 0; _i < _d.count * 3; _i++) { buffer_write(_b, buffer_f32, _d.roots[_i]); buffer_write(_b, buffer_f32, _d.hips[_i]); }
    for (var _i = 0; _i < _d.count; _i++) buffer_write(_b, buffer_u8, _d.contacts[_i]);
    for (var _i = 0; _i < _d.count * MOTION_FEATURES; _i++) buffer_write(_b, buffer_s16, round(_d.features[_i] * 2048));
    for (var _i = 0; _i < _d.count * _n * 4; _i++) buffer_write(_b, buffer_s16, buffer_peek(_d.turns, _i * 2, buffer_s16));
    return _b;
}
/// @desc Loads a file of motion_database_save. undefined and motion_last_error() when it can't
function motion_database_load(_filename)
{
    if (!is_string(_filename) || !file_exists(_filename)) return __motion_fail("no such file: " + string(_filename));
    var _b = buffer_load(_filename);
    if (_b < 0) return __motion_fail("can't read " + _filename);
    var _d = motion_database_load_buffer(_b);
    buffer_delete(_b);
    return _d;
}
/// @desc The same from a buffer, from its start. The buffer can be deleted afterwards
function motion_database_load_buffer(_b)
{
    if (!is_numeric(_b) || !buffer_exists(_b)) return __motion_fail("no buffer");
    var _size = buffer_get_size(_b), _d = new MotionDatabase(), _f = MOTION_FEATURES;
    if (_size < 32 || buffer_peek(_b, 0, buffer_u32) != 0x444D4D4B) return __motion_fail("not a motion database");
    if (buffer_peek(_b, 4, buffer_u32) != 1) return __motion_fail("a motion database of a newer version");
    buffer_seek(_b, buffer_seek_start, 8);
    _d.rate = buffer_read(_b, buffer_f32);
    var _count = buffer_read(_b, buffer_u32), _n = buffer_read(_b, buffer_u16), _nc = buffer_read(_b, buffer_u16);
    _d.feet[0] = buffer_read(_b, buffer_s16);
    _d.feet[1] = buffer_read(_b, buffer_s16);
    if (_count < 2 || _n < 3 || _nc < 1 || _count * (25 + _f * 2 + _n * 8) + _f * 8 > _size || !(_d.rate >= 5 && _d.rate <= 240) || _d.feet[0] < 2 || _d.feet[1] < 2 || _d.feet[0] >= _n || _d.feet[1] >= _n) return __motion_fail("the motion database is damaged");
    _d.info = buffer_read(_b, buffer_string);
    for (var _i = 0; _i < _n; _i++)
    {
        if (buffer_tell(_b) + 15 > _size) return __motion_fail("the motion database is damaged");
        var _name = buffer_read(_b, buffer_string), _up = buffer_read(_b, buffer_s16), _x = buffer_read(_b, buffer_f32), _y = buffer_read(_b, buffer_f32), _z = buffer_read(_b, buffer_f32);
        if (_up >= _i || _up < (_i == 0 ? -1 : 0)) return __motion_fail("the motion database is damaged");
        array_push(_d.bones, { name: _name, parent: _up, offset: [_x, _y, _z] });
    }
    for (var _s = 0; _s < 2; _s++) { var _up = _d.bones[_d.feet[_s]].parent; if (_up < 1 || _d.bones[_up].parent < 1) { if (_up < 0 || _d.bones[_up].parent < 0) return __motion_fail("the motion database is damaged"); } }
    var _sum = 0;
    for (var _i = 0; _i < _nc; _i++)
    {
        if (buffer_tell(_b) + 5 > _size) return __motion_fail("the motion database is damaged");
        var _name = buffer_read(_b, buffer_string), _len = buffer_read(_b, buffer_u32);
        array_push(_d.clips, { name: _name, start: _sum, count: _len });
        _sum += _len;
    }
    var _at = buffer_tell(_b);
    if (_sum != _count || _at + _f * 8 + _count * (25 + _f * 2 + _n * 8) > _size) return __motion_fail("the motion database is damaged");
    _d.count = _count;
    for (var _i = 0; _i < _f; _i++) { _d.average[_i] = buffer_read(_b, buffer_f32); _d.scale[_i] = buffer_read(_b, buffer_f32); }
    _d.roots = array_create(_count * 3, 0);
    _d.hips = array_create(_count * 3, 0);
    for (var _i = 0; _i < _count * 3; _i++) { _d.roots[_i] = buffer_read(_b, buffer_f32); _d.hips[_i] = buffer_read(_b, buffer_f32); }
    _d.contacts = array_create(_count, 0);
    for (var _i = 0; _i < _count; _i++) _d.contacts[_i] = buffer_read(_b, buffer_u8);
    _d.features = array_create(_count * _f, 0);
    for (var _i = 0; _i < _count * _f; _i++) _d.features[_i] = buffer_read(_b, buffer_s16) / 2048;
    _d.turns = buffer_create(_count * _n * 8, buffer_fixed, 2);
    buffer_copy(_b, buffer_tell(_b), _count * _n * 8, _d.turns, 0);
    _d.__prepare();
    return _d;
}

// ------------------------------------------------------------------------------------------------------------------------------- controller
/// @desc A character that moves by motion matching. Call update() every frame, then use x, y, yaw and the pose
function motion_controller_create(_database, _x = 0, _y = 0, _yaw = 0)
{
    if (!is_instanceof(_database, MotionDatabase) || _database.turns < 0) return __motion_fail("no database");
    return new MotionController(_database, _x, _y, _yaw);
}

/// @ignore Use motion_controller_create
function MotionController(_database, _x, _y, _yaw) constructor
{
    database = _database;
    // settings
    search_every = 0.1;       // seconds between two searches
    respond = 0.27;           // seconds until half of a change of speed is done
    respond_turn = 0.20;      // the same for the way it looks
    blend = 0.09;             // seconds until half of the difference after a jump in the recordings is gone
    follow = 0.20;            // seconds until half of the distance between the character and its goal point is gone
    follow_most = 0.30;       // metres: it is never farther from it
    foot_lock = true;         // standing feet stay where they are
    foot_reach = 0.25;        // metres: a foot that would have to stay behind farther is let go
    foot_height = 0;          // metres: added to the height of the feet, for characters with thick soles
    ground = undefined;       // function(x, y) that gives the height of the floor; undefined = flat at z
    // what comes out
    x = _x;
    y = _y;
    z = 0;
    yaw = _yaw;               // degrees, seen from above against the clock in GameMaker's z-up space; 0 looks to +y
    goal = { x: _x, y: _y, yaw: _yaw, vx: 0, vy: 0, turn: 0, ax: 0, ay: 0 }; // the point that follows the stick; the character follows it
    pose = [];                // x, y, z, w of each bone against its parent
    hips = [0, 0, 0];         // where the hips are, seen from x, y, z and yaw
    places = [];              // after update(): x, y, z of each bone in the room
    turns = [];               // after update(): x, y, z, w of each bone in the room
    frame = 0;                // where it is in the database, with a fraction
    cost = 0;                 // how well it fits: 0 is perfect
    jumps = 0;                // how often it went to another place in the recordings
    searches = 0;
    feet_down = [false, false];
    path_wanted = [];         // x, y, yaw now and after 1/3, 2/3, 1 s: where it is told to go
    path_matched = [];        // the same as the recording goes on
    query = array_create(MOTION_FEATURES, 0);

    __bones = array_length(_database.bones);
    __parent = array_create(__bones, -1);
    __offset = array_create(__bones * 3, 0);
    for (var _i = 0; _i < __bones; _i++) { __parent[_i] = _database.bones[_i].parent; for (var _k = 0; _k < 3; _k++) __offset[_i * 3 + _k] = _database.bones[_i].offset[_k]; }
    __off = array_create(__bones * 3, 0);   // what is left of old differences: turns
    __spin = array_create(__bones * 3, 0);  // and their speeds
    __hoff = [0, 0, 0, 0, 0, 0];
    pose = array_create(__bones * 4, 0);
    places = array_create(__bones * 3, 0);
    turns = array_create(__bones * 4, 0);
    __wait = 0;
    __wish = [0, 0, 0];
    __lock = [{ on: false, x: 0, y: 0, z: 0, ox: 0, oy: 0, oz: 0, free: true }, { on: false, x: 0, y: 0, z: 0, ox: 0, oy: 0, oz: 0, free: true }];
    __floor = 0;
    __fresh = true;
    __rest = undefined;

    /// @desc Puts it somewhere else, at once
    static teleport = function(_x, _y, _yaw = yaw)
    {
        x = _x; y = _y; yaw = _yaw;
        goal = { x: _x, y: _y, yaw: _yaw, vx: 0, vy: 0, turn: 0, ax: 0, ay: 0 };
        for (var _i = 0; _i < __bones * 3; _i++) { __off[_i] = 0; __spin[_i] = 0; }
        for (var _i = 0; _i < 6; _i++) __hoff[_i] = 0;
        __lock[0].on = false; __lock[1].on = false;
        __lock[0].ox = 0; __lock[0].oy = 0; __lock[0].oz = 0;
        __lock[1].ox = 0; __lock[1].oy = 0; __lock[1].oz = 0;
        __wait = 0;
        __fresh = true;
    };

    /// @ignore a turn and a hips' place of the database between two frames
    static __read = function(_at, _pose, _hips)
    {
        var _d = database, _a = floor(_at), _b = min(_a + 1, _d.last[_a]), _u = _at - _a, _v = 1 - _u, _t = _d.turns, _n = __bones * 8, _oa = _a * _n, _ob = _b * _n, _h = _d.hips;
        for (var _i = 0; _i < __bones; _i++)
        {
            var _p = _i * 8, _ax = buffer_peek(_t, _oa + _p, buffer_s16), _ay = buffer_peek(_t, _oa + _p + 2, buffer_s16), _az = buffer_peek(_t, _oa + _p + 4, buffer_s16), _aw = buffer_peek(_t, _oa + _p + 6, buffer_s16);
            var _bx = buffer_peek(_t, _ob + _p, buffer_s16), _by = buffer_peek(_t, _ob + _p + 2, buffer_s16), _bz = buffer_peek(_t, _ob + _p + 4, buffer_s16), _bw = buffer_peek(_t, _ob + _p + 6, buffer_s16);
            var _s = _ax * _bx + _ay * _by + _az * _bz + _aw * _bw < 0 ? -_u : _u, _x = _ax * _v + _bx * _s, _y = _ay * _v + _by * _s, _z = _az * _v + _bz * _s, _w = _aw * _v + _bw * _s, _l = 1 / max(1, sqrt(_x * _x + _y * _y + _z * _z + _w * _w)), _o = _i * 4;
            _pose[@ _o] = _x * _l;
            _pose[@ _o + 1] = _y * _l;
            _pose[@ _o + 2] = _z * _l;
            _pose[@ _o + 3] = _w * _l;
        }
        for (var _k = 0; _k < 3; _k++) _hips[@ _k] = _h[_a * 3 + _k] * _v + _h[_b * 3 + _k] * _u;
    };

    /// @ignore the goal point after some time: the spring that update() uses
    static __ahead = function(_goal, _wx, _wy, _wyaw, _t)
    {
        var _k = 1.6783469 / max(0.001, respond), _e = exp(-_k * _t), _jx = _goal.vx - _wx, _jy = _goal.vy - _wy, _jax = _goal.ax + _jx * _k, _jay = _goal.ay + _jy * _k;
        var _kt = 1.6783469 / max(0.001, respond_turn), _et = exp(-_kt * _t), _dy = __motion_wrap(_goal.yaw - _wyaw), _ja = _goal.turn + _dy * _kt;
        return {
            x: _goal.x + _wx * _t + _e * (-_jax / (_k * _k) + (-_jx - _jax * _t) / _k) + _jax / (_k * _k) + _jx / _k,
            y: _goal.y + _wy * _t + _e * (-_jay / (_k * _k) + (-_jy - _jay * _t) / _k) + _jay / (_k * _k) + _jy / _k,
            vx: _wx + _e * (_jx + _jax * _t), vy: _wy + _e * (_jy + _jay * _t),
            ax: _e * (_goal.ax - _jax * _k * _t), ay: _e * (_goal.ay - _jay * _k * _t),
            yaw: _wyaw + _et * (_dy + _ja * _t), turn: _et * (_goal.turn - _ja * _kt * _t)
        };
    };

    /// @desc A step of time. vx, vy: the wanted speed in metres a second. look: the way to look in degrees; undefined = where it goes
    static update = function(_seconds, _vx = 0, _vy = 0, _look = undefined)
    {
        var _d = database;
        if (_d.turns < 0) return;
        _seconds = is_numeric(_seconds) && !is_nan(_seconds) ? clamp(_seconds, 0, 0.1) : 0;
        _vx = is_numeric(_vx) && !is_nan(_vx) && !is_infinity(_vx) ? clamp(_vx, -50, 50) : 0;
        _vy = is_numeric(_vy) && !is_nan(_vy) && !is_infinity(_vy) ? clamp(_vy, -50, 50) : 0;
        var _speed = point_distance(0, 0, _vx, _vy), _way = is_numeric(_look) && !is_nan(_look) && !is_infinity(_look) ? _look mod 360 : (_speed > 0.05 ? darctan2(-_vx, _vy) : goal.yaw);
        // a sudden other wish is answered at once
        if (point_distance(_vx, _vy, __wish[0], __wish[1]) > 0.8 || abs(__motion_wrap(_way - __wish[2])) > 50) __wait = min(__wait, 0);
        __wish[0] = _vx; __wish[1] = _vy; __wish[2] = _way;
        goal = __ahead(goal, _vx, _vy, _way, _seconds);

        // the wanted path and the query
        var _c = dcos(yaw), _s = dsin(yaw), _q = query, _m = _d.average, _sc = _d.scale;
        path_wanted = [[goal.x, goal.y, goal.yaw]];
        for (var _k = 0; _k < 3; _k++)
        {
            var _p = __ahead(goal, _vx, _vy, _way, (_k + 1) / 3), _dx = _p.x - x, _dy = _p.y - y, _a = _p.yaw - yaw;
            array_push(path_wanted, [_p.x, _p.y, _p.yaw]);
            _q[_k * 2] = (_dx * _c + _dy * _s - _m[_k * 2]) * _sc[_k * 2];
            _q[_k * 2 + 1] = (_dy * _c - _dx * _s - _m[_k * 2 + 1]) * _sc[_k * 2 + 1];
            _q[6 + _k * 2] = (-dsin(_a) - _m[6 + _k * 2]) * _sc[6 + _k * 2];
            _q[7 + _k * 2] = (dcos(_a) - _m[7 + _k * 2]) * _sc[7 + _k * 2];
        }
        __wait -= _seconds;
        var _now = floor(frame), _end = _d.last[_now];
        if (__wait <= 0 || __fresh || frame + _seconds * _d.rate >= _end)
        {
            __wait = search_every;
            searches++;
            var _best = -1, _cost = infinity;
            // the body as it is now: from the recording
            var _o = _now * MOTION_FEATURES;
            if (__fresh) for (var _j = 12; _j < MOTION_FEATURES; _j++) _q[_j] = 0 - (_j >= 18 ? _m[_j] * _sc[_j] : 0);
            else
            {
                for (var _j = 12; _j < MOTION_FEATURES; _j++) _q[_j] = _d.features[_o + _j];
                if (frame + _d.rate / 3 < _end) // to go on is the best there is, unless something is clearly better
                {
                    _best = _now;
                    _cost = 0;
                    for (var _j = 0; _j < 12; _j++) _cost += sqr(_q[_j] - _d.features[_o + _j]);
                    _cost *= 0.92;
                }
            }
            var _r = _d.search(_q, ceil(_d.rate / 3), _best, _cost);
            cost = _r[1];
            if (_r[0] >= 0 && (_r[0] != _best || __fresh)) __jump(_r[0]);
        }
        __fresh = false;

        // the recording goes on, and with it the root
        var _from = frame;
        frame = min(frame + _seconds * _d.rate, _d.last[floor(frame)]);
        var _ra = __root(_from), _rb = __root(frame), _ac = dcos(_ra[2]), _as = dsin(_ra[2]), _rx = _rb[0] - _ra[0], _ry = _rb[1] - _ra[1], _lx = _rx * _ac + _ry * _as, _ly = _ry * _ac - _rx * _as;
        x += _lx * _c - _ly * _s;
        y += _lx * _s + _ly * _c;
        yaw += __motion_wrap(_rb[2] - _ra[2]);
        // and it is drawn to its goal point, by no more than it moves by itself: a still character doesn't slide
        var _pull = 1 - exp(-0.6931472 * _seconds / max(0.001, follow)), _ex = goal.x - x, _ey = goal.y - y, _far = point_distance(0, 0, _ex, _ey), _most = (0.02 + 0.5 * point_distance(0, 0, _rx, _ry) / max(0.0001, _seconds)) * _seconds, _go = min(_far * _pull, _most);
        if (_far - _go > follow_most) _go = _far - follow_most;
        if (_far > 0.0001) { x += _ex / _far * _go; y += _ey / _far * _go; }
        var _ed = __motion_wrap(goal.yaw - yaw), _turned = abs(_ed) * _pull, _allowed = (4 + 0.5 * abs(__motion_wrap(_rb[2] - _ra[2])) / max(0.0001, _seconds) + 45 * min(1, _speed)) * _seconds;
        _turned = min(_turned, _allowed);
        if (abs(_ed) - _turned > 60) _turned = abs(_ed) - 60;
        yaw = __motion_wrap(yaw + sign(_ed) * _turned);

        __pose(_seconds);
        __feet(_seconds);
        // where the recording goes from here
        path_matched = [[x, y, yaw]];
        for (var _k = 0; _k < 3; _k++)
        {
            var _t = min(_d.last[floor(frame)], frame + (_k + 1) * _d.rate / 3), _r = __root(_t), _dx = _r[0] - _rb[0], _dy = _r[1] - _rb[1], _bc = dcos(yaw - _rb[2]), _bs = dsin(yaw - _rb[2]);
            array_push(path_matched, [x + _dx * _bc - _dy * _bs, y + _dx * _bs + _dy * _bc, yaw + _r[2] - _rb[2]]);
        }
    };

    /// @ignore
    static __root = function(_at)
    {
        var _r = database.roots, _a = floor(_at), _b = min(_a + 1, database.last[_a]), _u = _at - _a, _y = _r[_a * 3 + 2];
        return [lerp(_r[_a * 3], _r[_b * 3], _u), lerp(_r[_a * 3 + 1], _r[_b * 3 + 1], _u), _y + __motion_wrap(_r[_b * 3 + 2] - _y) * _u];
    };

    /// @ignore to another place in the recordings: the difference is kept and fades ("inertialization")
    static __jump = function(_to)
    {
        var _d = database;
        if (!__fresh)
        {
            static _p0 = []; static _p1 = []; static _q0 = []; static _q1 = [];
            static _h0 = [0, 0, 0]; static _h1 = [0, 0, 0]; static _g0 = [0, 0, 0]; static _g1 = [0, 0, 0];
            var _step = 0.5, _a = max(frame - _step, _d.last[floor(frame)] - _d.clips[__clip(floor(frame))].count + 1), _b = min(_to + _step, _d.last[_to]);
            __read(frame, _p1, _h1);
            __read(_a, _p0, _h0);
            __read(_to, _q0, _g0);
            __read(_b, _q1, _g1);
            var _ta = _d.rate / max(0.001, frame - _a), _tb = _d.rate / max(0.001, _b - _to);
            // written out without __motion_mul and others: calls and new arrays are what costs time here
            var _move = frame - _a > 0.001 ? 2 * _ta : 0, _move2 = _b - _to > 0.001 ? 2 * _tb : 0, _off = __off, _spin = __spin;
            for (var _i = 0; _i < __bones; _i++)
            {
                var _o = _i * 4, _r = _i * 3, _px = _p1[_o], _py = _p1[_o + 1], _pz = _p1[_o + 2], _pw = _p1[_o + 3];
                var _gx = -_q0[_o], _gy = -_q0[_o + 1], _gz = -_q0[_o + 2], _gw = _q0[_o + 3];
                // the old difference on the old pose
                var _ex = _off[_r], _ey = _off[_r + 1], _ez = _off[_r + 2], _l = sqrt(_ex * _ex + _ey * _ey + _ez * _ez), _k = _l < 0.0001 ? 0.5 : sin(_l / 2) / _l, _ew = cos(_l / 2);
                _ex *= _k; _ey *= _k; _ez *= _k;
                var _fx = _ew * _px + _ex * _pw + _ey * _pz - _ez * _py, _fy = _ew * _py - _ex * _pz + _ey * _pw + _ez * _px, _fz = _ew * _pz + _ex * _py - _ey * _px + _ez * _pw, _fw = _ew * _pw - _ex * _px - _ey * _py - _ez * _pz;
                // times the new pose turned round, as axis times angle
                var _dx = _fw * _gx + _fx * _gw + _fy * _gz - _fz * _gy, _dy = _fw * _gy - _fx * _gz + _fy * _gw + _fz * _gx, _dz = _fw * _gz + _fx * _gy - _fy * _gx + _fz * _gw, _dw = _fw * _gw - _fx * _gx - _fy * _gy - _fz * _gz;
                _l = sqrt(_dx * _dx + _dy * _dy + _dz * _dz);
                _k = (_l < 0.0001 ? 2 : 2 * arctan2(_l, abs(_dw)) / _l) * (_dw < 0 ? -1 : 1);
                _off[@ _r] = _dx * _k; _off[@ _r + 1] = _dy * _k; _off[@ _r + 2] = _dz * _k;
                // the speeds: in half a frame a bone turns little, so twice the vector part is the angle
                var _x = -_p0[_o], _y = -_p0[_o + 1], _z = -_p0[_o + 2], _w = _p0[_o + 3], _s = (_pw * _w - _px * _x - _py * _y - _pz * _z < 0 ? -1 : 1) * _move;
                var _nx = _q1[_o], _ny = _q1[_o + 1], _nz = _q1[_o + 2], _nw = _q1[_o + 3], _t = (_nw * _gw - _nx * _gx - _ny * _gy - _nz * _gz < 0 ? -1 : 1) * _move2;
                _spin[@ _r] += clamp((_pw * _x + _px * _w + _py * _z - _pz * _y) * _s - (_nw * _gx + _nx * _gw + _ny * _gz - _nz * _gy) * _t, -20, 20);
                _spin[@ _r + 1] += clamp((_pw * _y - _px * _z + _py * _w + _pz * _x) * _s - (_nw * _gy - _nx * _gz + _ny * _gw + _nz * _gx) * _t, -20, 20);
                _spin[@ _r + 2] += clamp((_pw * _z + _px * _y - _py * _x + _pz * _w) * _s - (_nw * _gz + _nx * _gy - _ny * _gx + _nz * _gw) * _t, -20, 20);
            }
            for (var _k = 0; _k < 3; _k++) { __hoff[_k] += _h1[_k] - _g0[_k]; __hoff[_k + 3] += clamp((_h1[_k] - _h0[_k]) * _ta - (_g1[_k] - _g0[_k]) * _tb, -3, 3); }
            jumps++;
        }
        frame = _to;
    };
    /// @ignore
    static __clip = function(_frame) { var _c = database.clips; for (var _i = array_length(_c) - 1; _i > 0; _i--) if (_c[_i].start <= _frame) return _i; return 0; };
    /// @desc Where it is told to go: [x, y, yaw] of its goal point in so many seconds, if the wish stays as it is
    static wanted_at = function(_seconds) { var _p = __ahead(goal, __wish[0], __wish[1], __wish[2], max(0, _seconds)); return [_p.x, _p.y, _p.yaw]; };
    /// @desc Where the recording goes from here: [x, y, yaw] in so many seconds, if it is not changed
    static matched_at = function(_seconds)
    {
        var _a = __root(frame), _b = __root(clamp(frame + _seconds * database.rate, 0, database.last[floor(frame)])), _t = yaw - _a[2], _c = dcos(_t), _s = dsin(_t), _dx = _b[0] - _a[0], _dy = _b[1] - _a[1];
        return [x + _dx * _c - _dy * _s, y + _dx * _s + _dy * _c, yaw + _b[2] - _a[2]];
    };
    /// @desc The name of the clip it is in now
    static clip_name = function() { return database.clips[__clip(floor(frame))].name; };

    /// @ignore the pose of now
    static __pose = function(_seconds)
    {
        __read(frame, pose, hips);
        var _k = 1.6783469 / max(0.001, blend), _e = exp(-_k * _seconds), _o = __off, _v = __spin, _p = pose;
        for (var _i = 0; _i < __bones; _i++)
        {
            var _r = _i * 3, _x = _o[_r], _y = _o[_r + 1], _z = _o[_r + 2], _vx = _v[_r], _vy = _v[_r + 1], _vz = _v[_r + 2];
            if (abs(_x) + abs(_y) + abs(_z) + abs(_vx) + abs(_vy) + abs(_vz) < 0.0005) continue; // faded: nothing to see any more
            var _ax = _vx + _x * _k, _ay = _vy + _y * _k, _az = _vz + _z * _k, _ks = _k * _seconds;
            _x = _e * (_x + _ax * _seconds); _y = _e * (_y + _ay * _seconds); _z = _e * (_z + _az * _seconds);
            _o[@ _r] = _x; _o[@ _r + 1] = _y; _o[@ _r + 2] = _z;
            _v[@ _r] = _e * (_vx - _ax * _ks); _v[@ _r + 1] = _e * (_vy - _ay * _ks); _v[@ _r + 2] = _e * (_vz - _az * _ks);
            // the difference as a quaternion, times the pose
            var _b = _i * 4, _l = sqrt(_x * _x + _y * _y + _z * _z), _t = _l < 0.0001 ? 0.5 : sin(_l / 2) / _l, _w = cos(_l / 2), _px = _p[_b], _py = _p[_b + 1], _pz = _p[_b + 2], _pw = _p[_b + 3];
            _x *= _t; _y *= _t; _z *= _t;
            _p[@ _b] = _w * _px + _x * _pw + _y * _pz - _z * _py;
            _p[@ _b + 1] = _w * _py - _x * _pz + _y * _pw + _z * _px;
            _p[@ _b + 2] = _w * _pz + _x * _py - _y * _px + _z * _pw;
            _p[@ _b + 3] = _w * _pw - _x * _px - _y * _py - _z * _pz;
        }
        for (var _j = 0; _j < 3; _j++)
        {
            var _y = __hoff[_j + 3] + __hoff[_j] * _k;
            __hoff[_j] = _e * (__hoff[_j] + _y * _seconds);
            __hoff[_j + 3] = _e * (__hoff[_j + 3] - _y * _k * _seconds);
            hips[_j] += __hoff[_j];
        }
        var _z = ground == undefined ? z : ground(x, y);
        __floor = __fresh || _seconds <= 0 ? _z : _z + (__floor - _z) * exp(-12 * _seconds);
        if (ground != undefined) z = __floor;
        __room(0);
    };

    /// @ignore places and turns of the bones in the room, from bone "first" on
    static __room = function(_first)
    {
        var _p = pose, _t = turns, _at = places, _off = __offset, _up = __parent;
        for (var _i = _first; _i < __bones; _i++)
        {
            var _o = _i * 4, _w = _i * 3, _x = _p[_o], _y = _p[_o + 1], _z = _p[_o + 2], _s = _p[_o + 3], _ax, _ay, _az, _as, _px, _py, _pz, _vx, _vy, _vz;
            if (_i == 0)
            {
                _ax = 0; _ay = 0; _az = dsin(yaw / 2); _as = dcos(yaw / 2);
                _px = x; _py = y; _pz = z;
                _vx = hips[0]; _vy = hips[1]; _vz = hips[2];
            }
            else
            {
                var _u = _up[_i] * 4, _r = _up[_i] * 3;
                _ax = _t[_u]; _ay = _t[_u + 1]; _az = _t[_u + 2]; _as = _t[_u + 3];
                _px = _at[_r]; _py = _at[_r + 1]; _pz = _at[_r + 2];
                _vx = _off[_w]; _vy = _off[_w + 1]; _vz = _off[_w + 2];
            }
            var _tx = 2 * (_ay * _vz - _az * _vy), _ty = 2 * (_az * _vx - _ax * _vz), _tz = 2 * (_ax * _vy - _ay * _vx);
            _at[_w] = _px + _vx + _as * _tx + _ay * _tz - _az * _ty;
            _at[_w + 1] = _py + _vy + _as * _ty + _az * _tx - _ax * _tz;
            _at[_w + 2] = _pz + _vz + _as * _tz + _ax * _ty - _ay * _tx;
            _t[_o] = _as * _x + _ax * _s + _ay * _z - _az * _y;
            _t[_o + 1] = _as * _y - _ax * _z + _ay * _s + _az * _x;
            _t[_o + 2] = _as * _z + _ax * _y - _ay * _x + _az * _s;
            _t[_o + 3] = _as * _s - _ax * _x - _ay * _y - _az * _z;
        }
    };

    /// @ignore standing feet stay
    static __feet = function(_seconds)
    {
        var _d = database, _first = __bones, _down = _d.contacts[clamp(round(frame), 0, _d.count - 1)], _fade = exp(-0.6931472 * _seconds / 0.06);
        for (var _s = 0; _s < 2; _s++)
        {
            var _toe = _d.feet[_s], _l = __lock[_s], _t = _toe * 3, _px = places[_t], _py = places[_t + 1], _pz = places[_t + 2] + foot_height;
            if (ground != undefined) _pz += ground(_px, _py) - z;
            var _stands = (_down & (1 << _s)) != 0;
            feet_down[_s] = _stands;
            if (!_stands) _l.free = true;
            if (!foot_lock) { _l.on = false; if (ground == undefined && foot_height == 0) continue; }
            var _was_x = _l.on ? _l.x : _px + _l.ox, _was_y = _l.on ? _l.y : _py + _l.oy, _was_z = _l.on ? _l.z : _pz + _l.oz;
            if (_l.on && (!_stands || point_distance(_l.x, _l.y, _px, _py) > foot_reach))
            {
                _l.on = false;
                if (_stands) _l.free = false; // too far behind: a quick small step, then it stands again
                _l.ox = _l.x - _px; _l.oy = _l.y - _py; _l.oz = _l.z - _pz;
            }
            else if (!_l.on && _stands && foot_lock && (_l.free || abs(_l.ox) + abs(_l.oy) < 0.02)) { _l.on = true; _l.x = _was_x; _l.y = _was_y; _l.z = _pz; }
            if (!_l.on) { _l.ox *= _fade; _l.oy *= _fade; _l.oz *= _fade; }
            var _x = _l.on ? _l.x : _px + _l.ox, _y = _l.on ? _l.y : _py + _l.oy, _z = _pz + (_l.on ? 0 : _l.oz);
            if (_l.on) _l.z = _z;
            _x -= places[_t]; _y -= places[_t + 1]; _z -= places[_t + 2];
            if (abs(_x) + abs(_y) + abs(_z) < 0.0002) continue;
            _first = min(_first, __leg(_toe, _x, _y, _z));
        }
        if (_first < __bones) __room(_first);
    };

    /// @ignore moves the toes, the ankle keeps its turn in the room. Gives the first bone that changed
    static __leg = function(_toe, _dx, _dy, _dz)
    {
        var _an = __parent[_toe], _kn = __parent[_an], _hi = __parent[_kn], _a = _an * 3, _k = _kn * 3, _h = _hi * 3, _p = places;
        if (_hi < 0) return __bones;
        var _hx = _p[_h], _hy = _p[_h + 1], _hz = _p[_h + 2], _ux = _p[_k] - _hx, _uy = _p[_k + 1] - _hy, _uz = _p[_k + 2] - _hz, _lx = _p[_a] - _p[_k], _ly = _p[_a + 1] - _p[_k + 1], _lz = _p[_a + 2] - _p[_k + 2];
        var _l1 = sqrt(_ux * _ux + _uy * _uy + _uz * _uz), _l2 = sqrt(_lx * _lx + _ly * _ly + _lz * _lz), _gx = _p[_a] + _dx - _hx, _gy = _p[_a + 1] + _dy - _hy, _gz = _p[_a + 2] + _dz - _hz, _far = sqrt(_gx * _gx + _gy * _gy + _gz * _gz);
        if (_l1 < 0.001 || _l2 < 0.001 || _far < 0.001) return __bones;
        // a leg gets never quite straight, and not straighter by the lock than 99.5 %, unless the recording had it so
        var _ox = _ux + _lx, _oy = _uy + _ly, _oz = _uz + _lz, _old = sqrt(_ox * _ox + _oy * _oy + _oz * _oz), _most = max(_old, (_l1 + _l2) * 0.995), _want = clamp(_far, abs(_l1 - _l2) + 0.001, min(_most, (_l1 + _l2) * 0.99999));
        _gx *= _want / _far; _gy *= _want / _far; _gz *= _want / _far;
        // the knee's side: as it is
        var _dot = (_ux * _ox + _uy * _oy + _uz * _oz) / max(0.000001, _old * _old), _bx = _ux - _ox * _dot, _by = _uy - _oy * _dot, _bz = _uz - _oz * _dot, _bl = sqrt(_bx * _bx + _by * _by + _bz * _bz);
        if (_bl < 0.002) { var _fr = __motion_turn([turns[_h / 3 * 4], turns[_h / 3 * 4 + 1], turns[_h / 3 * 4 + 2], turns[_h / 3 * 4 + 3]], 0, 1, 0); _bx = _fr[0]; _by = _fr[1]; _bz = _fr[2]; }
        var _sw = __motion_between(_ox, _oy, _oz, _gx, _gy, _gz), _side = __motion_turn(_sw, _bx, _by, _bz);
        _dot = (_side[0] * _gx + _side[1] * _gy + _side[2] * _gz) / (_want * _want);
        _bx = _side[0] - _gx * _dot; _by = _side[1] - _gy * _dot; _bz = _side[2] - _gz * _dot;
        _bl = max(0.000001, sqrt(_bx * _bx + _by * _by + _bz * _bz));
        var _c = clamp((_l1 * _l1 + _want * _want - _l2 * _l2) / (2 * _l1 * _want), -1, 1), _along = _c * _l1 / _want, _out = sqrt(1 - _c * _c) * _l1 / _bl;
        var _nx = _gx * _along + _bx * _out, _ny = _gy * _along + _by * _out, _nz = _gz * _along + _bz * _out;
        // upper leg, lower leg, and the ankle back to where it looked
        __aim(_hi, _ux, _uy, _uz, _nx, _ny, _nz);
        __aim(_kn, _lx, _ly, _lz, _gx - _nx, _gy - _ny, _gz - _nz);
        __set(_an, [turns[_an * 4], turns[_an * 4 + 1], turns[_an * 4 + 2], turns[_an * 4 + 3]]);
        return _hi;
    };
    /// @ignore turns a bone in the room so that one direction becomes another
    static __aim = function(_bone, _ax, _ay, _az, _bx, _by, _bz)
    {
        var _o = _bone * 4, _q = __motion_mul(__motion_between(_ax, _ay, _az, _bx, _by, _bz), [turns[_o], turns[_o + 1], turns[_o + 2], turns[_o + 3]]);
        __set(_bone, _q);
        array_copy(turns, _o, _q, 0, 4);
    };
    /// @ignore the pose of a bone for a turn in the room
    static __set = function(_bone, _q)
    {
        var _u = __parent[_bone] * 4, _r = _u < 0 ? _q : __motion_mul([-turns[_u], -turns[_u + 1], -turns[_u + 2], turns[_u + 3]], _q);
        array_copy(pose, _bone * 4, _r, 0, 4);
    };

    /// @desc A bone's matrix in the room, for matrix_set or to put something into a hand
    static bone_matrix = function(_bone)
    {
        if (is_string(_bone)) _bone = database.bone(_bone);
        if (!is_numeric(_bone) || !(_bone >= 0 && _bone < __bones)) return matrix_build_identity();
        _bone = floor(_bone);
        var _q = _bone * 4, _p = _bone * 3, _x = turns[_q], _y = turns[_q + 1], _z = turns[_q + 2], _w = turns[_q + 3];
        return [1 - 2 * (_y * _y + _z * _z), 2 * (_x * _y + _z * _w), 2 * (_x * _z - _y * _w), 0, 2 * (_x * _y - _z * _w), 1 - 2 * (_x * _x + _z * _z), 2 * (_y * _z + _x * _w), 0, 2 * (_x * _z + _y * _w), 2 * (_y * _z - _x * _w), 1 - 2 * (_x * _x + _y * _y), 0, places[_p], places[_p + 1], places[_p + 2], 1];
    };
    /// @desc The pose into a buffer: for each bone 10 f32: place against its parent (x, y, z), rotation (x, y, z, w), size (1, 1, 1).
    /// The hips' place is seen from the character. Gives the number of bytes
    static write_pose = function(_buffer, _offset = 0)
    {
        for (var _i = 0; _i < __bones; _i++)
        {
            var _o = _offset + _i * 40;
            for (var _k = 0; _k < 3; _k++) { buffer_poke(_buffer, _o + _k * 4, buffer_f32, _i == 0 ? hips[_k] : __offset[_i * 3 + _k]); buffer_poke(_buffer, _o + 28 + _k * 4, buffer_f32, 1); }
            for (var _k = 0; _k < 4; _k++) buffer_poke(_buffer, _o + 12 + _k * 4, buffer_f32, pose[_i * 4 + _k]);
        }
        return __bones * 40;
    };
    /// @desc For a shader with a skin: 12 numbers for each bone (three rows of a matrix) into an array, for shader_set_uniform_f_array.
    /// The model has to be made for the bones' rest: all rotations 0, the hips at 0, 0, 0
    static write_skin = function(_array, _offset = 0)
    {
        if (__rest == undefined)
        {
            __rest = array_create(__bones * 3, 0);
            for (var _i = 1; _i < __bones; _i++) for (var _k = 0; _k < 3; _k++) __rest[_i * 3 + _k] = __rest[__parent[_i] * 3 + _k] + __offset[_i * 3 + _k];
        }
        for (var _i = 0; _i < __bones; _i++)
        {
            var _q = _i * 4, _p = _i * 3, _o = _offset + _i * 12, _x = turns[_q], _y = turns[_q + 1], _z = turns[_q + 2], _w = turns[_q + 3], _rx = __rest[_p], _ry = __rest[_p + 1], _rz = __rest[_p + 2];
            var _a = 1 - 2 * (_y * _y + _z * _z), _b = 2 * (_x * _y - _z * _w), _c = 2 * (_x * _z + _y * _w), _d = 2 * (_x * _y + _z * _w), _e = 1 - 2 * (_x * _x + _z * _z), _f = 2 * (_y * _z - _x * _w), _g = 2 * (_x * _z - _y * _w), _h = 2 * (_y * _z + _x * _w), _m = 1 - 2 * (_x * _x + _y * _y);
            _array[@ _o] = _a; _array[@ _o + 1] = _b; _array[@ _o + 2] = _c; _array[@ _o + 3] = places[_p] - _a * _rx - _b * _ry - _c * _rz;
            _array[@ _o + 4] = _d; _array[@ _o + 5] = _e; _array[@ _o + 6] = _f; _array[@ _o + 7] = places[_p + 1] - _d * _rx - _e * _ry - _f * _rz;
            _array[@ _o + 8] = _g; _array[@ _o + 9] = _h; _array[@ _o + 10] = _m; _array[@ _o + 11] = places[_p + 2] - _g * _rx - _h * _ry - _m * _rz;
        }
        return __bones * 12;
    };
    __jump(0);
    update(0);
}

// ------------------------------------------------------------------------------------------------------------------------- other skeletons
/// @desc Our bones' names for the bones of a VRM character (the names of GMglTF_VRM), for motion_retarget_create
function motion_map_vrm()
{
    return { Hips: "hips", Chest: "spine", Chest2: "chest", Chest4: "upperChest", Neck: "neck", Head: "head", LeftCollar: "leftShoulder", LeftShoulder: "leftUpperArm", LeftElbow: "leftLowerArm", LeftWrist: "leftHand", RightCollar: "rightShoulder", RightShoulder: "rightUpperArm", RightElbow: "rightLowerArm", RightWrist: "rightHand", LeftHip: "leftUpperLeg", LeftKnee: "leftLowerLeg", LeftAnkle: "leftFoot", LeftToe: "leftToes", RightHip: "rightUpperLeg", RightKnee: "rightLowerLeg", RightAnkle: "rightFoot", RightToe: "rightToes" };
}
/// @desc The same for skeletons with Mixamo's names. before: what stands before each name
function motion_map_mixamo(_before = "mixamorig:")
{
    var _m = { Hips: "Hips", Chest: "Spine", Chest2: "Spine1", Chest4: "Spine2", Neck: "Neck", Head: "Head", LeftCollar: "LeftShoulder", LeftShoulder: "LeftArm", LeftElbow: "LeftForeArm", LeftWrist: "LeftHand", RightCollar: "RightShoulder", RightShoulder: "RightArm", RightElbow: "RightForeArm", RightWrist: "RightHand", LeftHip: "LeftUpLeg", LeftKnee: "LeftLeg", LeftAnkle: "LeftFoot", LeftToe: "LeftToeBase", RightHip: "RightUpLeg", RightKnee: "RightLeg", RightAnkle: "RightFoot", RightToe: "RightToeBase" }, _n = struct_get_names(_m);
    for (var _i = 0; _i < array_length(_n); _i++) _m[$ _n[_i]] = _before + _m[$ _n[_i]];
    return _m;
}

/// @desc Puts a controller's pose on a skeleton with other bones and sizes.
/// bones: array of { name, parent, translation: [x, y, z], rotation: [x, y, z, w] } at rest, z up, looking to +y: gltf_model_info(model).nodes is one.
/// map: { our bone: its bone, by name or by number }. undefined and motion_last_error() when it can't
function motion_retarget_create(_controller, _bones, _map)
{
    if (!is_instanceof(_controller, MotionController)) return __motion_fail("no controller");
    if (!is_array(_bones) || array_length(_bones) == 0) return __motion_fail("no bones");
    if (!is_struct(_map)) return __motion_fail("no map");
    for (var _i = 0; _i < array_length(_bones); _i++)
    {
        var _b = _bones[_i];
        if (!is_struct(_b) || !is_array(_b[$ "translation"]) || !is_array(_b[$ "rotation"]) || !is_numeric(_b[$ "parent"])) return __motion_fail($"bone {_i} needs parent, translation and rotation");
    }
    var _r = new MotionRetarget(_controller, _bones, _map);
    return _r.hips_bone < 0 ? __motion_fail("the map has no Hips that are among the bones") : _r;
}

/// @ignore Use motion_retarget_create
function MotionRetarget(_controller, _bones, _map) constructor
{
    controller = _controller;
    turns = [];           // after update(): x, y, z, w of each bone against its parent
    used = [];            // the numbers of the bones that are moved
    hips_bone = -1;
    hips = [0, 0, 0];     // after update(): the place of the hips against their parent
    size = 1;             // how tall it is against the recorded actor. Give the controller speeds in the actor's size: speed / size
    __n = array_length(_bones);
    __order = [];
    __parent = array_create(__n, -1);
    __from = array_create(__n, -1);
    __rest = [];          // local
    __world = [];         // of the rest
    __fix = [];
    __now = [];
    var _done = array_create(__n, false), _place = array_create(__n);
    for (var _i = 0; _i < __n; _i++) { __parent[_i] = _bones[_i].parent; array_push(__rest, _bones[_i].rotation); array_push(__world, undefined); array_push(__fix, undefined); array_push(__now, undefined); }
    for (var _guard = 0; _guard < __n && array_length(__order) < __n; _guard++) for (var _i = 0; _i < __n; _i++)
    {
        var _p = __parent[_i];
        if (_done[_i] || (_p >= 0 && _p < __n && !_done[_p])) continue;
        _done[_i] = true;
        array_push(__order, _i);
        var _t = _bones[_i].translation;
        if (_p < 0 || _p >= __n) { __parent[_i] = -1; __world[_i] = __rest[_i]; _place[_i] = _t; }
        else { var _v = __motion_turn(__world[_p], _t[0], _t[1], _t[2]), _o = _place[_p]; __world[_i] = __motion_mul(__world[_p], __rest[_i]); _place[_i] = [_o[0] + _v[0], _o[1] + _v[1], _o[2] + _v[2]]; }
    }
    var _names = struct_get_names(_map), _d = _controller.database, _to = array_create(array_length(_d.bones), -1);
    for (var _i = 0; _i < array_length(_names); _i++)
    {
        var _our = _d.bone(_names[_i]), _its = _map[$ _names[_i]], _k = -1;
        if (_our < 0) continue;
        if (is_numeric(_its)) _k = _its >= 0 && _its < __n ? floor(_its) : -1;
        else for (var _j = 0; _j < __n && _k < 0; _j++) { var _b = _bones[_j]; if (_b[$ "name"] == _its) _k = _j; }
        if (_k < 0 || __world[_k] == undefined) continue;
        __from[_k] = _our;
        _to[_our] = _k;
        array_push(used, _k);
        if (_our == 0) hips_bone = _k;
    }
    // arms and legs that don't rest as ours do (arms out, legs straight down) are turned to it first
    for (var _i = 1; _i < array_length(_d.bones); _i++)
    {
        var _up = _d.bones[_i].parent, _a = _to[_up], _b = _to[_i], _o = _d.bones[_i].offset, _l = point_distance_3d(0, 0, 0, _o[0], _o[1], _o[2]);
        if (_a < 0 || _b < 0 || _l < 0.15 || _up == 0) continue;
        var _x = _place[_b][0] - _place[_a][0], _y = _place[_b][1] - _place[_a][1], _z = _place[_b][2] - _place[_a][2];
        if (point_distance_3d(0, 0, 0, _x, _y, _z) > 0.0001) __fix[_a] = __motion_between(_x, _y, _z, _o[0], _o[1], _o[2]);
    }
    if (hips_bone >= 0)
    {
        // the size: from the hips down to the feet
        var _low = 0, _own = 0;
        for (var _s = 0; _s < 2; _s++)
        {
            var _b = _d.feet[_s];
            if (_to[_b] < 0) _b = _d.bones[_b].parent;
            if (_to[_b] < 0) continue;
            _low = max(_low, _place[hips_bone][2] - _place[_to[_b]][2]);
            var _z = 0;
            for (var _guard = 0; _guard < 200 && _b > 0; _guard++) { _z -= _d.bones[_b].offset[2]; _b = _d.bones[_b].parent; }
            _own = max(_own, _z);
        }
        if (_low > 0.0001 && _own > 0.0001) size = _low / _own;
        // where the hips' parent is
        var _p = __parent[hips_bone];
        __above = _p < 0 ? { q: [0, 0, 0, 1], p: [0, 0, 0] } : { q: __world[_p], p: _place[_p] };
        hips = _bones[hips_bone].translation;
    }
    turns = array_create(__n * 4, 0);
    for (var _i = 0; _i < __n; _i++) array_copy(turns, _i * 4, __rest[_i], 0, 4);

    /// @desc After the controller's update(): turns and hips are the pose. Put the model at the controller's x, y, z and yaw
    static update = function()
    {
        var _c = controller, _t = _c.turns, _back = [0, 0, dsin(-_c.yaw / 2), dcos(_c.yaw / 2)];
        for (var _k = 0; _k < array_length(__order); _k++)
        {
            var _i = __order[_k], _p = __parent[_i], _f = __from[_i];
            if (_f < 0) { __now[_i] = _p < 0 ? __rest[_i] : __motion_mul(__now[_p], __rest[_i]); continue; }
            var _g = __motion_mul(_back, [_t[_f * 4], _t[_f * 4 + 1], _t[_f * 4 + 2], _t[_f * 4 + 3]]), _w = __fix[_i] == undefined ? __world[_i] : __motion_mul(__fix[_i], __world[_i]);
            _w = __motion_mul(_g, _w);
            __now[_i] = _w;
            if (_p >= 0) { var _u = __now[_p]; _w = __motion_mul([-_u[0], -_u[1], -_u[2], _u[3]], _w); }
            array_copy(turns, _i * 4, _w, 0, 4);
        }
        var _h = _c.hips, _a = __above, _q = _a.q;
        hips = __motion_turn([-_q[0], -_q[1], -_q[2], _q[3]], _h[0] * size - _a.p[0], _h[1] * size - _a.p[1], _h[2] * size - _a.p[2]);
    };
}
