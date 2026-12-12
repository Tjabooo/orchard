#version 440
layout(location = 0) in vec2 coord;
layout(location = 0) out vec4 fragColor;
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
layout(binding = 1) uniform sampler2D source;
void main() {
    fragColor = texture(source, coord) * qt_Opacity * (1.0 - smoothstep(0.85, 1.0, progress));
}
