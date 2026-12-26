shader_type spatial;
render_mode cull_disabled;
varying float tint;
void vertex(){tint=fract(sin(dot(floor(MODEL_MATRIX[3].xz*.53),vec2(12.31,7.27)))*4123.);VERTEX.x+=.048*sin(TIME*1.9+MODEL_MATRIX[3].x)*max(0.,VERTEX.y);}
void fragment(){ALBEDO=COLOR.rgb*COLOR.rgb;if(COLOR.b>COLOR.g*1.1){
 vec3 hue=tint<.17?vec3(1.,.12,.21):tint<.35?vec3(1.,.55,.03):tint<.5?vec3(.69,.2,.9):tint<.7?vec3(1.,.85,.69):tint<.84?vec3(.98,.22,.53):vec3(.1,.45,1.);
 ALBEDO=hue*COLOR.b*COLOR.b;}
 EMISSION=ALBEDO*(.22+.58*COLOR.b);ROUGHNESS=.42;}
