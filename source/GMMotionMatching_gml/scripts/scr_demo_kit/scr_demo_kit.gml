// The demo's frame: a menu, one page at a time, its buttons, and what the unattended runs need. The pages are in the other scr_demo scripts.
//   GMMOTION_AUTOTEST=1   the self-test, then a picture of every page. Also the argument -autotest, or ?autotest=1 in a browser
//   GMMOTION_FILM=course+moments  films without words, see demo_films: 60 raw pictures (1920x1080, four bytes a pixel) for each second in
//                         the folder "show", <name>_0001.raw and on; -q after a name: every 30th as PNG
//   GMMOTION_SHOW=<page>  a film of that page: 30 pictures for each second in the folder "show" (<page>_quick: only a few)
//   GMMOTION_PAGE=<page>  opens that page, not the menu

#macro DEMO_W 1280
#macro DEMO_H 720

/// What a switch says, "" when it is off.
function demo_switch(name) {
    var i, t, f, v;
    if (os_browser == browser_not_a_browser) {
        v = environment_get_variable("GMMOTION_" + string_upper(name));
        if (v != "") return v;
    }
    for (i = 0; i <= parameter_count(); i++) {
        t = parameter_string(i);
        if (t == "-" + name) return "1";
        if (string_pos(name + "=", t) > 0) return string_delete(t, 1, string_pos(name + "=", t) + string_length(name));
    }
    if (os_browser == browser_not_a_browser && file_exists("demo_switches.txt")) {
        f = file_text_open_read("demo_switches.txt");
        t = file_text_read_string(f);
        file_text_close(f);
        if (string_pos(name, t) > 0) return "1";
    }
    return "";
}

function demo_begin() {
    var D = {
        page: undefined, name: "", pages: demo_pages(), buttons: [], sliders: [], mx: 0, my: 0, pressed: false, held: false, released: false, grabbed: -1, over_ui: false,
        testing: demo_switch("autotest") != "", film: string_replace(demo_switch("show"), "_quick", ""), quick: string_pos("_quick", demo_switch("show")) > 0, frames: 0, seconds: 0, ms: 16.7, dt: 0, quiet: false, list: [], clip: "", clip_quick: false, clip_frame: 0, camera: 0, shots: -1, shot_wait: 0, flat_view: undefined, flat_projection: undefined
    };
    global.demo = D;
    if ((D.testing || D.film != "") && os_browser == browser_not_a_browser) exception_unhandled_handler(function(e) {
        // write it down and stop, instead of a window that waits for somebody
        test_log("RESULT=FAIL " + e.longMessage);
        return 1;
    });
    if (os_browser == browser_not_a_browser && os_type != os_android && os_type != os_ios) window_set_size(DEMO_W, DEMO_H);
    display_set_gui_size(DEMO_W, DEMO_H);
    draw_set_font(fnt_demo);
    gpu_set_tex_filter(true);
    var list = os_browser == browser_not_a_browser ? environment_get_variable("GMMOTION_FILM") : "";
    if (list != "") {
        D.list = string_split(list, "+");
        surface_resize(application_surface, 1920, 1080);
        demo_next_film();
    }
    else if (D.film != "") {
        surface_resize(application_surface, 1920, 1080);
        demo_open(D.film);
    }
    else if (D.testing) test_begin();
    else demo_open(demo_switch("page"));
}

/// name: [page, camera of the course, first second, seconds]
function demo_films() {
    return {
        course: ["course", 0, 1.7, 9], side: ["course", 1, 8.6, 9], front: ["course", 2, 15.4, 9.5], top: ["course", 3, 7.6, 10],
        moments: ["moments", 0, 0.5, 11], hills: ["play", 0, 1.6, 9], feet: ["feet", 0, 0.7, 9.4], crowd: ["crowd", 0, 1, 10]
    };
}

/// The next film of the list, or the end
function demo_next_film() {
    var D = global.demo;
    if (array_length(D.list) == 0) { game_end(); return; }
    D.clip = array_shift(D.list);
    D.clip_quick = string_ends_with(D.clip, "-q");
    D.clip = string_replace(D.clip, "-q", "");
    var films = demo_films(), f = films[$ D.clip];
    D.film = f[0];
    D.camera = f[1];
    demo_open(f[0]);
    repeat (round(f[2] * 60)) D.page.step(1 / 60);
    D.clip_frame = 0;
}

