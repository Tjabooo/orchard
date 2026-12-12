#version 440
// macOS genie: the window bends into a funnel towards the Dock and slides down it.
// Item geometry = the window; (tx, ty) = Dock target relative to it, tw = target width.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 coord;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float tx;
    float ty;
    float tw;
    float ww;
    float wh;
};
void main() {
    coord = qt_MultiTexCoord0;
    float u = qt_MultiTexCoord0.x, v = qt_MultiTexCoord0.y;
    // phase 1 (0 → 0.4): the sides bend towards the target; phase 2 (0.25 → 1): rows slide down
    float bend = smoothstep(0.0, 0.4, progress);
    float slide = smoothstep(0.0, 1.0, clamp((progress - 0.25) / 0.75 * 1.35 - (1.0 - v) * 0.35, 0.0, 1.0));
    float y = mix(v * wh, ty, slide);
    float k = bend * smoothstep(0.0, 1.0, clamp(y / max(ty, 1.0), 0.0, 1.0));
    float left = mix(0.0, tx - tw * 0.5, k);
    float right = mix(ww, tx + tw * 0.5, k);
    gl_Position = qt_Matrix * vec4(mix(left, right, u), y, 0.0, 1.0);
}
