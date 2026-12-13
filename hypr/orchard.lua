---@module 'hl'
-- orchard: macOS Tahoe for Hyprland (0.55+ Lua config).
--
-- Loaded by the rice hook (hook.lua) instead of your own hyprland.lua while orchard is the
-- active rice. Machine-specific bits (monitors, input devices, extra binds) live in
-- ~/.config/orchard/host.lua, so this file stays the same on every machine.
--
-- Keys: the usual Windows / Linux ones (Alt+Tab, Alt+F4, Super+L …), not macOS's ⌘.
-- Ctrl and Alt are never remapped, so apps keep their normal shortcuts. Glyphs: ⊞ Super, ⌥ Alt, ⌃ Ctrl.

local HOME   = os.getenv("HOME")
local SELF   = debug.getinfo(1, "S").source:sub(2)
local REPO   = SELF:match("(.*)/hypr/[^/]*$") or (HOME .. "/workspace/orchard")
local BIN    = REPO .. "/bin/"
local orch   = BIN .. "orchard "

local function load_host()
    local path = (os.getenv("XDG_CONFIG_HOME") or (HOME .. "/.config")) .. "/orchard/host.lua"
    local ok, host = pcall(dofile, path)
    if ok and type(host) == "table" then return host end
    if not ok then hl.notification.create({ text = "orchard: host.lua: " .. tostring(host), duration = 8000, icon = "error" }) end
    return {}
end
local host = load_host()

------------------------------------------------------------------
-- MONITORS / INPUT  (host.lua)
------------------------------------------------------------------
for _, m in ipairs(host.monitors or { { output = "", mode = "preferred", position = "auto", scale = "auto" } }) do
    hl.monitor(m)
end

local input = {
    kb_layout    = "us",
    kb_options   = "grp:win_space_toggle",    -- Super+Space switches keyboard layout, like Windows
    follow_mouse = 2,                         -- focus follows clicks, not the pointer (macOS)
    float_switch_override_focus = 0,
    touchpad = {
        natural_scroll       = true,          -- macOS default
        scroll_factor        = 0.35,
        disable_while_typing = true,
        clickfinger_behavior = true,           -- two-finger click = right click
        tap_to_click         = true,
    },
}
-- System Settings ▸ Trackpad writes runtime.lua; host.lua still wins for anything it sets
local rt = {}
do
    local ok, r = pcall(dofile, (os.getenv("XDG_CONFIG_HOME") or (HOME .. "/.config")) .. "/orchard/runtime.lua")
    if ok and type(r) == "table" then rt = r end
end
for k, v in pairs(rt.input or {}) do
    if k == "touchpad" then for tk, tv in pairs(v) do input.touchpad[tk] = tv end else input[k] = v end
end
for k, v in pairs(host.input or {}) do
    if k == "touchpad" then for tk, tv in pairs(v) do input.touchpad[tk] = tv end else input[k] = v end
end
hl.config({ input = input })
-- a fullscreen app (games, video) covers the menu bar and Dock, like a Mac's fullscreen Space;
-- Hyprland would otherwise let a bar that (re)starts during the game draw on top of it
hl.config({ layers = { allow_new_top_layers_over_existing_fullscreen = false } })
for _, d in ipairs(host.devices or {}) do hl.device(d) end

------------------------------------------------------------------
-- ENVIRONMENT
------------------------------------------------------------------
hl.env("XCURSOR_THEME", "macOS")
hl.env("HYPRCURSOR_THEME", "macOS")
hl.env("XCURSOR_SIZE", host.cursor_size or 24)
hl.env("HYPRCURSOR_SIZE", host.cursor_size or 24)
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("GTK_THEME", "")
hl.env("ORCHARD", "1")
for k, v in pairs(host.env or {}) do hl.env(k, v) end

------------------------------------------------------------------
-- SESSION
------------------------------------------------------------------
-- `rice session-start orchard` masks the visual units of your normal desktop for this boot,
-- starts its session target (so its background services keep running) and orchard's own.
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE ELECTRON_OZONE_PLATFORM_HINT QT_QPA_PLATFORM XCURSOR_THEME XCURSOR_SIZE && " .. BIN .. "rice session-start orchard")
    if host.lock_on_start then hl.exec_cmd(orch .. "lock --immediate") end
    -- Hyprland loads its cursor before the config's hl.env runs, so set it again explicitly
    hl.exec_cmd("hyprctl setcursor macOS " .. (host.cursor_size or 24))
end)
hl.on("hyprland.shutdown", function()
    hl.exec_cmd("systemctl --user stop orchard-session.target")
end)

