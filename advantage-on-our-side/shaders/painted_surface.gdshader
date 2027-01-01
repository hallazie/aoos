shader_type spatial;
render_mode specular_disabled;

// 用世界坐标投影，保证相邻墙段和叠放的路面标线共享磨损位置。
instance uniform vec3 pigment = vec3(1.0);
instance uniform bool paving = false;
varying vec3 world_pos;
varying flat vec3 face;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    face = abs(MODEL_NORMAL_MATRIX * NORMAL);
}

float hash(vec2 p) {
    vec3 v = fract(p.xyx * vec3(.1031, .1030, .0973));
    v += dot(v, v.yzx + 33.33);
    return fract((v.x + v.y) * v.z);
}

float wash(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
               mix(hash(cell + vec2(0, 1)), hash(cell + 1.0), f.x), f.y);
}

void fragment() {
    vec2 p = face.y > .5 ? world_pos.xz : vec2(face.x > .5 ? world_pos.z : world_pos.x, world_pos.y);
    float footprint = max(fwidth(p.x), fwidth(p.y));
    float broad = wash(p * .72);
    float dab = wash(p * vec2(3.5, 6.0) + broad);
    float detail = 1.0 - smoothstep(.015, .095, footprint);
    float grain = mix(.5, wash(p * 24.0), detail);
    float patch = broad * .46 + dab * .39 + grain * .15;
    float tone = .95 + .08 * smoothstep(.37, .46, patch) + .055 * smoothstep(.59, .68, patch);
    tone -= .19 * smoothstep(.72, .81, grain * .68 + dab * .32) * detail;
    if (paving) {
        vec2 joint = abs(fract(p / 4.0 + .5) - .5) * 4.0;
        float seam = 1.0 - smoothstep(.003, .012 + footprint, min(joint.x, joint.y));
        tone -= seam * .23 * (.5 + dab) * (1.0 - smoothstep(.01, .14, footprint));
        tone += .075 * (hash(floor(p / 4.0)) - .5);
    } else {
        tone *= mix(.64, 1.0, smoothstep(-.04, .58, world_pos.y + .22 * (dab - .5)));
    }
    ALBEDO = pigment * tone;
    ROUGHNESS = 1.0;
}
