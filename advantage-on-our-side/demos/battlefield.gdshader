shader_type spatial;
uniform vec4 ground_color : source_color = vec4(.2,.278,.31,1.);
uniform vec4 grid_color : source_color = vec4(.255,.33,.36,1.);
uniform vec2 front;
uniform vec2 midpoint;
uniform vec2 field_size;
varying vec3 local_pos;
void vertex() {
    local_pos = VERTEX;
}
void fragment() {
    vec2 p = local_pos.xz;
    vec2 grid = abs(fract(p+0.5)-0.5);
    float aa = max(0.001, fwidth(p.x)+fwidth(p.y));
    float line = 1.0-smoothstep(0.0,0.012+aa*.3,min(grid.x,grid.y));
    ALBEDO = mix(ground_color.rgb, grid_color.rgb,line);
    float dist = dot(p-midpoint,front);
    float along = dot(p-midpoint,vec2(-front.y,front.x));
    if (local_pos.y > .239) {
        if (abs(dist)<.034 && abs(fract(along*2.0)-.5)<.28) {
            ALBEDO=vec3(.83,.75,.50);
        }
        vec2 edge = field_size*.5-abs(p);
        if (min(edge.x,edge.y)<.065) {
            ALBEDO=dist<0.0 ? vec3(.49,.68,.20) : vec3(1.,.19,.12);
        }
    }
}
