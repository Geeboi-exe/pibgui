local vector2 = require("libs.vector2")
local config  = require("conf")

local actors = {}
local images = {}
local timers = {}

local window = {translateX = 40, translateY = 40, scale = 2, width = 1920, height = 1080}
local canvas = nil
local shader = nil

local idleTime = 0
local currentExpression = "default"

local canBlink = true
local canIdle = true


local sillySound = love.audio.newSource("assets/squish.mp3", "static")

-- easing

local function easeOutQuad(t)
    return 1 - (1 - t) * (1 - t)
end

local function easeOutBack(t)
    local c1 = 1.70158
    local c3 = c1 + 1
    return 1 + c3 * (t - 1)^3 + c1 * (t - 1)^2
end

local function easeInQuad(t)
    return t * t
end

local function easeOutElastic(t)
    if t == 0 or t == 1 then return t end
    local c4 = (2 * math.pi) / 3
    return 2^(-10 * t) * math.sin((t * 10 - 0.75) * c4) + 1
end

local function easeInOutQuad(t)
    if t < 0.5 then return 2 * t * t end
    return 1 - (-2 * t + 2)^2 / 2
end

-- timers

local function wait(delay, callback)
    table.insert(timers, {remaining = delay, callback = callback})
end

local function updateTimers(dt)
    for i = #timers, 1, -1 do
        local t = timers[i]
        t.remaining = t.remaining - dt
        if t.remaining <= 0 then
            t.callback()
            table.remove(timers, i)
        end
    end
end

-- images

local function loadImage(path)
    if not images[path] then
        images[path] = love.graphics.newImage(path)
    end
    return images[path]
end

-- coordinate helpers

local function getPixelValuesFromScale(ScalePos)
    return ScalePos.x * window.width, ScalePos.y * window.height
end

local function canvasToScreen(cx, cy)
    return cx * window.scale + window.translateX,
           cy * window.scale + window.translateY
end

-- actors
local function createActor(Name, ImagePath, Position, Size, Rotation, AnchorPoint, Crop)
    if not Name or not ImagePath or type(ImagePath) ~= "string" then return end

    actors[Name] = {
        ["CurrentImage"]  = ImagePath,
        ["CurrentOffset"] = vector2.new(0, 0),
        ["Image"]         = loadImage(ImagePath),
        ["Position"]      = Position    or vector2.new(0.5, 0.5),
        ["Offset"]        = vector2.new(0, 0),
        ["OffsetX"]       = 0,
        ["OffsetY"]       = 0,
        ["AnchorPoint"]   = AnchorPoint or vector2.new(0.5, 0.5),
        ["Rotation"]      = Rotation    or 0,
        ["Size"]          = Size        or vector2.new(0.1, 0.1),
        ["Crop"]          = Crop        or false,
        ["Squeeze"]       = 1,
        ["Tween"]         = nil,
    }

    return actors[Name]
end

local function setActorImage(actor, ImagePath)
    if type(actor) == "string" then actor = actors[actor] end
    if not actor or not ImagePath or type(ImagePath) ~= "string" then return end
    actor.Image = loadImage(ImagePath)
end

local function tweenActor(actor, duration, easingFn, properties, onComplete)
    local bindings = {}
    for key, endValue in pairs(properties) do
        table.insert(bindings, {
            key        = key,
            startValue = actor[key],
            endValue   = endValue,
        })
    end

    actor.Tween = {
        elapsed    = 0,
        duration   = duration,
        easingFn   = easingFn,
        bindings   = bindings,
        onComplete = onComplete,
    }
end

