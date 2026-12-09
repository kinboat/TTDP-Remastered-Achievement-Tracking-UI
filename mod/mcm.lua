if mcm_registry and mcm_registry.register then
    mcm_registry.register({
        id = "achievement_ui_tracker",
        title = "Achievement UI Tracker",
        subtitle = "In-mission loot, playthrough progress, and achievement eligibility overlay",
        items = {
            { type = "header", label = "Keybinds (user.bnd)" },
            {
                type = "bind",
                filter = "kbm",
                label = "Toggle Tracker (KBM)",
                command = "set aut_toggle 1",
                desc = "Keyboard/mouse hotkey to show or hide the overlay (replaces default F10 when bound; clear to fall back to F10)."
            },
            {
                type = "bind",
                filter = "gamepad",
                label = "Toggle Tracker (Gamepad)",
                command = "set aut_toggle 1",
                desc = "Gamepad button to show or hide the Achievement UI Tracker overlay."
            }
        }
    })
end
