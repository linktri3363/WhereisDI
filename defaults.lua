local defaults = {
    send = true,
    show = false,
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
