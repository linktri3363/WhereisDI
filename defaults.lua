local defaults = {
    send = true,
    -- popup: show for a short time when the DI location changes (default)
    -- always: stay on screen; off: never show
    display = 'popup',
    popup_seconds = 30,
    -- Only check for DI updates in towns (each check briefly pauses the game)
    town_only = true,
    -- Show the Dynamis Divergence schedule (whereisdyna.dtrm.uk) under the DI location
    dyna = true,
    hud = {
        font = 'Grammara',
        size = 8,
        pos = {
            x = math.floor(windower.get_windower_settings().ui_x_res / 4),
            y = math.floor(windower.get_windower_settings().ui_y_res / 2 - 36),
        },
        moved_from_old_box = false,
    },
}
return defaults
