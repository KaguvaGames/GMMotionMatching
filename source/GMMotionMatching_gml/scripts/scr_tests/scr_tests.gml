// The checks. scr_test_kit runs them, one group a step.

function test_list()
{
    return [
        ["wrong input", test_wrong],
        ["reading .bvh", test_bvh],
        ["clips", test_clips],
        ["building a database", test_build],
        ["the file", test_file],
        ["compared with other mathematics", test_reference],
        ["search", test_search],
        ["running", test_running],
        ["feet", test_feet],
        ["jumps in the recordings", test_jumps],
        ["time steps", test_steps],
        ["ground", test_ground],
        ["outputs", test_outputs],
        ["other skeletons", test_retarget],
        ["checksums", test_sums],
        ["speed", test_speed]
    ];
}

function test_wrong()
{
    var _bad = [undefined, "text", NaN, infinity, -5, {}, [], noone], _d = mm_assets().database, _m = motion_controller_create(_d);
    for (var _i = 0; _i < array_length(_bad); _i++)
    {
        var _v = _bad[_i];
        test_ok(motion_database_build(_v) == undefined, "build " + string(_i));
        test_ok(motion_database_load(_v) == undefined, "load " + string(_i));
        test_ok(motion_database_load_buffer(_v) == undefined, "load_buffer " + string(_i));
        test_ok(motion_bvh_load(_v) == undefined, "bvh_load " + string(_i));
        test_ok(motion_bvh_parse(_v) == undefined, "bvh_parse " + string(_i));
        test_ok(motion_controller_create(_v) == undefined, "controller " + string(_i));
        test_ok(motion_database_save(_v, "x.motion") == false, "save " + string(_i));
        test_ok(string_length(motion_last_error()) > 0, "says why " + string(_i));
        test_ok(array_length(_m.bone_matrix(_v)) == 16, "bone_matrix " + string(_i));
        _m.update(_v, 1, 1);
        if (!is_array(_v) && !is_struct(_v)) _m.update(1 / 60, _v, _v, _v);
        else _m.update(1 / 60, _v, _v, _v);
        test_ok(!is_nan(_m.x) && !is_infinity(_m.x) && !is_nan(_m.places[20]), "update " + string(_i));
    }
    test_ok(motion_database_load("nothing.motion") == undefined && string_pos("nothing.motion", motion_last_error()) > 0, "no such file");
    test_ok(motion_database_load("runner.body") == undefined, "another kind of file");
}

function test_text()
{
    // a pelvis, two legs of three bones. Centimetres
    var _leg = function(_n, _x) { return "JOINT " + _n + "Hip\n{\nOFFSET " + string(_x) + " 0 0\nCHANNELS 3 Zrotation Xrotation Yrotation\nJOINT " + _n + "Knee\n{\nOFFSET 0 -40 0\nCHANNELS 3 Zrotation Xrotation Yrotation\nJOINT " + _n + "Ankle\n{\nOFFSET 0 -40 0\nCHANNELS 3 Zrotation Xrotation Yrotation\nJOINT " + _n + "Toe\n{\nOFFSET 0 -8 14\nCHANNELS 3 Zrotation Xrotation Yrotation\nEnd Site\n{\nOFFSET 0 0 6\n}\n}\n}\n}\n}\n"; };
    return "HIERARCHY\nROOT Hips\n{\nOFFSET 0 0 0\nCHANNELS 6 Xposition Yposition Zposition Zrotation Xrotation Yrotation\n" + _leg("Left", 10) + _leg("Right", -10) + "}\nMOTION\n";
}
/// A made-up walk: straight ahead at 1 m/s
function test_walk(_frames, _turn = 0)
{
    var _s = test_text() + "Frames: " + string(_frames) + "\nFrame Time: 0.0333333\n", _x = 0, _z = 0;
    for (var _i = 0; _i < _frames; _i++)
    {
        var _a = _i / 30 * 360, _way = _i / 30 * _turn, _row = string_format(_x, 1, 4) + " " + string_format(86 + dsin(_a * 2), 1, 4) + " " + string_format(_z, 1, 4) + " 0 0 " + string_format(_way, 1, 4);
        for (var _k = 0; _k < 2; _k++) { var _q = _a + _k * 180, _h = dsin(_q) * 12, _n = max(0, dcos(_q)) * 40; _row += " 0 " + string_format(-_h, 1, 4) + " 0 0 " + string_format(_n, 1, 4) + " 0 0 " + string_format(_h - _n, 1, 4) + " 0 0 0 0"; }
        _s += _row + "\n";
        _x += dsin(_way) * 100 / 30;
        _z += dcos(_way) * 100 / 30;
    }
    return _s;
}

