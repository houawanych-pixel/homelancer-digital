// v13.542 (owner: "the whole wall should just be this small section"): one panel piece cut from the owner's sheet,
// laid in world space. Walls: the panel runs along the wall, its yellow kick strip on the deck, a band every band_h.
// Floors / ceilings: the plate repeats across, seen from above / below.
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// v13.543 (owner: "a variety, but not a checkerboard"): other panels from his sheet now and then, picked at random
// per panel along the wall; the main panel stays on most of it
uniform sampler2D alt1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D alt2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D alt3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// v13.550 (owner's own wall and ceiling sheets): an atlas of panels; each panel along a wall (each tile on a ceiling)
// is one of them, picked at random, so the whole sheet shows up without a repeat pattern
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform int atlas_cols = 0;      // 0 = no atlas
uniform int atlas_rows = 1;
uniform int alts = 0;            // how many alt panels are set
uniform float alt_chance = 0.3;  // share of panels that are an alt
uniform int mode = 0;            // 0 wall, 1 floor, 2 ceiling
uniform bool use_uv = false;     // v13.548: wall reads the model's own UV (distance along the wall, height) / wall height
uniform float band_h = 34.0;     // wall: height of one panel band (world units)
uniform float aspect = 1.95;     // the piece's width / height
uniform float tile = 24.0;       // floor / ceiling: one piece's width in world units
uniform float deck_step = 170.0; // decks sit on multiples of this
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.6;
uniform float metal = 0.3;
uniform float self_lit = 0.14;   // v13.543 (owner: "the floor that's black ... in the dark sometimes"): never pitch black
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 uv;
	if (mode == 0) {
		// v13.548: along the wall's own direction at any angle (an angled or curved wall no longer flips axis and streaks)
		vec3 fn = normalize(cross(dFdx(wpos), dFdy(wpos)));   // the face's true normal (some built walls carry smoothed ones)
		vec2 nxz = fn.xz;
		float along = length(nxz) > 0.2 ? dot(wpos.xz, normalize(vec2(-nxz.y, nxz.x))) : wpos.x;
		float above = wpos.y - floor((wpos.y + 2.0) / deck_step) * deck_step;
		uv = vec2(along / (band_h * aspect), 1.0 - fract(above / band_h));
		if (use_uv) uv = vec2(UV.x / aspect, clamp(UV.y, 0.002, 0.998));
	} else {
		uv = vec2(wpos.x / (tile * aspect), wpos.z / tile);
	}
	vec3 c = texture(tex, uv).rgb;
	if (atlas_cols > 0) {
		vec2 cellid = floor(uv);
		float n = float(atlas_cols * atlas_rows);
		float h = fract(sin(dot(cellid, vec2(12.9898, 78.233)) + floor(wpos.y / deck_step) * 37.719) * 43758.5453);
		float pick = floor(h * n);
		vec2 cs = vec2(1.0 / float(atlas_cols), 1.0 / float(atlas_rows));
		vec2 org = vec2(mod(pick, float(atlas_cols)), floor(pick / float(atlas_cols))) * cs;
		vec2 f = clamp(fract(uv), 0.004, 0.996);
		c = textureGrad(atlas, org + f * cs, dFdx(uv) * cs, dFdy(uv) * cs).rgb;
	}
	if (mode == 0 && alts > 0 && atlas_cols == 0) {
		float col = floor(uv.x);
		vec3 fn2 = normalize(cross(dFdx(wpos), dFdy(wpos)));
		float face = use_uv ? 0.0 : floor(dot(wpos.xz, normalize(fn2.xz + vec2(0.0001))) / 7.0);
		float r = fract(sin(col * 12.9898 + face * 78.233 + floor(wpos.y / deck_step) * 37.719) * 43758.5453);
		if (r < alt_chance) {
			int pick = int(floor(r / alt_chance * float(alts)));
			vec2 uv2 = vec2(fract(uv.x), uv.y);
			if (pick == 0) c = texture(alt1, uv2).rgb;
			else if (pick == 1) c = texture(alt2, uv2).rgb;
			else c = texture(alt3, uv2).rgb;
		}
	}
	c *= tint.rgb;
	ALBEDO = c;
	EMISSION = c * self_lit;
	ROUGHNESS = rough;
	METALLIC = metal;
}
