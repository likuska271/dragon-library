shader_type spatial;
render_mode cull_disabled;
uniform vec3 cloth_color : source_color;
void vertex() {
 float leg = 1.0 - smoothstep(0.69,0.84,VERTEX.y);
 float band = smoothstep(0.87,1.0,VERTEX.y);
 float fit = mix(0.975,0.898,leg);
 float center = sign(VERTEX.x)*0.103*leg;
 VERTEX.x = mix(center+(VERTEX.x-center)*fit,VERTEX.x,band);
 VERTEX.z *= mix(fit,1.0,band);
}
void fragment() {
 ALBEDO = cloth_color;
 ROUGHNESS = 0.94;
}
