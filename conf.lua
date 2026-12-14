function love.conf(t)
    t.identity = "kotoba-garden"
    t.version = "11.5"
    t.console = false

    t.window.title = "Kotoba Garden"
    t.window.width = 960
    t.window.height = 540
    t.window.minwidth = 800
    t.window.minheight = 450
    t.window.resizable = true
    t.window.vsync = 1
    t.window.msaa = 4
    t.window.highdpi = true
    t.window.fullscreen = false

    t.modules.joystick = false
    t.modules.physics = false
    t.modules.video = false
end