function test_bvh()
{
    var _t = test_text() + "Frames: 2\nFrame Time: 0.0333333\n10 90 30 0 0 90" + string_repeat(" 0 0 0", 8) + "\n10 90 30 0 30 0 0 90 0" + string_repeat(" 0 0 0", 7) + "\n", _c = motion_bvh_parse(_t, "small");
    if (!test_ok(_c != undefined, "reads: " + motion_last_error())) return;
    test_ok(array_length(_c.bones) == 9 && array_length(_c.frames) == 2 && _c.name == "small", "bones and frames");
    test_near(_c.rate, 30, 0.001, "frames a second");
    test_ok(_c.bones[3].name == "LeftAnkle" && _c.bones[3].parent == 2, "names and parents");
    test_near(_c.bones[4].offset[1], 0.14, 0.00001, "the toes are in front");
    test_near(_c.bones[4].offset[2], -0.08, 0.00001, "and below");
    test_near(_c.frames[0][0], 0.1, 0.00001, "x");
    test_near(_c.frames[0][1], 0.3, 0.00001, "y");
    test_near(_c.frames[0][2], 0.9, 0.00001, "z is up");
    // a quarter turn about the upright axis: from the front (+y) to the file's +x
    var _q = _c.frames[0], _v = __motion_turn([_q[3], _q[4], _q[5], _q[6]], 0, 1, 0);
    test_near(_v[0], 1, 0.0001, "turned to +x");
    // 30 degrees about the file's x: the front goes down
    _q = _c.frames[1];
    _v = __motion_turn([_q[3], _q[4], _q[5], _q[6]], 0, 1, 0);
    test_near(_v[2], -0.5, 0.0001, "bends down");
    test_ok(motion_bvh_parse("HIERARCHY\nROOT a\n{\nOFFSET 0 0 0\nCHANNELS 3 Xrotation Yrotation Up\n}\nMOTION\n") == undefined, "unknown channel");
    test_ok(motion_bvh_parse("HIERARCHY\n}\nMOTION\n") == undefined, "brackets");
    test_ok(motion_bvh_parse(test_text() + "Frames: 1\nFrame Time: 0.03\n1 2 3\n") == undefined && string_pos("numbers", motion_last_error()) > 0, "too few numbers");
    test_ok(motion_bvh_parse(test_text()) == undefined, "no frames");
    test_ok(motion_bvh_parse("") == undefined, "empty");
    var _long = test_walk(5), _n = string_length(_long);
    for (var _i = 1; _i < 40; _i++) motion_bvh_parse(string_copy(_long, 1, _i * _n div 40)); // cut anywhere: no crash
    test_ok(true, "cut files");
}

function test_clips()
{
    var _c = motion_bvh_parse(test_walk(61), "walk"), _d = _c.cut(10, 41), _r = _c.resample(60), _m = _c.mirror(), _b = _m.mirror();
    test_ok(array_length(_d.frames) == 31 && _d.frames[0][1] == _c.frames[10][1], "cut");
    test_ok(array_length(_c.cut(-5, 999).frames) == 61 && array_length(_c.cut(50, 20).frames) == 0, "cut outside");
    test_ok(array_length(_r.frames) == 121 && _r.rate == 60, "resample: " + string(array_length(_r.frames)));
    test_near(_r.frames[21][1], (_c.frames[10][1] + _c.frames[11][1]) / 2, 0.0001, "between two frames");
    test_ok(_c.resample(30) == _c && _c.resample("a") == _c, "nothing to do");
    test_near(_m.frames[7][1 * 4 + 3], _c.frames[7][5 * 4 + 3], 0.00001, "mirror: the left leg does what the right one did");
    var _far = 0;
    for (var _i = 0; _i < array_length(_c.frames[9]); _i++) _far = max(_far, abs(_b.frames[9][_i] - _c.frames[9][_i]));
    test_near(_far, 0, 0.000001, "mirrored twice");
    test_ok(__motion_other_side("l_foot") == "r_foot" && __motion_other_side("hand.r") == "hand.l" && __motion_other_side("spine") == "spine", "names of the other side");
    // to matrices in the world and back, with a node above the hips and the bones in another order
    var _n = array_length(_c.bones), _bones = array_create(_n + 1), _frames = [];
    for (var _i = 0; _i < _n; _i++) _bones[_n - _i] = { name: _c.bones[_i].name, parent: _i == 0 ? 0 : _n - _c.bones[_i].parent };
    _bones[0] = { name: "above", parent: -1 };
    for (var _f = 0; _f < 61; _f += 6)
    {
        var _row = array_create((_n + 1) * 16, 0), _q = array_create(_n), _p = array_create(_n), _from = _c.frames[_f];
        _row[0] = 1; _row[5] = 1; _row[10] = 1; _row[15] = 1;
        for (var _i = 0; _i < _n; _i++)
        {
            var _t = [_from[3 + _i * 4], _from[4 + _i * 4], _from[5 + _i * 4], _from[6 + _i * 4]], _o = _c.bones[_i].offset, _u = _c.bones[_i].parent, _at = (_n - _i) * 16;
            if (_i == 0) { _q[0] = _t; _p[0] = [_from[0], _from[1], _from[2]]; }
            else { var _v = __motion_turn(_q[_u], _o[0], _o[1], _o[2]); _q[_i] = __motion_mul(_q[_u], _t); _p[_i] = [_p[_u][0] + _v[0], _p[_u][1] + _v[1], _p[_u][2] + _v[2]]; }
            for (var _k = 0; _k < 3; _k++) { var _v = __motion_turn(_q[_i], _k == 0, _k == 1, _k == 2); for (var _j = 0; _j < 3; _j++) _row[_at + _k * 4 + _j] = _v[_j] * 1.5; _row[_at + 12 + _k] = _p[_i][_k]; }
        }
        array_push(_frames, _row);
    }
    var _w = motion_clip_from_matrices("again", _bones, 5, _frames, "Hips"), _off = 0, _lost = 0;
    if (test_ok(_w != undefined && array_length(_w.bones) == _n, "from matrices: " + motion_last_error())) for (var _i = 0; _i < _n; _i++)
    {
        var _j = 0;
        while (_j < _n - 1 && _w.bones[_j].name != _c.bones[_i].name) _j++;
        for (var _k = 0; _k < 3; _k++) if (_i > 0) _off = max(_off, abs(_w.bones[_j].offset[_k] - _c.bones[_i].offset[_k]));
        for (var _f = 0; _f < 11; _f++) { var _dot = 0; for (var _k = 0; _k < 4; _k++) _dot += _w.frames[_f][3 + _j * 4 + _k] * _c.frames[_f * 6][3 + _i * 4 + _k]; _lost = max(_lost, 1 - abs(_dot)); }
    }
    test_near(_off, 0, 0.00001, "the same bones");
    test_near(_lost, 0, 0.000001, "the same turns");
    test_ok(motion_clip_from_matrices("a", _bones, 5, _frames, "Tail") == undefined && motion_clip_from_matrices("a", _bones, 5, [[1]]) == undefined && motion_clip_from_matrices("a", undefined, 5, _frames) == undefined, "wrong matrices");
}