------------------------------------------------------------------
-- LOOK  (Tahoe: large soft shadows, squircle corners, hairline edge, no gaps)
------------------------------------------------------------------
local ON_AC = true
do
    local f = io.open("/sys/class/power_supply/AC0/online") or io.open("/sys/class/power_supply/AC/online") or io.open("/sys/class/power_supply/ADP1/online")
    if f then ON_AC = f:read("l") ~= "0"; f:close() end
end

hl.config({
    general = {
        gaps_in          = 0,
        gaps_out         = 0,
        float_gaps       = 0,
        border_size      = 1,
        layout           = "dwindle",
        resize_on_border = true,
        extend_border_grab_area = 12,
        hover_icon_on_border    = true,
        col = {
            active_border   = "rgba(00000033)",
            inactive_border = "rgba(00000026)",
        },
        snap = {
            enabled      = true,
            window_gap   = 8,
            monitor_gap  = 8,
            border_overlap = false,
        },
    },
    decoration = {
        rounding         = 16,
        rounding_power   = 3.0,      -- continuous-curvature "squircle" corners
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        dim_inactive     = false,
        shadow = {
            enabled        = true,
            range          = ON_AC and 60 or 30,
            render_power   = 3,
            offset         = "0 18",
            scale          = 0.97,
            color          = "rgba(00000070)",
            color_inactive = "rgba(00000038)",
        },
        blur = {
            enabled           = true,
            size              = 14,
            passes            = ON_AC and 4 or 2,
            new_optimizations = true,
            xray              = false,
            noise             = 0.012,
            contrast          = 1.0,
            brightness        = 1.05,
            vibrancy          = 0.40,
            vibrancy_darkness = 0.1,
            popups            = true,
            popups_ignorealpha = 0.3,
            special           = false,
        },
    },
    animations = { enabled = true },
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        force_default_wallpaper  = 0,
        background_color         = "rgb(1d3f8a)",
        mouse_move_enables_dpms  = true,
        key_press_enables_dpms   = true,
        focus_on_activate        = true,
        middle_click_paste       = false,
        close_special_on_empty   = true,
        initial_workspace_tracking = 0,
    },
    binds = {
        hide_special_on_workspace_change = true,
        allow_workspace_cycles = false,
    },
    cursor = {
        no_hardware_cursors = host.no_hardware_cursors ~= false,
        inactive_timeout    = 0,
        no_warps            = true,            -- focusing a window never moves the pointer (macOS)
    },
    xwayland = { force_zero_scaling = true },
    dwindle = { preserve_split = true },
})

-- macOS motion: quick fades, a slight scale on open, Spaces slide sideways.
hl.curve("mac",       { type = "bezier", points = { { 0.25, 0.1 }, { 0.25, 1.0 } } })
hl.curve("macout",    { type = "bezier", points = { { 0.4, 0.0 }, { 1.0, 1.0 } } })
hl.curve("spaces",    { type = "bezier", points = { { 0.22, 0.95 }, { 0.3, 1.0 } } })
hl.curve("spring",    { type = "spring", mass = 1, stiffness = 120, damping = 18 })
hl.animation({ leaf = "windows",          enabled = true, speed = 3.5, spring = "spring" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 2.6, bezier = "mac",    style = "popin 92%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 2.2, bezier = "macout", style = "popin 92%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 3.5, spring = "spring" })
hl.animation({ leaf = "border",           enabled = false })
hl.animation({ leaf = "fade",             enabled = true, speed = 2.6, bezier = "mac" })
hl.animation({ leaf = "layers",           enabled = true, speed = 2.4, bezier = "mac", style = "fade" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 4.2, bezier = "spaces", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2.6, bezier = "mac", style = "fade" })

