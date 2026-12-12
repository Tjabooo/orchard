---@module 'hl'
-- orchard: macOS Tahoe for Hyprland (0.55+ Lua config).
--
-- Loaded by the rice hook (hook.lua) instead of your own hyprland.lua while orchard is the
-- active rice. Machine-specific bits (monitors, input devices, extra binds) live in
-- ~/.config/orchard/host.lua, so this file stays the same on every machine.
--
-- Keys follow the Mac:  SUPER = ⌘ Command,  ALT = ⌥ Option,  CTRL = ⌃ Control.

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
    kb_options   = "grp:ctrl_space_toggle",   -- ⌃Space switches input source, like macOS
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
            vibrancy          = 0.32,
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
hl.window_rule({ name = "mac-float", match = { class = ".*" }, float = true, center = true })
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
hl.layer_rule({ match = { namespace = "^hyprpicker$" },      no_anim = true })
hl.layer_rule({ match = { namespace = "^selection$" },       no_anim = true })

------------------------------------------------------------------
-- KEYS
------------------------------------------------------------------
local function global(name) return hl.dsp.global("orchard:" .. name) end
local function sh(cmd) return hl.dsp.exec_cmd(cmd) end

-- ⌘-shortcuts become the Ctrl shortcuts Linux apps expect. Terminals get Ctrl+Shift for
-- copy/paste so ⌘C copies instead of sending SIGINT (⌃C still interrupts, like Terminal.app).
local TERMINALS = { kitty = true, Alacritty = true, alacritty = true, foot = true, ["com.mitchellh.ghostty"] = true,
                    ["org.gnome.Console"] = true, ["org.kde.konsole"] = true, ["org.wezfurlong.wezterm"] = true, xterm = true }
local function is_terminal()
    local w = hl.get_active_window()
    return w ~= nil and TERMINALS[w.class] == true
end
local function send(mods, key)
    hl.dispatch(hl.dsp.send_shortcut({ mods = mods, key = key }))
end
local function cmd(key, term_mods, term_key)
    return function()
        if is_terminal() then
            if term_mods then send(term_mods, term_key or key) end
        else
            send("CTRL", key)
        end
    end
end

for _, k in ipairs({ "A", "Z", "X", "S", "O", "P", "N", "T", "R", "L", "B", "I", "U", "D", "K", "E", "G", "Y" }) do
    hl.bind("SUPER + " .. k, cmd(k, nil))
