-- orchard host settings: everything machine-specific. Copied to ~/.config/orchard/host.lua
-- by install.sh; that copy is yours (orchard never overwrites it).
return {
    -- hl.monitor() specs (see `hyprctl monitors`); "" = any other screen
    monitors = {
        { output = "", mode = "preferred", position = "auto", scale = "auto" },
    },

    -- merged into hl.config({ input = … }); touchpad = { … } merges too
    input = {
        kb_layout  = "us",
        kb_options = "grp:win_space_toggle",   -- Super+Space switches layout
        -- sensitivity = 0,
        -- touchpad = { natural_scroll = false },
    },

    -- hl.device() specs
    devices = {
        -- { name = "my-mouse", sensitivity = -0.3 },
    },

    -- extra environment
    env = {},

    cursor_size = 24,
    -- Liquid Glass (hyprglass) blur strength, 1 = default; lower = clearer glass
    -- glass_blur = 1,

    -- class regex of apps that draw their own window buttons (no Mac title bar for them)
    -- no_title_bar = "^(myapp|otherapp)$",

    -- lock at login (when your display manager / tty logs in without a password)
    lock_on_start = false,

    -- your own binds and rules on top of orchard's
    extra = function(o)
        -- hl.bind("SUPER + SHIFT + B", o.sh("firefox"))
    end,
}
