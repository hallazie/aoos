shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying vec4 profile;

void vertex() {
    profile = INSTANCE_CUSTOM;
}

// 每个四边形共用径向轮廓，烟雾边缘柔和，碎屑和血滴边缘清晰。
void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    if (profile.z > 0.0) {
        p += profile.z * (sin(p.yx * 9.0 + profile.w) + 0.45 * sin(p * 21.0 - profile.w));
    }
    float r = dot(p, p);
    float soft = pow(max(0.0, 1.0 - r), 2.0);
    ALBEDO = COLOR.rgb * (1.0 + profile.y * soft);
    ALPHA = COLOR.a * mix(soft, 1.0 - smoothstep(0.58, 1.0, r), profile.x);
}