function test_build()
{
    var _a = motion_bvh_parse(test_walk(121), "ahead"), _b = motion_bvh_parse(test_walk(121, 45), "left"), _d = motion_database_build([_a, _b], { info: "made up" });
    if (!test_ok(_d != undefined, "builds: " + motion_last_error())) return;
    test_ok(_d.count == 242 && array_length(_d.clips) == 2 && _d.clips[1].start == 121, "frames");
    test_ok(_d.feet[0] == 4 && _d.feet[1] == 8, "finds the toes");
    test_ok(_d.bone("RIGHTKNEE") == 6 && _d.bone("tail") == -1, "bone");
    // straight ahead: 1/3, 2/3 and 1 m
    for (var _k = 0; _k < 3; _k++)
    {
        test_near(_d.features[60 * 27 + _k * 2 + 1] / _d.scale[_k * 2 + 1] + _d.average[_k * 2 + 1], (_k + 1) / 3, 0.003, "path ahead");
        test_near(_d.features[60 * 27 + _k * 2] / _d.scale[_k * 2] + _d.average[_k * 2], 0, 0.003, "and not to the side");
    }
    test_near(_d.features[60 * 27 + 25] / _d.scale[25] + _d.average[25], 1, 0.01, "speed");
    // the file turns to +x: that is to the right, so the yaw goes down
    test_near(_d.roots[(121 + 60) * 3 + 2], -90, 1, "yaw");
    var _down = 0;
    for (var _i = 0; _i < 121; _i++) if (_d.contacts[_i] & 1) _down++;
    test_ok(_down > 20 && _down < 100, "the left foot stands now and then: " + string(_down));
    var _m = motion_database_build([_a, _b], { mirror: true });
    test_ok(_m.count == 484, "mirror doubles it");
    test_near(_m.roots[(363 + 60) * 3 + 2], 90, 1, "and turns the other way");
    test_ok(motion_database_build([_a], { left_foot: "nothing" }) == undefined, "no such foot");
    test_ok(motion_database_build([_a], { rate: 1 }) == undefined, "fps");
    test_ok(motion_database_build([_a, motion_bvh_parse("HIERARCHY\nROOT a\n{\nOFFSET 0 0 0\nCHANNELS 3 Xrotation Yrotation Zrotation\n}\nMOTION\nFrames: 2\nFrame Time: 0.03\n1 2 3\n1 2 3\n")]) == undefined, "other bones");
    // a character on a database of one straight walk still walks
    var _c = motion_controller_create(_d);
    repeat (120) _c.update(1 / 60, 0, 1);
    test_near(_c.y, 1.8, 0.35, "walks");
    _c = undefined;
    _d.destroy();
    _d.destroy();
    test_ok(motion_controller_create(_d) == undefined, "a destroyed database");
    _m.destroy();
}

