shader_type spatial;
render_mode specular_disabled;

uniform bool medic = false;

void fragment() {
    // 两队模型都以 sRGB 顶点色保存制服、护具和臂章。
    vec3 base = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + .055) / 1.055, vec3(2.4)), step(vec3(.04045), COLOR.rgb));
    // 仅替换蓝灰色制服，保留肤色、黑色装备与原有明暗层次。
    if (medic && base.b > base.r * 1.12) {
        base = vec3(.16, 1.0, .65) * min(.72, base.b * 2.4 + .045);
    }
    float value = dot(base, vec3(.213, .715, .072));
    ALBEDO = max(mix(vec3(value), base, 1.23), vec3(0.0));
    float chroma = max(base.r, max(base.g, base.b)) - min(base.r, min(base.g, base.b));
    // 背光时提亮彩色装备，保留深色头盔和靴子的明度差。
    EMISSION = ALBEDO * (vec3(.46, .51, .59) + .62 * smoothstep(.02, .18, chroma));
}

void light() {
    float angle = dot(NORMAL, LIGHT);
    float band = .46 * smoothstep(-.15, -.06, angle) + .54 * smoothstep(.52, .59, angle);
    DIFFUSE_LIGHT += band * LIGHT_COLOR * ATTENUATION / PI;
    float rim = smoothstep(.66, .87, 1.0 - max(dot(NORMAL, VIEW), 0.0));
    SPECULAR_LIGHT += rim * smoothstep(-.12, .4, angle) * LIGHT_COLOR * ATTENUATION * .085;
}
