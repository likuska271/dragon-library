shader_type spatial;
render_mode cull_disabled;
void vertex(){VERTEX.x+=.048*sin(TIME*1.9+MODEL_MATRIX[3].x)*max(0.,VERTEX.y);}
void fragment(){ALBEDO=COLOR.rgb*COLOR.rgb;EMISSION=ALBEDO*(.22+.58*COLOR.b);ROUGHNESS=.42;}