function test_file()
{
    var _d = mm_assets().database, _b = motion_database_save_buffer(_d), _e = motion_database_load_buffer(_b);
    test_ok(_e != undefined && _e.count == _d.count && _e.info == _d.info, "round trip");
    test_ok(string_pos("CC BY 4.0", _d.info) > 0, "says where the motion comes from");
    var _same = true;
    for (var _i = 0; _i < _d.count * 27; _i += 101) if (abs(_d.features[_i] - _e.features[_i]) > 0.0003) _same = false;
    for (var _i = 0; _i < _d.count; _i += 7) if (_d.roots[_i * 3] != _e.roots[_i * 3] || _d.contacts[_i] != _e.contacts[_i] || buffer_peek(_d.turns, _i * 184 + 50, buffer_s16) != buffer_peek(_e.turns, _i * 184 + 50, buffer_s16)) _same = false;
    test_ok(_same, "the same numbers");
    _e.destroy();
    // damaged files: refused or loaded, never a crash
    var _seed = 5, _no = 0, _size = buffer_tell(_b), _head = min(_size, 1500);
    for (var _i = 0; _i < 60; _i++)
    {
        var _c = buffer_create(_head, buffer_fixed, 1);
        buffer_copy(_b, 0, _head, _c, 0);
        repeat (3) { _seed = (_seed * 16807) mod 2147483647; buffer_poke(_c, _seed mod _head, buffer_u8, (_seed div 9) mod 256); }
        if (motion_database_load_buffer(_c) == undefined) _no++;
        buffer_delete(_c);
    }
    test_ok(_no == 60, "damaged files refused: " + string(_no));
    buffer_delete(_b);
}

function test_reference()
{
    var _b = buffer_load("reference.json"), _r = json_parse(buffer_read(_b, buffer_text)), _d = mm_assets().database, _far = 0, _fast = 0;
    buffer_delete(_b);
    test_ok(_r.frames == _d.count, "frames");
    for (var _i = 0; _i < array_length(_r.rows); _i++)
    {
        var _bad = 0;
        for (var _j = 0; _j < 27; _j++)
        {
            var _e = abs(_d.features[_r.rows[_i].frame * 27 + _j] / _d.scale[_j] + _d.average[_j] - _r.rows[_i].features[_j]);
            if (_j < 18) _far = max(_far, _e); else _fast = max(_fast, _e);
            if (_e > (_j < 18 ? 0.0006 : 0.006)) _bad++;
        }
        test_ok(_bad == 0, "frame " + string(_r.rows[_i].frame));
    }
    test_log("reference: at most " + string_format(_far * 1000, 1, 3) + " mm and " + string_format(_fast * 1000, 1, 3) + " mm a second away");
}

function test_search()
{
    var _d = mm_assets().database, _seed = 3, _wrong = 0, _more = 0;
    for (var _i = 0; _i < 6; _i++)
    {
        // between two real moments
        var _q = array_create(27);
        _seed = (_seed * 16807) mod 2147483647;
        var _a = _seed mod _d.count;
        _seed = (_seed * 16807) mod 2147483647;
        var _b = _seed mod _d.count;
        for (var _j = 0; _j < 27; _j++) _q[_j] = _d.features[_a * 27 + _j] * 0.7 + _d.features[_b * 27 + _j] * 0.3;
        var _r = _d.search(_q), _best = -1, _cost = infinity, _f = _d.features;
        for (var _n = 0; _n < _d.count; _n++)
        {
            if (_n + 10 > _d.last[_n]) continue;
            var _c = 0, _o = _n * 27;
            for (var _j = 0; _j < 27 && _c < _cost; _j++) _c += (_q[_j] - _f[_o + _j]) * (_q[_j] - _f[_o + _j]);
            if (_c < _cost) { _cost = _c; _best = _n; }
        }
        var _c = 0;
        for (var _j = 0; _j < 27; _j++) _c += (_q[_j] - _f[_r[0] * 27 + _j]) * (_q[_j] - _f[_r[0] * 27 + _j]);
        if (abs(_c - _r[1]) > 0.00005 || _r[0] + 10 > _d.last[_r[0]] || _r[1] < _cost - 0.00005) _wrong++;
        _more += _r[1] / _cost / 6;
    }
    test_ok(_wrong == 0, "gives the cost of the frame it chose");
    test_ok(_more < 1.05, "as good as looking at every frame: " + string_format(_more, 1, 4) + " times its cost");
    // a small database is searched frame by frame: nothing is nearer
    var _small = motion_database_build([motion_bvh_parse(test_walk(121), "ahead"), motion_bvh_parse(test_walk(121, 45), "left")]), _sf = _small.features, _worse = 0;
    for (var _i = 0; _i < 20; _i++)
    {
        var _q = array_create(27, 0), _cost = infinity;
        for (var _j = 0; _j < 27; _j++) _q[_j] = ((_i * 7 + _j * 5) mod 11 - 5) / 3 * (_i mod 5 == 0 ? 0 : 1);
        for (var _n = 0; _n < _small.count; _n++)
        {
            if (_n + 4 > _small.last[_n]) continue;
            var _c = 0;
            for (var _j = 0; _j < 27; _j++) _c += (_q[_j] - _sf[_n * 27 + _j]) * (_q[_j] - _sf[_n * 27 + _j]);
            _cost = min(_cost, _c);
        }
        if (abs(_small.search(_q, 4)[1] - _cost) > 0.00005) _worse++;
    }
    test_ok(_worse == 0, "in a small database the very nearest");
    _small.destroy();
    var _q = array_create(27);
    array_copy(_q, 0, _d.features, 5000 * 27, 27);
    test_ok(_d.search(_q)[0] == 5000, "finds itself");
    test_ok(_d.search(_q, 10, 77, 0)[0] == 77, "nothing better");
}