end
hl.bind("SUPER + C",            cmd("C", "CTRL SHIFT", "C"))            -- ⌘C copy
hl.bind("SUPER + V",            cmd("V", "CTRL SHIFT", "V"))            -- ⌘V paste
hl.bind("SUPER + F",            cmd("F", "CTRL SHIFT", "F"))            -- ⌘F find
hl.bind("SUPER + T",            cmd("T", "CTRL SHIFT", "T"))            -- ⌘T new tab
hl.bind("SUPER + N",            function()                               -- ⌘N new window
    if is_terminal() then hl.dispatch(hl.dsp.exec_cmd(BIN .. "orchard-term")) else send("CTRL", "N") end
end)
hl.bind("SUPER + SHIFT + Z",    function() send("CTRL SHIFT", "Z") end) -- ⌘⇧Z redo
hl.bind("SUPER + SHIFT + T",    function() send("CTRL SHIFT", "T") end) -- reopen closed tab
hl.bind("SUPER + SHIFT + N",    function() send("CTRL SHIFT", "N") end) -- new folder / private window
hl.bind("SUPER + SHIFT + P",    function() send("CTRL SHIFT", "P") end) -- command palette
hl.bind("SUPER + SHIFT + F",    function() send("CTRL SHIFT", "F") end)
hl.bind("SUPER + SHIFT + G",    function() send("CTRL SHIFT", "G") end)
hl.bind("SUPER + SHIFT + I",    function() send("CTRL SHIFT", "I") end) -- dev tools
hl.bind("SUPER + ALT + I",      function() send("CTRL SHIFT", "I") end)
hl.bind("SUPER + SHIFT + V",    function() send("CTRL SHIFT", "V") end)
hl.bind("SUPER + SHIFT + S",    function() send("CTRL SHIFT", "S") end) -- save as
hl.bind("SUPER + W",            cmd("W", "CTRL SHIFT", "W"))            -- ⌘W close tab/window
hl.bind("SUPER + SHIFT + W",    hl.dsp.window.close())                   -- ⇧⌘W close window
hl.bind("SUPER + comma",        function() send("CTRL", ",") end)        -- ⌘, settings
hl.bind("SUPER + equal",        cmd("=", "CTRL SHIFT", "="))             -- ⌘+ zoom in
hl.bind("SUPER + minus",        cmd("-", "CTRL SHIFT", "-"))             -- ⌘- zoom out
hl.bind("SUPER + 0",            cmd("0", "CTRL SHIFT", "BackSpace"))     -- ⌘0 actual size
hl.bind("SUPER + bracketleft",  function() send("ALT", "left") end)      -- ⌘[ back
hl.bind("SUPER + bracketright", function() send("ALT", "right") end)     -- ⌘] forward
hl.bind("SUPER + Return",       function() send("CTRL", "Return") end)
-- text navigation: ⌘←/→ line start/end, ⌘↑/↓ document start/end, ⌥←/→ by word, ⌘⌫ delete line
hl.bind("SUPER + left",         function() send("", "Home") end, { repeating = true })
hl.bind("SUPER + right",        function() send("", "End") end, { repeating = true })
hl.bind("SUPER + up",           function() send("CTRL", "Home") end)
hl.bind("SUPER + down",         function() send("CTRL", "End") end)
hl.bind("SUPER + SHIFT + left", function() send("SHIFT", "Home") end, { repeating = true })
hl.bind("SUPER + SHIFT + right",function() send("SHIFT", "End") end, { repeating = true })
hl.bind("SUPER + SHIFT + up",   function() send("CTRL SHIFT", "Home") end)
hl.bind("SUPER + SHIFT + down", function() send("CTRL SHIFT", "End") end)
hl.bind("ALT + left",           function() send("CTRL", "left") end, { repeating = true })
hl.bind("ALT + right",          function() send("CTRL", "right") end, { repeating = true })
hl.bind("ALT + SHIFT + left",   function() send("CTRL SHIFT", "left") end, { repeating = true })
hl.bind("ALT + SHIFT + right",  function() send("CTRL SHIFT", "right") end, { repeating = true })
hl.bind("ALT + BackSpace",      function() send("CTRL", "BackSpace") end, { repeating = true })
hl.bind("SUPER + BackSpace",    function()
    if is_terminal() then send("CTRL", "U") else send("SHIFT", "Home"); send("", "Delete") end
end)

