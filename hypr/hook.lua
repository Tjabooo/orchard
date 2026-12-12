-- rice switcher hook. Your hyprland.lua runs this first:
--   do local h = loadfile(... "/rice/hook.lua"); if h and h() then return end end
-- It returns true when another rice is active and its Hyprland config loaded fine, so the
-- rest of your own config is skipped. Any error falls back to your config.
local HOME  = os.getenv("HOME")
local state = (os.getenv("XDG_STATE_HOME") or (HOME .. "/.local/state")) .. "/rice/active"
local data  = (os.getenv("XDG_DATA_HOME") or (HOME .. "/.local/share")) .. "/rice/"

-- orchard's compositor plugins (title bars) stay loaded across reloads: drop them whenever
-- orchard isn't the active rice, so your own desktop never gets Mac title bars
local function unload_orchard_plugins()
    local dir = (os.getenv("XDG_DATA_HOME") or (HOME .. "/.local/share")) .. "/orchard/plugins/"
    for _, p in ipairs(hl.get_loaded_plugins and hl.get_loaded_plugins() or {}) do
        if p.name == "hyprbars" or p.name == "orchard-snap" then hl.exec_cmd("hyprctl plugin unload " .. dir .. p.name .. ".so") end
    end
end

local f = io.open(state)
if not f then unload_orchard_plugins() return false end
local name = f:read("l")
f:close()
if not name or name == "" or name == "default" then unload_orchard_plugins() return false end
if name ~= "orchard" then unload_orchard_plugins() end

local rf = io.open(data .. name .. ".rice")
if not rf then return false end
local hypr
for line in rf:lines() do
    local v = line:match("^hypr=(.*)$")
    if v then hypr = v end
end
rf:close()
if not hypr then return false end

local ok, err = pcall(dofile, hypr)
if not ok then
    pcall(hl.notification.create, { text = "rice " .. name .. " failed, loading your own config: " .. tostring(err), duration = 15000, icon = "error" })
    return false
end
return true