/// Runs a list of [until, vx, vy] and gives what came of it
function test_run(_m, _fps, _list, _each = undefined)
{
    var _t = 0, _i = 0;
    while (_i < array_length(_list))
    {
        _m.update(1 / _fps, _list[_i][1], _list[_i][2]);
        _t += 1 / _fps;
        if (_each != undefined) _each(_m, _t);
        if (_t >= _list[_i][0] - 0.0001) _i++;
    }
    return _m;
}

function test_running()
{
    var _m = motion_controller_create(mm_assets().database, 3, 4, 0);
    test_ok(abs(_m.x - 3) < 0.05 && abs(_m.y - 4) < 0.05, "starts where it is told");
    test_run(_m, 60, [[2, 0, 0]]);
    test_ok(point_distance(_m.x, _m.y, 3, 4) < 0.1, "stands still");
    test_ok(string_pos("ID", _m.clip_name()) > 0, "with a recording of standing: " + _m.clip_name());
    test_near(_m.places[6 * 3 + 2], 1.62, 0.1, "head up");
    test_run(_m, 60, [[3, 0, 2.6]]);
    test_near(_m.y, 4 + 2.6 * 3 - 2.6 * 0.33, 0.45, "runs ahead");
    test_ok(string_pos("FR", _m.clip_name()) > 0 || string_pos("Rushed", _m.clip_name()) > 0, "with a recording of running: " + _m.clip_name());
    test_near(_m.yaw, 0, 12, "looks ahead");
    test_run(_m, 60, [[2, 2.6, 0]]);
    test_near(__motion_wrap(_m.yaw + 90), 0, 14, "looks to +x after a sharp turn");
    var _x = _m.x;
    test_run(_m, 60, [[1, 2.6, 0]]);
    test_near(_m.x - _x, 2.6, 0.35, "keeps the speed");
    test_run(_m, 60, [[2, 0, 0]]);
    _x = _m.x;
    test_run(_m, 60, [[1, 0, 0]]);
    test_near(_m.x - _x, 0, 0.05, "stops");
    test_run(_m, 60, [[2, 0, 1.1]]);
    test_ok(string_pos("Neutral", _m.clip_name()) > 0, "walks with a recording of walking: " + _m.clip_name());
    test_near(point_distance(_m.goal.x, _m.goal.y, _m.x, _m.y), 0, 0.301, "stays near its goal point");
    _m.teleport(50, 60, 90);
    _m.update(1 / 60);
    test_ok(point_distance(_m.x, _m.y, 50, 60) < 0.05 && abs(__motion_wrap(_m.yaw - 90)) < 3, "teleport");
    // to the side, with its face ahead
    _m.teleport(0, 0, 0);
    repeat (150) _m.update(1 / 60, 1, 0, 0);
    test_ok(_m.x > 1.6 && abs(__motion_wrap(_m.yaw)) < 25, "walks sideways: x " + string(_m.x) + ", yaw " + string(_m.yaw));
}