local function setExpression(expressionName)
    local expression = config.expressions[expressionName]
    if not expression then
        print("setExpression: unknown expression \"" .. tostring(expressionName) .. "\"")
        return
    end

    currentExpression = expressionName

    canBlink = currentExpression == "default"
    canIdle = currentExpression == "default"

    for actorName, data in pairs(expression) do
        local actor = actors[actorName]
        if not actor then goto continue end

        local changing = actor.CurrentImage ~= data.image

        if changing then
            tweenActor(actor, 0.1, easeInQuad, {Squeeze = 0.6}, function()
                if data.image  then setActorImage(actor, data.image) end
                if data.offset then actor.Offset = data.offset end
                actor.CurrentImage  = data.image
                actor.CurrentOffset = data.offset

                tweenActor(actor, 0.6, easeOutElastic, {Squeeze = 1}, nil)
            end)
        else
            tweenActor(actor, 0.1, easeInQuad, {Squeeze = 0.8}, function()
                if data.offset then actor.Offset = data.offset end
                actor.CurrentOffset = data.offset

                tweenActor(actor, 0.6, easeOutElastic, {Squeeze = 1}, nil)
            end)
        end

        ::continue::
    end
end

-- idle animations

local function doBlink()
    local blinkDelay = love.math.random(3, 7)

    if not canBlink then
        wait(blinkDelay, doBlink)
        return
    end

    for _, name in ipairs({"eye_left", "eye_right"}) do
        local actor = actors[name]
        if not actor then goto continue end

        tweenActor(actor, 0.15, easeInQuad, {Squeeze = 0.9}, function()
            setActorImage(actor, "assets/eye_closed.png")

        love.audio.play(sillySound)

            tweenActor(actor, 0.07, easeOutBack, {Squeeze = 1}, function()
                tweenActor(actor, 0.07, easeInQuad, {Squeeze = 0.9}, function()
                    setActorImage(actor, actor.CurrentImage)

                    tweenActor(actor, 0.3, easeOutBack, {Squeeze = 1}, function()
                    end)
                end)
            end)
        end)

        ::continue::
    end

    wait(blinkDelay, doBlink)
end

local function doLook()
    local lookDelay = love.math.random(30, 60)

    if not canIdle then
        wait(lookDelay, doLook)
        return
    end

    canBlink = false

    -- pick a random look direction, small offset in scale space
    local lookX = love.math.random(-8, 8) * 0.003
    local lookY = love.math.random(-4, 4) * 0.003

    local lookTime = love.math.random(1, 3)

    for _, name in ipairs({"eye_left", "eye_right"}) do
        local actor = actors[name]
        if not actor then goto continue end

        -- glance toward target
        tweenActor(actor, 0.35, easeOutQuad, {OffsetX = lookX, OffsetY = lookY}, function()

            -- hold for a beat, then return
            wait(lookTime, function()
                tweenActor(actor, 0.5, easeInOutQuad, {OffsetX = 0, OffsetY = 0}, function()
                    canBlink = currentExpression == "default"
                end)
            end)
        end)

        ::continue::
    end

    wait(lookDelay, doLook)
end

local function updateActors(dt)
    for _, actor in pairs(actors) do
        local tween = actor.Tween
        if not tween then goto continue end

        tween.elapsed = tween.elapsed + dt
        local time = math.min(tween.elapsed / tween.duration, 1)

        for _, binding in ipairs(tween.bindings) do
            actor[binding.key] = binding.startValue + (binding.endValue - binding.startValue) * tween.easingFn(time)
        end

        if time >= 1 then
            local callback = tween.onComplete
            actor.Tween = nil
            if callback then callback() end
        end

        ::continue::
    end
end