------------------------------------------------------------------
-- WINDOWS  (everything floats, like a Mac; ⌃🌐 arrows / Window menu tile on request)
------------------------------------------------------------------
-- No `center` here: Hyprland already centres Wayland windows and X11 windows that ask for 0,0,
-- and `center` would only override X11 apps that place themselves. That broke two things: X11
-- popup menus (override-redirect, e.g. Steam's) were pulled to the middle of the screen, and
-- apps that ignore move events while mapping (SDL3, so Steam) kept the position they asked for,
-- so every menu opened off by the distance Hyprland had moved the window.
hl.window_rule({ name = "mac-float", match = { class = ".*" }, float = true })

-- X11 apps don't always hear about a move made while they map (SDL3 mutes move events then), so
-- after the app has settled, nudge it 1 px and back: each same-size move sends the client a
-- synthetic ConfigureNotify with its real position (ICCCM), and menus open where they belong.
local function x11_resync(w)
    local ok, mapped = pcall(function() return w.mapped end)
    if not ok or not mapped then return end
    local sel = "address:" .. w.address
    hl.dispatch(hl.dsp.window.move({ x = 1, y = 0, relative = true, window = sel }))
    hl.dispatch(hl.dsp.window.move({ x = -1, y = 0, relative = true, window = sel }))
end

-- Apps that remember a huge size (maximised on another desktop, or just big) open at most 90 %
-- of the free area (between the menu bar and the Dock), centred in it, so there is always a
-- margin around a new window. Runs before the window's first frame, so nothing jumps.
local function fit_new(w)
    if not w or not w.floating or (w.fullscreen or 0) > 0 or not w.monitor then return end
    -- untitled X11 windows are popups (menus, tooltips, drag icons): the app places those itself
    if w.xwayland and (w.title or "") == "" then return end
    local m, r = w.monitor, w.monitor.reserved or {}
    local s = m.scale or 1
    local ax, ay = m.x + (r.left or 0), m.y + (r.top or 0)
    local aw = m.width / s - (r.left or 0) - (r.right or 0)
    local ah = m.height / s - (r.top or 0) - (r.bottom or 0)
    local mw, mh = math.floor(aw * 0.9), math.floor(ah * 0.9)
    local cw, ch = w.size.x, w.size.y
    if cw <= mw and ch <= mh then return end
    local nw, nh = math.min(cw, mw), math.min(ch, mh)
    hl.dispatch(hl.dsp.window.resize({ x = nw, y = nh, window = w }))
    hl.dispatch(hl.dsp.window.move({ x = math.floor(ax + (aw - nw) / 2), y = math.floor(ay + (ah - nh) / 2), window = w }))
    if w.xwayland then hl.timer(function() x11_resync(w) end, { timeout = 400, type = "oneshot" }) end
end
-- orchard-snap (plugins/orchard-snap, built by `orchard build-plugins`): Mac window edges (resize
-- from the side you grab, title bar included), X11 title-bar drags (Steam), dragged windows stop
-- at the menu bar, and letting go at the very top of a screen calls this to fill it (Windows'
-- drag-to-top; the window.fullscreen hook below turns it into a plain screen-filling window).
function orchard_snap_top(addr)
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "set", window = "address:" .. addr }))
end
-- Zoom, the Mac way: a "maximised" window is just a floating window filling the free area.
-- Hyprland's own maximised state is a fullscreen mode, and every other floating window draws
-- above a fullscreen one, so clicking or ⌥Tab-ing to it could never bring it forward. Every
-- maximise (title-bar double-click, drag to the top, Window ▸ Zoom, apps asking for it
-- themselves) is turned into exactly that geometry right away; maximising a filled window
-- again puts it back where it was.
local zoomed = {}                        -- address → { before = {x,y,w,h}, fill = {x,y,w,h} }
local function geo(w) return { w.at.x, w.at.y, w.size.x, w.size.y } end
local function same(a, b)
    for i = 1, 4 do if math.abs(a[i] - b[i]) > 3 then return false end end
    return true
end
local function place(w, g)
    hl.dispatch(hl.dsp.window.resize({ x = g[3], y = g[4], window = w }))
    hl.dispatch(hl.dsp.window.move({ x = g[1], y = g[2], window = w }))
end
function orchard_unmaximize(addr)
    local w = hl.get_window("address:" .. addr)
    if not w or not w.floating or (w.fullscreen or 0) ~= 1 then return end
    local fill = geo(w)                  -- Hyprland's maximised box = exactly the free area
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = w }))
    w = hl.get_window("address:" .. addr)
    if not w then return end
    local back, z = geo(w), zoomed[w.address]   -- un-maximising restores the size from before
    if z and same(back, z.fill) then
        zoomed[w.address] = nil
        place(w, z.before)
    else
        zoomed[w.address] = { before = back, fill = fill }
        place(w, fill)
    end
end
-- A workspace holds one fullscreen-or-maximised window, so an app that opens (or gets) maximised
-- next to a fullscreen game knocks the game out of fullscreen: Vivaldi opening maximised on the
-- game's screen left CS2 a floating window, 12-12. Remember each workspace's real-fullscreen
-- window and, when a maximise pushed it out, give it fullscreen back once the maximise has become
-- a zoom; the new window stays in front of it, like tabbing out of the game.
local real_fs = {}                       -- workspace id → address of its real-fullscreen window
local dropped = {}                       -- workspace id → that address, for a moment after it lost fullscreen
local function ws_id(w) return w.workspace and w.workspace.id end
local function restore_fullscreen(ws, addr, front)
    local p = hl.get_window("address:" .. addr)
    if not p or (p.fullscreen or 0) ~= 0 or ws_id(p) ~= ws then return end
    hl.dispatch(hl.dsp.window.fullscreen({ action = "set", window = "address:" .. addr }))
    real_fs[ws] = addr
    if hl.get_window("address:" .. front) then
        hl.dispatch(hl.dsp.focus({ window = "address:" .. front }))
        hl.dispatch(hl.dsp.window.bring_to_top())
    end