function test_feet()
{
    var _slides = [];
    for (var _k = 0; _k < 2; _k++)
    {
        var _m = motion_controller_create(mm_assets().database), _s = { before: undefined, way: 0, time: 0, locked: 0, worst: 0, was: [false, false], long: 0 };
        _m.foot_lock = _k == 0;
        test_run(_m, 60, [[0.5, 0, 0], [2.5, 0, 2.6], [4, 2.6, 0], [5.5, -2.6, 0], [6.5, 0, 0], [8.5, -0.9, 0.9], [10, 1.8, 1.8], [11, 0, 0]], method(_s, function(_m, _t)
        {
            var _p = [];
            for (var _i = 0; _i < 2; _i++)
            {
                var _b = _m.database.feet[_i], _o = _b * 3, _on = _m.__lock[_i].on;
                array_push(_p, _m.places[_o], _m.places[_o + 1]);
                if (before != undefined && _m.feet_down[_i])
                {
                    var _d = point_distance(_p[_i * 2], _p[_i * 2 + 1], before[_i * 2], before[_i * 2 + 1]);
                    way += _d;
                    time += 1 / 60;
                    if (_on && was[_i]) worst = max(worst, _d);
                }
                was[_i] = _on;
                // a leg is as long as it was made
                var _a = _m.database.bones[_b].parent, _kn = _m.database.bones[_a].parent, _off = _m.database.bones[_a].offset;
                long = max(long, abs(point_distance_3d(_m.places[_a * 3], _m.places[_a * 3 + 1], _m.places[_a * 3 + 2], _m.places[_kn * 3], _m.places[_kn * 3 + 1], _m.places[_kn * 3 + 2]) - point_distance_3d(0, 0, 0, _off[0], _off[1], _off[2])));
            }
            before = _p;
        }));
        array_push(_slides, _s.way / max(0.01, _s.time));
        test_near(_s.long, 0, 0.00002, "legs keep their length");
        if (_k == 0) test_ok(_s.worst < 0.02, "a locked foot stays: " + string(_s.worst));
    }
    test_ok(_slides[0] < _slides[1] * 0.5, "the lock takes away more than half");
    test_log("feet: standing feet slide " + string_format(_slides[0] * 100, 1, 1) + " cm a second with the lock, " + string_format(_slides[1] * 100, 1, 1) + " without");
}

function test_jumps()
{
    var _far = [];
    for (var _k = 0; _k < 2; _k++)
    {
        var _m = motion_controller_create(mm_assets().database), _s = { before: undefined, most: 0, jumps: 0, at: 0 };
        _m.foot_lock = false;
        if (_k == 1) _m.blend = 0.0005;
        // the hands, seen from the hips: how far they go in one frame when it jumps
        test_run(_m, 60, [[0.5, 0, 0], [2.5, 0, 2.6], [4, 2.6, 0], [5.5, -2.6, 0], [6.5, 0, 0]], method(_s, function(_m, _t)
        {
            var _p = [_m.places[30] - _m.places[0], _m.places[31] - _m.places[1], _m.places[32] - _m.places[2]];
            if (before != undefined && _m.jumps != jumps) { most = max(most, point_distance_3d(_p[0], _p[1], _p[2], before[0], before[1], before[2])); at++; }
            jumps = _m.jumps;
            before = _p;
        }));
        array_push(_far, _s.most);
        test_ok(_s.at > 5, "it jumps: " + string(_s.at));
    }
    test_ok(_far[0] < 0.12, "a hand moves at most " + string(_far[0]) + " m in a frame with a jump");
    test_ok(_far[1] > _far[0] * 1.5, "and without fading " + string(_far[1]));
}

function test_steps()
{
    // 30, 60 and 120 frames a second: the same way
    var _list = [[0.5, 0, 0], [2.5, 0, 2.6], [4.5, 2.6, 0], [6.5, 1.2, 1.2], [8, 0, 0]], _ends = [];
    for (var _i = 0; _i < 3; _i++) { var _m = test_run(motion_controller_create(mm_assets().database), [30, 60, 120][_i], _list); array_push(_ends, [_m.goal.x, _m.goal.y, _m.x, _m.y]); }
    for (var _i = 0; _i < 3; _i += 2)
    {
        test_near(point_distance(_ends[_i][0], _ends[_i][1], _ends[1][0], _ends[1][1]), 0, 0.12, "goal point");
        test_near(point_distance(_ends[_i][2], _ends[_i][3], _ends[1][2], _ends[1][3]), 0, 0.35, "character");
    }
    var _m = motion_controller_create(mm_assets().database), _x = _m.x;
    _m.update(0, 2, 0);
    test_near(_m.x, _x, 0.0001, "no time, no way");
    _m.update(50, 2, 0);
    test_ok(abs(_m.x - _x) < 0.5, "a very long frame counts as 0.1 s");
}

function test_ground()
{
    var _m = motion_controller_create(mm_assets().database), _s = { low: 1, high: -1 };
    _m.ground = function(_x, _y) { return _y * 0.2; };
    test_run(_m, 60, [[0.5, 0, 0], [4, 0, 1.2]], method(_s, function(_m, _t)
    {
        for (var _i = 0; _i < 2; _i++) if (_m.feet_down[_i] && _m.__lock[_i].on) { var _b = _m.database.feet[_i] * 3, _d = _m.places[_b + 2] - _m.places[_b + 1] * 0.2; low = min(low, _d); high = max(high, _d); }
    }));
    test_near(_m.z, _m.y * 0.2, 0.05, "goes up the slope");
    test_ok(_s.low > -0.04 && _s.high < 0.12, "standing feet are on the slope: " + string(_s.low) + " to " + string(_s.high));
}