/// Opens a page by its name, "" is the menu.
function demo_open(name) {
    var D = global.demo, i;
    if (is_struct(D.page)) D.page.clean();
    D.page = undefined;
    D.name = "";
    D.buttons = [];
    D.sliders = [];
    D.frames = 0;
    D.seconds = 0;
    D.grabbed = -1;
    D.quiet = false;
    for (i = 0; i < array_length(D.pages); i++) {
        if (D.pages[i].name != name) continue;
        D.name = name;
        if (D.film == "") demo_button(20, 16, 170, "Back to menu", function() { demo_open(""); });
        D.page = D.pages[i].make();
        return;
    }
    for (i = 0; i < array_length(D.pages); i++) {
        demo_button(640 - 250, 190 + i * 62, 500, D.pages[i].title, method({ page: D.pages[i].name }, function() { demo_open(page); }));
    }
}

/// A button of the page: act() when pressed; on() says whether it is lit.
function demo_button(bx, by, bw, label, act, on = undefined) {
    var b = { bx: bx, by: by, bw: bw, bh: 44, label: label, act: act, on: on };
    array_push(global.demo.buttons, b);
    return b;
}

/// A slider of the page: change(value) while it is moved.
function demo_slider(bx, by, bw, label, low, high, value, change) {
    var s = { bx: bx, by: by, bw: bw, bh: 44, label: label, low: low, high: high, value: value, change: change };
    array_push(global.demo.sliders, s);
    return s;
}

/// Presses a button by its label, the way a click does: for the self-test.
function demo_press(label) {
    var bs = global.demo.buttons, i;
    for (i = 0; i < array_length(bs); i++) if (bs[i].label == label) { bs[i].act(); return true; }
    return false;
}

function demo_step() {
    var D = global.demo, i, b, hit = false;
    D.dt = (D.film != "" || D.testing) ? 1 / 60 : min(delta_time / 1000000, 0.1);
    D.ms = lerp(D.ms, delta_time / 1000, 0.05);
    if (D.testing && !test_step()) return;
    D.mx = device_mouse_x_to_gui(0);
    D.my = device_mouse_y_to_gui(0);
    D.pressed = mouse_check_button_pressed(mb_left);
    D.held = mouse_check_button(mb_left);
    D.released = mouse_check_button_released(mb_left);
    if (D.testing || D.film != "") { D.pressed = false; D.held = false; D.released = false; D.mx = -100; D.my = -100; }
    if (!D.held) D.grabbed = -1;
    for (i = 0; i < array_length(D.buttons); i++) {
        b = D.buttons[i];
        if (!point_in_rectangle(D.mx, D.my, b.bx, b.by, b.bx + b.bw, b.by + b.bh)) continue;
        hit = true;
        if (D.pressed) {
            D.pressed = false;
            D.grabbed = 1000;
            b.act();
            break;
        }
    }
    for (i = 0; i < array_length(D.sliders); i++) {
        b = D.sliders[i];
        if (point_in_rectangle(D.mx, D.my, b.bx - 10, b.by, b.bx + b.bw + 10, b.by + b.bh)) {
            hit = true;
            if (D.pressed) { D.grabbed = i; D.pressed = false; }
        }
        if (D.grabbed == i) {
            b.value = lerp(b.low, b.high, clamp((D.mx - b.bx) / b.bw, 0, 1));
            b.change(b.value);
        }
    }
    D.over_ui = hit || D.grabbed >= 0;
    if (keyboard_check_pressed(vk_escape) && D.name != "" && D.film == "") demo_open("");
    if (keyboard_check_pressed(ord("H"))) D.quiet = !D.quiet;
    if (is_struct(D.page)) D.page.step(D.dt);
    D.seconds += D.dt;
}

