local vector2 = require("libs.vector2")

local config = {}

config.expressions = {
    ["default"] = {
        eye_left = {image = "assets/eye_open.png", offset = vector2.new(0, 0)},
        eye_right = {image = "assets/eye_open.png", offset = vector2.new(0, 0)},
        mouth = {image = "assets/mouth_small.png", offset = vector2.new(0, 0)},
    },
    ["squint"] = {
        eye_left = {image = "assets/eye_squint.png", offset = vector2.new(0, 0.02)},
        eye_right = {image = "assets/eye_squint.png", offset = vector2.new(0, 0.02)},
        mouth = {image = "assets/mouth_small.png", offset = vector2.new(0, 0)},
    },
}

return config