function test_outputs()
{
    var _m = test_run(motion_controller_create(mm_assets().database, 2, 1, 30), 60, [[1.3, 1.5, 1]]), _n = array_length(_m.database.bones), _far = 0, _turn = 0;
    // from the pose to the places, with GameMaker's matrices
    var _all = [], _rest = array_create(_n * 3, 0);
    for (var _i = 0; _i < _n; _i++)
    {
        var _o = _i * 4, _x = _m.pose[_o], _y = _m.pose[_o + 1], _z = _m.pose[_o + 2], _w = _m.pose[_o + 3], _off = _i == 0 ? _m.hips : _m.database.bones[_i].offset, _up = _m.database.bones[_i].parent;
        var _l = [1 - 2 * (_y * _y + _z * _z), 2 * (_x * _y + _z * _w), 2 * (_x * _z - _y * _w), 0, 2 * (_x * _y - _z * _w), 1 - 2 * (_x * _x + _z * _z), 2 * (_y * _z + _x * _w), 0, 2 * (_x * _z + _y * _w), 2 * (_y * _z - _x * _w), 1 - 2 * (_x * _x + _y * _y), 0, _off[0], _off[1], _off[2], 1];
        var _c = dcos(_m.yaw), _s = dsin(_m.yaw), _g = matrix_multiply(_l, _up < 0 ? [_c, _s, 0, 0, -_s, _c, 0, 0, 0, 0, 1, 0, _m.x, _m.y, _m.z, 1] : _all[_up]), _b = _m.bone_matrix(_i);
        array_push(_all, _g);
        for (var _k = 0; _k < 16; _k++) if (_k >= 12) _far = max(_far, abs(_g[_k] - _b[_k])); else _turn = max(_turn, abs(_g[_k] - _b[_k]));
        for (var _k = 0; _k < 3; _k++) if (_i > 0) _rest[_i * 3 + _k] = _rest[_up * 3 + _k] + _off[_k];
    }
    test_near(_far, 0, 0.0002, "places");
    test_near(_turn, 0, 0.0005, "turns");
    test_ok(array_equals(_m.bone_matrix("LeftWrist"), _m.bone_matrix(14)), "a bone by its name");
    var _a = array_create(_n * 12 + 2, -7), _count = _m.write_skin(_a, 1), _worst = 0;
    test_ok(_count == _n * 12 && _a[0] == -7 && _a[_n * 12 + 1] == -7, "write_skin writes its part");
    for (var _i = 0; _i < _n; _i++) for (var _k = 0; _k < 3; _k++) _worst = max(_worst, abs(_a[1 + _i * 12 + _k * 4] * _rest[_i * 3] + _a[2 + _i * 12 + _k * 4] * _rest[_i * 3 + 1] + _a[3 + _i * 12 + _k * 4] * _rest[_i * 3 + 2] + _a[4 + _i * 12 + _k * 4] - _m.places[_i * 3 + _k]));
    test_near(_worst, 0, 0.0001, "write_skin brings the bones to their places");
    var _b = buffer_create(_n * 40 + 8, buffer_fixed, 1);
    test_ok(_m.write_pose(_b, 8) == _n * 40, "write_pose");
    test_near(buffer_peek(_b, 8 + 40 * 3 + 12, buffer_f32), _m.pose[12], 0.000001, "a turn in the buffer");
    test_near(buffer_peek(_b, 8 + 40 * 9 + 0, buffer_f32), _m.database.bones[9].offset[0], 0.000001, "a place in the buffer");
    buffer_delete(_b);
    var _w = _m.wanted_at(1), _t = _m.path_wanted[3];
    test_near(point_distance(_w[0], _w[1], _t[0], _t[1]), 0, 0.0001, "wanted_at");
    _w = _m.matched_at(1);
    _t = _m.path_matched[3];
    test_near(point_distance(_w[0], _w[1], _t[0], _t[1]), 0, 0.0001, "matched_at");
}

function test_sums()
{
    // the same on every platform: which moments were chosen
    var _m = motion_controller_create(mm_assets().database), _s = { text: "", jumps: 0 };
    test_run(_m, 60, [[0.5, 0, 0], [2.5, 0, 2.6], [4, 2.6, 0], [5.5, -2.6, 0], [6.5, 0, 0], [8.5, -0.9, 0.9], [10, 1.8, 1.8], [11, 0, 0]], method(_s, function(_m, _t) { if (_m.jumps != jumps) text += string(floor(_m.frame)) + " "; jumps = _m.jumps; }));
    test_sum("moments", _s.text);
    test_sum("end", string_format(_m.x, 1, 3) + " " + string_format(_m.y, 1, 3) + " " + string_format(_m.yaw, 1, 1));
    test_ok(string_length(_s.text) > 30, "it chose");
}

