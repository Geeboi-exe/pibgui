extern vec2 resolution;
extern number time;

#define WARP 0.3
#define SCANLINE_SIZE 4.0
#define SCANLINE_STRENGTH 0.3
#define SCANLINE_SPEED 5
#define VIGNETTE_STRENGTH 0.4


vec2 warp(vec2 uv) {
    vec2 delta = uv - 0.5;
    float r2 = dot(delta, delta);
    return uv + delta * r2 * WARP;
}

vec4 effect(vec4 color, Image tex, vec2 texCoords, vec2 screenCoords) {
    vec2 uv = warp(texCoords);

    // discard pixels outside the warped screen edge
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0)
        return vec4(0.0, 0.0, 0.0, 1.0);

    vec4 pixel = Texel(tex, uv);

    // scanlines: dark bands every 2 pixels
    float scanline = sin(uv.y * (resolution.y / SCANLINE_SIZE) * 3.14159 + time * SCANLINE_SPEED) * 0.5 + 0.5;
    scanline = 1.0 - SCANLINE_STRENGTH * (1.0 - scanline);
    pixel.rgb *= scanline;

    // vignette: darken toward edges
    vec2 vigCoord = uv - 0.5;
    float vignette = 1.0 - dot(vigCoord, vigCoord) * VIGNETTE_STRENGTH * 4.0;
    pixel.rgb *= clamp(vignette, 0.0, 1.0);

    return pixel * color;
}