local function drawActor(actor)
    local baseX, baseY = getPixelValuesFromScale(actor.Position)

    local lookAnchor = actors["eye_left"]
    local lookNudgeX = lookAnchor and lookAnchor.OffsetX * 0.3 or 0
    local lookNudgeY = lookAnchor and lookAnchor.OffsetY * 0.3 or 0

    local totalOffset = vector2.new(
        actor.Offset.x + actor.OffsetX + lookNudgeX,
        actor.Offset.y + actor.OffsetY + lookNudgeY
    )
    local offX, offY = getPixelValuesFromScale(totalOffset)

    -- idle sway: gentle sine on Y, slight cosine on X
    local swayX = math.cos(idleTime * 0.6) * 6
    local swayY = math.sin(idleTime * 0.9) * 8

    local X = baseX + offX + swayX
    local Y = baseY + offY + swayY

    local imageWidth  = actor.Image:getWidth()
    local imageHeight = actor.Image:getHeight()

    local targetWidth  = actor.Size.x * window.width
    local targetHeight = actor.Size.y * window.height

    local sx = targetWidth  / imageWidth
    local sy = targetHeight / imageHeight

    local flipX = sx < 0 and -1 or 1
    local flipY = sy < 0 and -1 or 1

    local scale
    if actor.Crop then
        scale = math.max(math.abs(sx), math.abs(sy))
    else
        scale = math.min(math.abs(sx), math.abs(sy))
    end

    local squeeze = actor.Squeeze or 1
    local fx = scale * flipX * squeeze
    local fy = scale * flipY * (1 / squeeze)

    local ox = imageWidth  * actor.AnchorPoint.x
    local oy = imageHeight * actor.AnchorPoint.y

    if actor.Crop then
        local bx = X - math.abs(targetWidth)  * actor.AnchorPoint.x
        local by = Y - math.abs(targetHeight) * actor.AnchorPoint.y
        local scx, scy = canvasToScreen(bx, by)
        local sw = math.abs(targetWidth)  * window.scale
        local sh = math.abs(targetHeight) * window.scale
        love.graphics.setScissor(scx, scy, sw, sh)
    end

    love.graphics.draw(actor.Image, X, Y, actor.Rotation, fx, fy, ox, oy)

    if actor.Crop then
        love.graphics.setScissor()
    end
end

-- window

local function resizeWindow(newWidth, newHeight)
    local w1, h1 = window.width, window.height
    local scale  = math.min(newWidth/w1, newHeight/h1)
    window.translateX = (newWidth  - w1 * scale) / 2
    window.translateY = (newHeight - h1 * scale) / 2
    window.scale = scale
end

function love.resize(w, h)
    resizeWindow(w, h)
end

function love.load()
    canvas = love.graphics.newCanvas(window.width, window.height)
    shader = love.graphics.newShader("crt.glsl")

    local width, height = love.graphics.getDimensions()
    love.window.setMode(width, height, {resizable = true, borderless = false})
    resizeWindow(width, height)

    createActor("eye_left",  "assets/eye_open.png",    vector2.new(0.2, 0.55), vector2.new(0.7,  0.7)) -- 0.275, 0.45
    createActor("eye_right", "assets/eye_open.png",    vector2.new(0.8, 0.55), vector2.new(-0.7, 0.7)) -- 0.725, 0.45
    --createActor("mouth",     "assets/mouth_small.png", vector2.new(0.5,   0.7),  vector2.new(0.5,  0.5))

    -- kick off idle loops
    wait(love.math.random(2, 5), doBlink)
    wait(love.math.random(10, 35), doLook)

    --[[
    wait(10, function()
        setExpression("squint")

        wait(10, function()
            setExpression("default")
        end)

    end)
    ]]
end

function love.update(dt)
    idleTime = idleTime + dt
    updateTimers(dt)
    updateActors(dt)
end

function love.draw()
    love.graphics.setCanvas(canvas)
    love.graphics.clear()
    love.graphics.origin()  -- no translate/scale here, draw in raw 1920x1080 space
    for _, actor in pairs(actors) do
        drawActor(actor)
    end

    love.graphics.setCanvas()
    love.graphics.origin()
    love.graphics.setShader(shader)
    shader:send("resolution", {window.width * window.scale, window.height * window.scale})
    shader:send("time", idleTime)
    love.graphics.draw(canvas, window.translateX, window.translateY, 0, window.scale, window.scale)
    love.graphics.setShader()
end