function test_speed()
{
    var _d = mm_assets().database, _m = motion_controller_create(_d), _t = get_timer();
    repeat (300) _m.update(1 / 60, 0, 2.6);
    test_log("SPEED a character, straight on: " + string_format((get_timer() - _t) / 300000, 1, 3) + " ms a frame");
    _t = get_timer();
    for (var _i = 0; _i < 300; _i++) _m.update(1 / 60, dsin(_i div 40 * 130) * 2.6, dcos(_i div 40 * 130) * 2.6);
    test_log("SPEED a character, a sharp turn every 0.7 s: " + string_format((get_timer() - _t) / 300000, 1, 3) + " ms a frame");
    var _q = array_create(27), _far = 0;
    _t = get_timer();
    for (var _i = 0; _i < 20; _i++) { array_copy(_q, 0, _d.features, (_i * 511 + 100) * 27, 27); for (var _j = 0; _j < 27; _j++) _q[_j] *= 0.9; _d.search(_q); }
    test_log("SPEED a search in " + string(_d.count) + " frames: " + string_format((get_timer() - _t) / 20000, 1, 3) + " ms");
    var _f = _d.features;
    _t = get_timer();
    for (var _n = 0; _n < _d.count; _n++) { var _c = 0; for (var _j = 0; _j < 27; _j++) _c += (_q[_j] - _f[_n * 27 + _j]) * (_q[_j] - _f[_n * 27 + _j]); }
    test_log("SPEED the same by looking at every frame: " + string_format((get_timer() - _t) / 1000, 1, 3) + " ms");
    _t = get_timer();
    motion_database_load("run.motion").destroy();
    test_log("SPEED loading run.motion: " + string_format((get_timer() - _t) / 1000, 1, 0) + " ms");
    test_ok(true, "measured");
}

/// Another skeleton: twice as big, arms hanging down in its rest, a node above the hips, bones in another order
function test_retarget()
{
    var _m = test_run(motion_controller_create(mm_assets().database, 1, 2, 40), 60, [[1.4, 1.6, 1]]), _d = _m.database, _n = array_length(_d.bones), _bones = array_create(_n + 1), _map = {}, _all = array_create(_n + 1), _k = 2, _far = 0;
    // the arms at rest hang down: their turn is in the bones above the elbows
    var _down = [0, dsin(45), 0, dcos(45)], _other = [0, -dsin(45), 0, dcos(45)];
    for (var _i = 0; _i < _n; _i++)
    {
        var _name = _d.bones[_i].name, _o = _d.bones[_i].offset, _q = [0, 0, 0, 1];
        if (_name == "LeftShoulder") _q = _down;
        if (_name == "RightShoulder") _q = _other;
        // number n - i: children come before their parents
        _bones[_n - _i] = { name: "their_" + _name, parent: _i == 0 ? 0 : _n - _d.bones[_i].parent, translation: [_o[0] * _k, _o[1] * _k, _o[2] * _k + (_i == 0 ? 0.5 : 0)], rotation: _q };
        _map[$ _name] = "their_" + _name;
    }
    _bones[0] = { name: "root", parent: -1, translation: [0, 0, 1.3], rotation: [0, 0, dsin(15), dcos(15)] };
    // the hips are turned back, so that it looks to +y at rest
    _bones[_n].rotation = [0, 0, -dsin(15), dcos(15)];
    var _r = motion_retarget_create(_m, _bones, _map);
    if (!test_ok(_r != undefined, "made: " + motion_last_error())) return;
    test_near(_r.size, 2, 0.0001, "twice as big");
    _r.update();
    // its bones are where ours are, twice as far
    for (var _i = -1; _i < _n; _i++)
    {
        var _j = _i < 0 ? 0 : _n - _i, _t = _i == 0 ? _r.hips : _bones[_j].translation, _q = [_r.turns[_j * 4], _r.turns[_j * 4 + 1], _r.turns[_j * 4 + 2], _r.turns[_j * 4 + 3]];
        if (_i < 0) { _all[0] = [_q, _t]; continue; }
        var _u = _all[_bones[_j].parent], _v = __motion_turn(_u[0], _t[0], _t[1], _t[2]), _p = [_u[1][0] + _v[0], _u[1][1] + _v[1], _u[1][2] + _v[2]];
        _all[_j] = [__motion_mul(_u[0], _q), _p];
        var _c = dcos(_m.yaw), _s = dsin(_m.yaw), _x = (_p[0] * _c - _p[1] * _s) / _k + _m.x, _y = (_p[0] * _s + _p[1] * _c) / _k + _m.y;
        _far = max(_far, point_distance_3d(_x, _y, _p[2] / _k, _m.places[_i * 3], _m.places[_i * 3 + 1], _m.places[_i * 3 + 2]));
    }
    test_near(_far, 0, 0.0005, "every bone is in its place");
    test_ok(motion_retarget_create(_m, _bones, {}) == undefined && motion_retarget_create(_m, [], _map) == undefined && motion_retarget_create(undefined, _bones, _map) == undefined && motion_retarget_create(_m, [{}], _map) == undefined, "wrong input");
    test_ok(motion_map_vrm().LeftKnee == "leftLowerLeg" && motion_map_mixamo().LeftKnee == "mixamorig:LeftLeg", "maps");
}
