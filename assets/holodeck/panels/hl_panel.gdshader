// v13.542 (owner: "the whole wall should just be this small section"): one panel piece cut from the owner's sheet,
// laid in world space. Walls: the panel runs along the wall, its yellow kick strip on the deck, a band every band_h.
// Floors / ceilings: the plate repeats across, seen from above / below.
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int mode = 0;            // 0 wall, 1 floor, 2 ceiling
uniform float band_h = 34.0;     // wall: height of one panel band (world units)
uniform float aspect = 1.95;     // the piece's width / height
uniform float tile = 24.0;       // floor / ceiling: one piece's width in world units
uniform float deck_step = 170.0; // decks sit on multiples of this
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.6;
uniform float metal = 0.3;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 uv;
	if (mode == 0) {
		float along = abs(wnrm.x) > abs(wnrm.z) ? wpos.z : wpos.x;
		float above = wpos.y - floor((wpos.y + 2.0) / deck_step) * deck_step;
		uv = vec2(along / (band_h * aspect), 1.0 - fract(above / band_h));
	} else {
		uv = vec2(wpos.x / (tile * aspect), wpos.z / tile);
	}
	vec3 c = texture(tex, uv).rgb * tint.rgb;
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
}
