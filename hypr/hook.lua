-- rice switcher hook. Your hyprland.lua runs this first:
--   do local h = loadfile(... "/rice/hook.lua"); if h and h() then return end end
-- It returns true when another rice is active and its Hyprland config loaded fine, so the
-- rest of your own config is skipped. Any error falls back to your config.
local HOME  = os.getenv("HOME")
local state = (os.getenv("XDG_STATE_HOME") or (HOME .. "/.local/state")) .. "/rice/active"
local data  = (os.getenv("XDG_DATA_HOME") or (HOME .. "/.local/share")) .. "/rice/"

local f = io.open(state)
if not f then return false end
local name = f:read("l")
f:close()
if not name or name == "" or name == "default" then return false end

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
