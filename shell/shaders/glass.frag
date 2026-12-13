#version 440
// Liquid Glass rim: drawn over a panel's tint (Hyprland already blurs what is behind it).
// Specular edge lit from the top left plus its opposite corner, a brighter lens band along the
// edge where the glass would bend light, a faint sheen and the dark outer hairline. No texture
// reads and nothing animates, so it costs one cheap pass whenever the panel redraws anyway.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float w;         // item size in px
    float h;
    float radius;    // corner radius in px
    float dark;      // 1 = dark appearance
    float strength;  // 0..1 overall intensity
    float band;      // width of the lens band in px
};

void main() {
    vec2 half_ = vec2(w, h) * 0.5;
    vec2 p = qt_TexCoord0 * vec2(w, h) - half_;
    float r = min(radius, min(half_.x, half_.y));

    // signed distance to the rounded rectangle (negative inside) and the outward edge normal
    vec2 q = abs(p) - (half_ - r);
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    vec2 n = (q.x > 0.0 && q.y > 0.0) ? normalize(q) : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
    n *= sign(p + 1e-4);

    float inside = -d;                                   // px from the edge, inward
    float cover = clamp(inside + 0.5, 0.0, 1.0);         // anti-aliased shape
    if (cover <= 0.0) { fragColor = vec4(0.0); return; }

    // light from the top left; Liquid Glass also catches it on the opposite side
    float facing = dot(n, normalize(vec2(-0.6, -1.0)));
    float spec = pow(max(facing, 0.0), 2.0) + 0.55 * pow(max(-facing, 0.0), 3.0);

    // outer hairline (0..1 px), specular rim (1..2.2 px), lens band, sheen
    float hair = 1.0 - smoothstep(0.6, 1.3, inside);
    float rim  = (1.0 - smoothstep(1.2, 2.6, inside)) * smoothstep(0.4, 1.2, inside);
    float lens = 1.0 - smoothstep(0.0, band, inside);
    lens *= lens;
    float sheen = 1.0 - smoothstep(0.0, 0.55, qt_TexCoord0.y);

    float rimA  = mix(0.55, 0.85, 1.0 - dark) * (0.25 + 0.75 * spec);
    float lensA = mix(0.07, 0.12, 1.0 - dark) * (0.45 + 0.55 * spec);
    float sheenA = mix(0.035, 0.07, 1.0 - dark);
    float hairA = mix(0.45, 0.10, 1.0 - dark);

    // white light over the tint, black hairline at the very edge
    float white = clamp(rim * rimA + lens * lensA + sheen * sheenA, 0.0, 1.0) * strength;
    float black = hair * hairA * (1.0 - rim) * strength;
    float a = clamp(white + black, 0.0, 1.0);
    vec3 rgb = vec3(white);                              // premultiplied: black adds alpha only
    fragColor = vec4(rgb, a) * cover * qt_Opacity;
}
