shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float elapsed = 0.0;
uniform float dry_seconds;
uniform vec3 fresh : source_color = vec3(0.78, 0.252, 0.264);
uniform vec3 dried : source_color = vec3(0.27, 0.018, 0.032);
varying flat mat4 view_to_stain;
varying flat vec3 pigment;
varying flat float phase;
varying flat float spread;
varying flat vec2 drip;

void vertex() {
    view_to_stain = inverse(MODELVIEW_MATRIX);
    float age = elapsed - INSTANCE_CUSTOM.x;
    pigment = mix(fresh, dried, smoothstep(0.0, dry_seconds, age));
    phase = INSTANCE_CUSTOM.y * 2.4;
    spread = mix(0.32, 1.0, smoothstep(0.0, 0.09, age));
    drip = INSTANCE_CUSTOM.zw * smoothstep(0.08, 1.9, age) * (0.51 + 0.29 * sin(phase));
}

void fragment() {
    float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
    vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, depth));
    vec4 local = view_to_stain * (INV_PROJECTION_MATRIX * vec4(ndc, 1.0));
    vec3 pos = local.xyz * (2.0 / local.w);
    vec3 face = cross(dFdx(pos), dFdy(pos));
    if (any(greaterThan(abs(pos), vec3(1.0))) || abs(face.z) < 0.23 * length(face)) { discard; }

    // 随入射方向拉伸的主斑，边缘伸出不等长的液舌。
    vec2 p = pos.xy / spread;
    vec2 q = p + 0.045 * sin(p.yx * 24.0 + phase) + 0.022 * sin(p * 51.0 - phase);
    float a = atan(q.y, q.x + 0.00001);
    float rays = max(0.0, sin(7.0 * a + phase) + 0.5 * sin(13.0 * a - phase));
    float force = 0.5 + 0.5 * sin(phase * 3.7);
    float radius = 0.30 + 0.075 * sin(3.0 * a + phase) + 0.055 * sin(5.0 * a)
                 + (0.06 + 0.12 * force) * rays * rays + 0.13 * cos(a);
    float d = length(q) - radius;

    // 分离的小飞点与向下流动的尾迹。
    vec2 grid = p * 4.0;
    vec2 cell = floor(grid);
    vec3 noise = fract(sin(dot(cell, vec2(17.1, 97.7)) + phase + vec3(0.3, 1.7, 5.2)) * 4375.3);
    float spot = length(fract(grid) - (0.25 + 0.5 * noise.xy)) - noise.z * (0.13 + 0.18 * noise.x);
    if (length(p) < 0.96 && noise.z > 0.87 - 0.28 * force - 0.13 * p.x) { d = min(d, spot * 0.25); }
    float t = clamp(dot(p, drip) / max(dot(drip, drip), 0.001), 0.0, 1.0);
    d = min(d, length(p - drip * t) - (0.047 + 0.024 * sin(phase + t * 6.0)));
    d = min(d, length(p - drip) - 0.081);
    ALBEDO = pigment * (0.78 + 0.22 * force + 0.16 * smoothstep(-0.15, 0.0, d));
    ALPHA = 1.0 - smoothstep(-0.026, 0.026, d);
}
