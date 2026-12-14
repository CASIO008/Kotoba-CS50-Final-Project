local State = {
    current = nil,
}

function State.switch(nextState, ...)
    if State.current and State.current.leave then
        State.current:leave()
    end
    State.current = nextState
    if nextState and nextState.enter then
        nextState:enter(...)
    end
end

function State.update(dt)
    if State.current and State.current.update then
        State.current:update(dt)
    end
end

function State.draw()
    if State.current and State.current.draw then
        State.current:draw()
    end
end

function State.mousepressed(x, y, button)
    if State.current and State.current.mousepressed then
        State.current:mousepressed(x, y, button)
    end
end

function State.mousemoved(x, y, dx, dy)
    if State.current and State.current.mousemoved then
        State.current:mousemoved(x, y, dx, dy)
    end
end

function State.mousereleased(x, y, button)
    if State.current and State.current.mousereleased then
        State.current:mousereleased(x, y, button)
    end
end

function State.wheelmoved(dx, dy)
    if State.current and State.current.wheelmoved then
        State.current:wheelmoved(dx, dy)
    end
end

function State.keypressed(key, scancode, isrepeat)
    if State.current and State.current.keypressed then
        State.current:keypressed(key, scancode, isrepeat)
    end
end

function State.textinput(text)
    if State.current and State.current.textinput then
        State.current:textinput(text)
    end
end

function State.textediting(text, start, length)
    if State.current and State.current.textediting then
        State.current:textediting(text, start, length)
    end
end

function State.resize(width, height)
    if State.current and State.current.resize then
        State.current:resize(width, height)
    end
end

return State