function demo_draw() {
    var D = global.demo;
    D.flat_view = matrix_get(matrix_view);
    D.flat_projection = matrix_get(matrix_projection);
    if (is_struct(D.page)) D.page.draw();
    else draw_clear(#10202c);
    D.frames++;
    if (D.clip != "") {
        D.clip_frame++;
        if (D.clip == "feet") { demo_flat(); D.page.gui(); } // its numbers belong to the film
        var file = $"show/{D.clip}_{string_replace_all(string_format(D.clip_frame, 4, 0), " ", "0")}";
        if (D.clip_quick) { if (D.clip_frame mod 30 == 1) surface_save(application_surface, file + ".png"); }
        else {
            var raw = buffer_create(1920 * 1080 * 4, buffer_fixed, 1);
            buffer_get_surface(raw, application_surface, 0);
            buffer_save(raw, file + ".raw");
            buffer_delete(raw);
        }
        var films = demo_films(), length = films[$ D.clip];
        if (D.clip_frame >= length[3] * 60) demo_next_film();
        return;
    }
    if (D.film != "") {
        var every = D.quick ? 90 : 2;
        if (D.page.film_captions) {
            demo_flat();
            D.page.gui();
        }
        if (D.frames mod every == 0) surface_save(application_surface, "show/" + string_replace_all(string_format(D.frames div 2 - 1, 4, 0), " ", "0") + ".png");
        if (D.frames >= D.page.film_seconds * 60) game_end();
        return;
    }
    if (D.testing) test_draw();
}

/// Back to flat drawing, x 0 to DEMO_W and y 0 to DEMO_H, on the picture.
function demo_flat() {
    matrix_set(matrix_world, matrix_build_identity());
    matrix_set(matrix_view, global.demo.flat_view);
    matrix_set(matrix_projection, global.demo.flat_projection);
}

function demo_text(tx, ty, text, size = 20, colour = c_white, h = fa_left) {
    var k = size / 32;
    draw_set_halign(h);
    draw_set_valign(fa_top);
    draw_set_colour(c_black);
    draw_set_alpha(0.6);
    draw_text_transformed(tx + 1, ty + 1.5, text, k, k, 0);
    draw_set_alpha(1);
    draw_set_colour(colour);
    draw_text_transformed(tx, ty, text, k, k, 0);
    draw_set_halign(fa_left);
}

function demo_panel(x1, y1, x2, y2, colour = #0c1822, alpha = 0.62) {
    draw_set_alpha(alpha);
    draw_set_colour(colour);
    draw_roundrect_ext(x1, y1, x2, y2, 12, 12, false);
    draw_set_alpha(1);
    draw_set_colour(c_white);
}

function demo_gui() {
    var D = global.demo, i, b, lit;
    if (D.film != "" || (D.testing && D.shots < 0)) return;
    draw_set_font(fnt_demo);
    if (D.name == "") {
        demo_text(640, 60, "GMMotionMatching", 56, c_white, fa_center);
        demo_text(640, 134, DEMO_LINE, 21, #9cc4d8, fa_center);
        demo_text(640, 684, "H hides the buttons, Escape goes back", 16, #7894a4, fa_center);
    }
    else if (!D.quiet) D.page.gui();
    if (D.quiet && D.name != "") return;
    for (i = 0; i < array_length(D.buttons); i++) {
        b = D.buttons[i];
        lit = is_callable(b.on) && b.on();
        demo_panel(b.bx, b.by, b.bx + b.bw, b.by + b.bh, lit ? #1c7c94 : #0c1822, point_in_rectangle(D.mx, D.my, b.bx, b.by, b.bx + b.bw, b.by + b.bh) ? 0.9 : 0.66);
        demo_text(b.bx + b.bw / 2, b.by + 9, b.label, 19, c_white, fa_center);
    }
    for (i = 0; i < array_length(D.sliders); i++) {
        b = D.sliders[i];
        demo_panel(b.bx - 12, b.by, b.bx + b.bw + 12, b.by + b.bh);
        demo_text(b.bx, b.by + 2, b.label, 16, #d4e8f0);
        lit = b.bx + b.bw * (b.value - b.low) / (b.high - b.low);
        draw_set_colour(#48606c);
        draw_roundrect_ext(b.bx, b.by + 30, b.bx + b.bw, b.by + 34, 4, 4, false);
        draw_set_colour(#50d0f0);
        draw_circle(lit, b.by + 32, 8, false);
        draw_set_colour(c_white);
    }
    if (D.name != "" && !D.testing) demo_text(DEMO_W - 20, 12, string(round(1000 / max(1, D.ms))) + " fps", 17, #c0d8e4, fa_right);
}

/// What every page has. A page: function MyPage() : DemoPage() constructor { step, draw, gui, clean }
function DemoPage() constructor {
    film_seconds = 10;
    film_captions = false;
    shot_frames = 60;              // when the self-test takes its picture
    static step = function(dt) { };
    static draw = function() { draw_clear(#10202c); };
    static gui = function() { };
    static clean = function() { };
}