-- apps & windows
hl.bind("SUPER + Q",            sh(orch .. "quit-app"))                  -- ⌘Q quit app
hl.bind("SUPER + H",            global("hideApp"))                       -- ⌘H hide
hl.bind("SUPER + ALT + H",      global("hideOthers"))                    -- ⌥⌘H hide others
hl.bind("SUPER + M",            global("minimize"))                      -- ⌘M minimise
hl.bind("SUPER + CTRL + F",     hl.dsp.window.fullscreen())              -- ⌃⌘F full screen
hl.bind("SUPER + ALT + F",      hl.dsp.window.fullscreen({ mode = "maximized" }))  -- zoom
hl.bind("SUPER + grave",        hl.dsp.window.cycle_next())              -- ⌘` next window
hl.bind("SUPER + tab",          global("switcherNext"))                  -- ⌘⇥ app switcher
hl.bind("SUPER + SHIFT + tab",  global("switcherPrev"))
hl.bind("SUPER + Super_L",      global("switcherCommit"), { release = true })
hl.bind("SUPER + escape",       global("switcherCancel"))
hl.bind("SUPER + ALT + escape", global("forceQuit"))                     -- ⌥⌘⎋ Force Quit
hl.bind("SUPER + CTRL + Q",     sh(orch .. "lock"))                      -- ⌃⌘Q lock
hl.bind("SUPER + SHIFT + Q",    global("logout"))                        -- ⇧⌘Q log out…
hl.bind("SUPER + ALT + D",      global("toggleDock"))                    -- ⌥⌘D dock hiding
hl.bind("SUPER + space",        global("spotlight"))                     -- ⌘Space Spotlight
hl.bind("SUPER + ALT + space",  sh("xdg-open " .. HOME))                 -- ⌥⌘Space Finder
hl.bind("SUPER + CTRL + space", global("emoji"))                         -- ⌃⌘Space emoji
hl.bind("SUPER + SHIFT + A",    global("launchpad"))
hl.bind("SUPER + mouse:272",    hl.dsp.window.drag(),   { mouse = true })  -- ⌘-drag moves
hl.bind("SUPER + mouse:273",    hl.dsp.window.resize(), { mouse = true })
hl.bind("ALT + SUPER + mouse:272", hl.dsp.window.resize(), { mouse = true })

-- window tiling (Sequoia/Tahoe: ⌃🌐 arrows; 🌐 isn't a Linux modifier, so ⌃⌥)
local function place(x, y, w, h) return sh(orch .. "place active " .. x .. " " .. y .. " " .. w .. " " .. h) end
hl.bind("CTRL + ALT + left",    place(0, 0, 0.5, 1))
hl.bind("CTRL + ALT + right",   place(0.5, 0, 0.5, 1))
hl.bind("CTRL + ALT + up",      place(0, 0, 1, 0.5))
hl.bind("CTRL + ALT + down",    place(0, 0.5, 1, 0.5))
hl.bind("CTRL + ALT + F",       place(0, 0, 1, 1))
hl.bind("CTRL + ALT + C",       place(0.15, 0.1, 0.7, 0.8))
hl.bind("CTRL + ALT + R",       place(-1, -1, -1, -1))

-- Spaces & Mission Control
hl.bind("CTRL + up",            global("mission"))                       -- ⌃↑ Mission Control
hl.bind("F3",                   global("mission"))
hl.bind("XF86LaunchA",          global("mission"))
hl.bind("F4",                   global("launchpad"))
hl.bind("XF86LaunchB",          global("launchpad"))
hl.bind("CTRL + down",          global("appExpose"))
hl.bind("CTRL + left",          hl.dsp.focus({ workspace = "m-1" }))     -- ⌃← previous Space
hl.bind("CTRL + right",         hl.dsp.focus({ workspace = "m+1" }))     -- ⌃→ next Space
for i = 1, 9 do
    hl.bind("CTRL + " .. i,     hl.dsp.focus({ workspace = i }))         -- ⌃1…9 Space N
    hl.bind("CTRL + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 4, direction = "up",   action = function() hl.dispatch(global("mission")) end })
hl.gesture({ fingers = 4, direction = "down", action = function() hl.dispatch(global("appExpose")) end })
hl.gesture({ fingers = 4, direction = "pinch", action = function() hl.dispatch(global("launchpad")) end })

-- screenshots: ⇧⌘3 screen, ⇧⌘4 selection, ⇧⌘5 toolbar; add ⌃ for the clipboard
hl.bind("SUPER + SHIFT + 3",        sh(orch .. "screenshot screen"))
hl.bind("SUPER + SHIFT + 4",        sh(orch .. "screenshot region"))
hl.bind("SUPER + SHIFT + 5",        global("screenshotBar"))
hl.bind("SUPER + CTRL + SHIFT + 3", sh(orch .. "screenshot screen --clipboard"))
hl.bind("SUPER + CTRL + SHIFT + 4", sh(orch .. "screenshot region --clipboard"))
hl.bind("Print",                    sh(orch .. "screenshot region"))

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