end
-- Games stay fullscreen. CS2 kept dropping to a floating window mid-match on 12-12 with no new
-- or maximised window around, so whatever knocks a game out (a drag, another window's fullscreen,
-- something not found yet), it goes back to fullscreen. Only leaving it on purpose (SUPER+F:
-- ember-fullscreen writes "ADDRESS EPOCH" to $XDG_RUNTIME_DIR/fullscreen-intent first) keeps it
-- windowed. At most 3 restores per window in 20 s, so it can never fight another fullscreen app.
local GAME_CLASSES = { "^steam_app_", "^gamescope$", "^cs2$", "^VIctory$" }
local game_fs = {}                       -- address → true while a game is in real fullscreen
local game_restores = {}                 -- address → epoch seconds of recent restores
local function is_game(w)
    local c = w.class or ""
    for _, p in ipairs(GAME_CLASSES) do if c:match(p) then return true end end
    return false
end
local function left_on_purpose(addr)
    local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/fullscreen-intent")
    if not f then return false end
    local a, t = (f:read("l") or ""):match("^(%S+)%s+(%d+)")
    f:close()
    return a and (a == addr or a == addr:gsub("^0x", "")) and os.time() - tonumber(t) <= 3
end
local function keep_game_fullscreen(addr)
    local now, recent = os.time(), {}
    for _, t in ipairs(game_restores[addr] or {}) do if now - t < 20 then recent[#recent + 1] = t end end
    game_restores[addr] = recent
    if #recent >= 3 then return end
    hl.timer(function()
        local g = hl.get_window("address:" .. addr)
        if not g or (g.fullscreen or 0) ~= 0 or not g.workspace then return end
        for _, o in ipairs(hl.get_windows({ mapped = true }) or {}) do
            if o.address ~= addr and o.workspace and o.workspace.id == g.workspace.id and (o.fullscreen or 0) == 2 then return end
        end
        local front = hl.get_active_window()
        recent[#recent + 1] = os.time()
        hl.dispatch(hl.dsp.window.fullscreen({ action = "set", window = "address:" .. addr }))
        game_fs[addr] = true
        if front and front.address ~= addr and front.workspace and front.workspace.id == g.workspace.id then
            hl.dispatch(hl.dsp.focus({ window = "address:" .. front.address }))
            hl.dispatch(hl.dsp.window.bring_to_top())
        end
    end, { timeout = 250, type = "oneshot" })
end
-- a game already fullscreen when the config (re)loads is guarded too
for _, w in ipairs(hl.get_windows({ mapped = true }) or {}) do
    if (w.fullscreen or 0) == 2 and is_game(w) then game_fs[w.address] = true end
end
hl.on("window.fullscreen", function(w)
    if not w then return end
    local fs, ws = w.fullscreen or 0, ws_id(w)
    if fs == 2 and ws then real_fs[ws] = w.address end
    if fs == 2 and is_game(w) then game_fs[w.address] = true end
    if fs == 0 and game_fs[w.address] then
        game_fs[w.address] = nil
        if not left_on_purpose(w.address) then keep_game_fullscreen(w.address) end
    end
    if fs == 0 and ws and real_fs[ws] == w.address then
        real_fs[ws], dropped[ws] = nil, w.address
        hl.timer(function() if dropped[ws] == w.address then dropped[ws] = nil end end, { timeout = 500, type = "oneshot" })
    end
    if fs ~= 1 then return end
    local addr = w.address                -- a tick later: the maximised box is laid out by then
    local game = ws and (dropped[ws] or real_fs[ws])
    if game == addr then game = nil end
    hl.timer(function()
        orchard_unmaximize(addr)
        if game then restore_fullscreen(ws, game, addr) end
    end, { timeout = 1, type = "oneshot" })
end)
hl.on("window.destroy", function(w)
    if not w then return end
    zoomed[w.address], game_fs[w.address], game_restores[w.address] = nil, nil, nil
    for ws, a in pairs(real_fs) do if a == w.address then real_fs[ws] = nil end end
end)

-- Cascade, like a Mac: a new window that would land exactly on top of another one (a second
-- terminal opened right on the first, so only one ever showed) steps down and right by a title
-- bar until it is clear; past the bottom or right edge it starts again at the top-left.
local CASCADE = 28
local function cascade(addr)
    local w = hl.get_window("address:" .. addr)
    if not w or not w.floating or (w.fullscreen or 0) > 0 or not w.monitor or not w.workspace then return end
    if w.xwayland and (w.title or "") == "" then return end
    if tostring(w.workspace.name or ""):sub(1, 8) == "special:" then return end
    local others = {}
    for _, o in ipairs(hl.get_windows({ mapped = true, floating = true }) or {}) do
        if o.address ~= addr and o.workspace and o.workspace.id == w.workspace.id and (o.fullscreen or 0) == 0 then
            others[#others + 1] = { o.at.x, o.at.y }
        end
    end
    local m, r = w.monitor, w.monitor.reserved or {}
    local s = m.scale or 1
    local ax, ay = m.x + (r.left or 0), m.y + (r.top or 0)
    local aw = m.width / s - (r.left or 0) - (r.right or 0)
    local ah = m.height / s - (r.top or 0) - (r.bottom or 0)
    local x, y = w.at.x, w.at.y
    local function taken()
        for _, p in ipairs(others) do
            if math.abs(p[1] - x) <= 6 and math.abs(p[2] - y) <= 6 then return true end
        end
        return false
    end
    local tries = 0
    while taken() and tries < 40 do
        tries = tries + 1
        x, y = x + CASCADE, y + CASCADE
        if x + w.size.x > ax + aw or y + w.size.y > ay + ah then
            x, y = ax + CASCADE * (tries % 8), ay + CASCADE * (tries % 8)   -- wrap to the top-left
        end
    end
    if x ~= w.at.x or y ~= w.at.y then
        hl.dispatch(hl.dsp.window.move({ x = math.floor(x), y = math.floor(y), window = "address:" .. addr }))
        if w.xwayland then hl.timer(function() x11_resync(w) end, { timeout = 400, type = "oneshot" }) end
    end
end

-- once at map, once a tick later: the client's first commit can still carry its own size
hl.on("window.open", function(w)
    fit_new(w)
    hl.timer(function() fit_new(w); cascade(w.address) end, { timeout = 1, type = "oneshot" })
end)

do
    local snap = (os.getenv("XDG_DATA_HOME") or (HOME .. "/.local/share")) .. "/orchard/plugins/orchard-snap.so"
    local function loaded()
        for _, p in ipairs(hl.get_loaded_plugins and hl.get_loaded_plugins() or {}) do
            if p.name == "orchard-snap" then return true end
        end
        return false
    end
    -- Plugin loads are declarative: EVERY config load must ask for the plugin again. Asking only
    -- when it was not loaded made Hyprland unload it, reload, load it, reload... until the stack
    -- overflowed (crashed magi 12-12 on every switch into orchard and on safe mode's Load config).
    local f = io.open(snap)
    if f then f:close(); pcall(hl.plugin.load, snap) end
    -- it does the edge resizing (one axis per side, title bar included): Hyprland's own
    -- border resize would grab the nearest corner first
    if loaded() then hl.config({ general = { resize_on_border = false, hover_icon_on_border = false } }) end
end

------------------------------------------------------------------
-- TITLE BARS  (hyprbars, Hyprland's official plugin; `orchard build-plugins` builds it)
------------------------------------------------------------------
-- Mac title bar with traffic lights for windows that don't draw their own. Loaded only while
-- orchard runs: hook.lua unloads it again when you switch back to your own desktop.
local PLUGIN_DIR = (os.getenv("XDG_DATA_HOME") or (HOME .. "/.local/share")) .. "/orchard/plugins/"
local function exists(path) local f = io.open(path) if f then f:close() return true end return false end
if exists(PLUGIN_DIR .. "hyprbars.so") and pcall(hl.plugin.load, PLUGIN_DIR .. "hyprbars.so") and hl.plugin.hyprbars then
    local mf = io.open((os.getenv("XDG_STATE_HOME") or (HOME .. "/.local/state")) .. "/orchard/appearance")
    local dark = mf and mf:read("l") == "dark"
    if mf then mf:close() end
    hl.config({ plugin = { hyprbars = {
        bar_height                 = 28,
        bar_color                  = dark and "rgb(2c2c2e)" or "rgb(ececec)",
        ["col.text"]               = dark and "rgb(dcdcdc)" or "rgb(4d4d4d)",
        bar_text_font              = "SF Pro Text",
        bar_text_size              = 10,
        bar_text_weight            = "semibold",
        bar_text_align             = "center",
        bar_buttons_alignment      = "left",
        bar_padding                = 13,
        bar_button_padding         = 8,
        bar_part_of_window         = true,
        bar_precedence_over_border = true,
        icon_on_hover              = true,
        inactive_button_color      = dark and "rgb(4b4b4d)" or "rgb(d1d1d1)",
        on_double_click            = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized" })']],   -- becomes a Mac zoom (window.fullscreen hook)
        bar_blur                   = true,   -- only bars with a translucent colour blur (the glass ones below)
    } } })
    -- glass apps (Terminal, hearth): the bar takes the body's translucent colour, so bar + body are one slab
    local solid = false
    do
        local sf = io.open((os.getenv("XDG_CONFIG_HOME") or (HOME .. "/.config")) .. "/orchard/settings.json")
        if sf then solid = (sf:read("a") or ""):find('"reduceTransparency"%s*:%s*true') ~= nil; sf:close() end
    end
    if not solid then
        hl.window_rule({ name = "bars-glass-apps", match = { class = "^(kitty|dev\\.hearth\\.Hearth)$" },
            ["hyprbars:bar_color"] = dark and "rgba(1e1e1ec7)" or "rgba(ffffffc7)" })
    end
    -- traffic lights, left to right: close · minimise · full screen
    local function button(color, icon, action)
        hl.plugin.hyprbars.add_button({ bg_color = color, fg_color = "rgba(00000099)", size = 12, icon = icon, action = action })
    end
    button("rgb(ff5f57)", "×", "hyprctl dispatch 'hl.dsp.window.close()'")
    button("rgb(febc2e)", "−", "hyprctl dispatch 'hl.dsp.global(\"orchard:minimize\")'")
    button("rgb(28c840)", "+", "hyprctl dispatch 'hl.dsp.window.fullscreen()'")
    -- only apps known to draw their own close/minimise buttons skip our bar; everything else
    -- (Spotify, terminals, most Electron/Qt/X11 apps) gets one, so every window can be closed,
    -- minimised and moved. Unsure about an app? Leave it out: a bar too many beats none.
    hl.window_rule({ name = "bars-off-csd", ["hyprbars:no_bar"] = true, match = { class =
        "^(vivaldi.*|chromium|google-chrome.*|brave-browser|firefox|librewolf|zen.*|discord|vesktop|com.t3tools.T3Code|code|code-oss|Code|cursor|steam|org.quickshell|quickshell|org.gnome.*|com.mitchellh.ghostty)$" } })
    if host.no_title_bar then
        hl.window_rule({ name = "bars-off-host", ["hyprbars:no_bar"] = true, match = { class = host.no_title_bar } })
    end
end
hl.window_rule({ name = "idle-fullscreen", match = { class = ".*" }, idle_inhibit = "fullscreen" })
hl.window_rule({
    name = "pip", match = { title = "^(Picture-in-Picture|Picture in picture)$" },
    pin = true, keep_aspect_ratio = true,
    size = { "monitor_w*0.26", "monitor_h*0.26" }, move = { "monitor_w*0.73", "monitor_h*0.70" },
})

-- the shell's layers: glass everywhere, no fade on menus (macOS menus snap open)
hl.layer_rule({ match = { namespace = "^orchard-bar$" },     blur = false })
hl.layer_rule({ match = { namespace = "^orchard-popup$" },   blur = true, ignore_alpha = 0.35, no_anim = true })
hl.layer_rule({ match = { namespace = "^orchard-banner$" },  blur = true, ignore_alpha = 0.35, no_anim = true })
hl.layer_rule({ match = { namespace = "^orchard-dock$" },    blur = true, ignore_alpha = 0.12, no_anim = true })
hl.layer_rule({ match = { namespace = "^orchard-overlay$" }, blur = true, ignore_alpha = 0.3, no_anim = true })
hl.layer_rule({ match = { namespace = "^orchard-full$" },    blur = true, ignore_alpha = 0.0, no_anim = true })
hl.layer_rule({ match = { namespace = "^orchard-desktop$" }, no_anim = true })
hl.layer_rule({ match = { namespace = "^orchard-fx$" },      no_anim = true })
hl.layer_rule({ match = { namespace = "^hyprpicker$" },      no_anim = true })
hl.layer_rule({ match = { namespace = "^selection$" },       no_anim = true })

------------------------------------------------------------------
-- LIQUID GLASS REFRACTION  (hyprglass plugin, opt-in trial)
------------------------------------------------------------------
-- Real refraction, chromatic edges and lens bend on the shell's glass layers, instead of
-- Hyprland's plain blur. Off unless hyprglass.so is installed AND ~/.config/orchard/glass-plugin
-- exists (`orchard glass on|off`). Both are files, so every config load asks for the same thing:
-- plugin loads are declarative, never gate them on hl.get_loaded_plugins().
do
    local glass_so = PLUGIN_DIR .. "hyprglass.so"
    local flag = (os.getenv("XDG_CONFIG_HOME") or (HOME .. "/.config")) .. "/orchard/glass-plugin"
    if exists(glass_so) and exists(flag) and pcall(hl.plugin.load, glass_so) and hl.plugin.hyprglass then
        local hg = hl.plugin.hyprglass
        -- host.glass_blur scales every blur below (1 = as tuned on a 1x desktop screen)
        local gb = tonumber(host.glass_blur) or 1
        local function blur(s) return s * gb end
        local function iters(n) return math.max(1, math.floor(n * gb + 0.5)) end
        local mf = io.open((os.getenv("XDG_STATE_HOME") or (HOME .. "/.local/state")) .. "/orchard/appearance")
        local dark = mf and mf:read("l") == "dark"
        if mf then mf:close() end
        hg.config({
            enabled       = false,               -- windows keep their own look; only the layers below
            default_theme = dark and "dark" or "light",
            default_preset = "orchard",
            layers = { enabled = true, mask_mode = "contour", mask_feather = 0.05 },
            debug  = { timers = true },          -- `hyprctl hyprglass stats`: GPU time per stage
        })
        -- the shell draws its own tint, rim and sheen (widgets/Glass.qml): the plugin adds the
        -- bend, the coloured edge and the blur behind, and stays out of the colour
        hg.preset("orchard", {
            tint_color           = 0x00000000,
            blur_strength        = blur(0.8),    -- light frost: a heavy blur leaves nothing to bend
            blur_iterations      = iters(2),
            refraction_strength  = 1.0,
            refraction_spread    = 0.6,
            chromatic_aberration = 0.5,
            fresnel_strength     = 0.45,
            specular_strength    = 0.5,
            lens_distortion      = 0.5,
            edge_thickness_px    = 24,
        })
        hg.preset("orchard-dock", { inherits = "orchard", edge_thickness_px = 30, blur_strength = blur(0.4) })
        -- same cut-offs as the blur layer rules above: shadows stay out of the glass
        hg.layer("orchard-popup",   { mask_threshold = 0.3 })
        hg.layer("orchard-banner",  { mask_threshold = 0.3 })
        hg.layer("orchard-dock",    { mask_mode = "region", preset = "orchard-dock" })   -- BackgroundEffect in Dock.qml
        hg.layer("orchard-overlay", { mask_threshold = 0.28 })
        -- orchard's own windows (System Settings, About This Mac) are glass too
        hg.preset("orchard-window", { inherits = "orchard", blur_strength = blur(1.6), blur_iterations = iters(3), edge_thickness_px = 30 })
        hl.window_rule({ name = "orchard-glass-windows", tag = "+hyprglass_enabled",
            match = { class = "^(org.quickshell|quickshell)$", title = "^(System Settings|About .*)$" } })
        hl.window_rule({ name = "orchard-glass-windows-preset", tag = "+hyprglass_preset_orchard-window",
            match = { class = "^(org.quickshell|quickshell)$", title = "^(System Settings|About .*)$" } })
        -- Terminal and hearth (hyprbars title bar) stay on Hyprland's blur: hyprglass on a window
        -- with a hyprbars bar drew a dark band under the bar (12-13), so only bar-less windows here
    end
end

------------------------------------------------------------------
-- KEYS
------------------------------------------------------------------
local function global(name) return hl.dsp.global("orchard:" .. name) end
local function sh(cmd) return hl.dsp.exec_cmd(cmd) end

-- Apps keep their own Ctrl / Alt shortcuts: orchard never remaps them (Ctrl+C copies, Alt+←
-- goes back). The desktop uses the usual Windows / Linux keys (Alt+Tab, Alt+F4, Super+L …).

-- apps & windows
hl.bind("ALT + tab",            global("switcherNext"))                  -- Alt+Tab app switcher
hl.bind("ALT + SHIFT + tab",    global("switcherPrev"))
-- Letting go of Alt picks the highlighted app. A release bind on Alt is suppressed once ALT+Tab
-- has fired, and the switcher's own key handler misses a quick tap (Alt is up before its layer
-- has the keyboard), so watch the raw keys here: Tab pressed while Alt is down arms it, Alt going
-- up commits. Commit does nothing when the switcher isn't open.
do
    local ALT_L, ALT_R, TAB = 64, 108, 23   -- xkb keycodes
    local alt_down, armed = 0, false
    hl.on("input.keyboard.key", function(code, _, state)
        if code == ALT_L or code == ALT_R then
            if state == 1 then alt_down = alt_down + 1 return end
            alt_down = math.max(0, alt_down - 1)
            if alt_down == 0 and armed then
                armed = false
                hl.dispatch(global("switcherCommit"))
            end
        elseif code == TAB and state == 1 and alt_down > 0 then
            armed = true
        end
    end)
end
hl.bind("ALT + escape",         global("switcherCancel"))
hl.bind("ALT + F4",             hl.dsp.window.close())                   -- Alt+F4 close window
hl.bind("CTRL + SHIFT + escape", global("forceQuit"))                    -- Ctrl+Shift+Esc Force Quit
hl.bind("CTRL + ALT + Delete",  global("logout"))                        -- Ctrl+Alt+Del log out…
hl.bind("SUPER + L",            sh(orch .. "lock"))                      -- Super+L lock
hl.bind("SUPER + S",            global("spotlight"))                     -- Super+S Spotlight (search)
hl.bind("SUPER + E",            sh("xdg-open " .. HOME))                 -- Super+E Finder
hl.bind("SUPER + period",       global("emoji"))                         -- Super+. emoji
hl.bind("SUPER + V",            global("clipboard"))                     -- Super+V clipboard history (Spotlight)
hl.bind("CTRL + ALT + T",       sh(BIN .. "orchard-term"))               -- Ctrl+Alt+T terminal
hl.bind("SUPER + mouse:272",    hl.dsp.window.drag(),   { mouse = true })  -- Super-drag moves
hl.bind("SUPER + mouse:273",    hl.dsp.window.resize(), { mouse = true })

-- window snapping (Windows: Super+arrows)
local function place(x, y, w, h) return sh(orch .. "place active " .. x .. " " .. y .. " " .. w .. " " .. h) end
hl.bind("SUPER + left",         place(0, 0, 0.5, 1))                     -- Super+← left half
hl.bind("SUPER + right",        place(0.5, 0, 0.5, 1))                   -- Super+→ right half
hl.bind("SUPER + up",           place(0, 0, 1, 1))                       -- Super+↑ fill
hl.bind("SUPER + down",         global("minimize"))                      -- Super+↓ minimise

-- Spaces & Mission Control (Windows: Super+Tab Task View, Ctrl+Super+arrows desktops)
hl.bind("SUPER + tab",          global("mission"))                       -- Super+Tab Mission Control
hl.bind("F3",                   global("mission"))
hl.bind("XF86LaunchA",          global("mission"))
hl.bind("F4",                   global("launchpad"))
hl.bind("XF86LaunchB",          global("launchpad"))
-- One Space per screen and windows overlap freely, like a Mac with a single desktop: no
-- number keys or swipes that hop between workspaces (Mission Control can still add Spaces).
hl.gesture({ fingers = 4, direction = "up",   action = function() hl.dispatch(global("mission")) end })
hl.gesture({ fingers = 4, direction = "down", action = function() hl.dispatch(global("appExpose")) end })
hl.gesture({ fingers = 4, direction = "pinch", action = function() hl.dispatch(global("launchpad")) end })

-- screenshots: Print selection, Super+Print whole screen, Super+Shift+S toolbar (like Windows)
hl.bind("Print",                    sh(orch .. "screenshot region"))
hl.bind("SUPER + Print",            sh(orch .. "screenshot screen"))
hl.bind("SUPER + SHIFT + S",        global("screenshotBar"))
hl.bind("CTRL + Print",             sh(orch .. "screenshot region --clipboard"))

-- media keys with the Tahoe HUD (16 steps, like a Mac)
local vol = "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ "
hl.bind("XF86AudioRaiseVolume",  sh(vol .. "6.25%+ && " .. orch .. "osd volume"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  sh(vol .. "6.25%- && " .. orch .. "osd volume"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",         sh("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle && " .. orch .. "osd volume"), { locked = true })
hl.bind("XF86AudioMicMute",      sh("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp",   sh("brightnessctl -q -c backlight set 6.25%+ && " .. orch .. "osd brightness"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", sh("brightnessctl -q -c backlight set 6.25%- -n 1 && " .. orch .. "osd brightness"), { locked = true, repeating = true })
hl.bind("XF86KbdBrightnessUp",   sh("brightnessctl -q -c leds -d '*kbd_backlight*' set 33%+"), { locked = true })
hl.bind("XF86KbdBrightnessDown", sh("brightnessctl -q -c leds -d '*kbd_backlight*' set 33%-"), { locked = true })
hl.bind("XF86AudioPlay",         sh("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause",        sh("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext",         sh("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev",         sh("playerctl previous"), { locked = true })

-- the way back to your own desktop (also in the Apple menu)
hl.bind("SUPER + CTRL + ALT + R", sh(BIN .. "rice switch --previous"))

------------------------------------------------------------------
-- HOST EXTRAS (your own binds/rules from host.lua)
------------------------------------------------------------------
if type(host.extra) == "function" then
    local ok, err = pcall(host.extra, { BIN = BIN, REPO = REPO, sh = sh })
    if not ok then hl.notification.create({ text = "orchard: host.extra: " .. tostring(err), duration = 8000, icon = "error" }) end
end
