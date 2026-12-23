extends Control
## Full-screen transition overlay: fades, captions, the jump-gate warp tunnel, and the atmosphere pass
## (clouds rushing past + heat glow). Everything is 2D drawing: no particles, no extra 3D.

var fade := 0.0 # 0 clear .. 1 black
var fade_color := Color(0, 0, 0)
var warp := 0.0 # 0..1 streak intensity
var warp_color := Color(0.4, 0.8, 1.0)
var caption := ""
var sub := ""
var _load_caption := ""
var _load_tex: Texture2D
var _load_prev: Texture2D
var _load_since := -100.0
var _load_bag: Array = []
var t := 0.0
var font: Font = ThemeDB.fallback_font
var streaks: Array = []
var clouds := 0.0 # 0..1 flying through cloud (white-out at 1)
var heat := 0.0   # 0..1 entry heating glow around the nose
var cloud_tint := Color(0.92, 0.94, 0.97)
var puffs: Array = []
var _puff_tex: ImageTexture
var blur := 0.0   # Job K: 0..1 screen blur during the jump tunnel
var flash := 0.0  # Job K: 0..1 white flash as the ship is launched out of the tunnel
var _blur_rect: ColorRect
# Job AB (v1.4x): one warp effect drawn three ways (numbers in the Job AB config block)
var skin := "tunnel"   # tunnel (jump gate) | cloud (warp gate) | rift (rift gate)
var pace := 0.0        # 0..1: slow .. full speed
var travel := 0.0      # layers passed so far
var spin := 0.0        # turns so far
var jumping := false   # a gate jump is on (the surface tile change reuses plain streaks)
var booms := 0         # layers that made a boom (tests)
var tints: Array = []  # one colour per rift layer, taken from the sky pictures
var _warp_rect: ColorRect
var warp_tex_on := false     # v1.9z: the warp gate tunnel wears the owner's red picture
var tunnel_tex_on := false   # v1.9z: the jump tunnel wears the owner's picture
var tex_spin := 0.0          # v1.9z: turns of the jump tunnel (it spins)
var _sky_a: Texture2D
var _sky_b: Texture2D
const SKINS := ["tunnel", "cloud", "rift"]
const WARP_SHADER := """shader_type canvas_item;
uniform int skin = 0;
uniform float k = 0.0;
uniform float travel = 0.0;
uniform float spin = 0.0;
uniform int layers = 10;
uniform vec3 tints[12];
uniform vec3 color = vec3(0.4, 0.8, 1.0);
uniform sampler2D sky_a : repeat_enable, filter_linear;
uniform sampler2D sky_b : repeat_enable, filter_linear;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform sampler2D tunnel_tex : source_color, repeat_enable, filter_linear;   // v1.9z: the owner's jump tunnel wall
uniform sampler2D tunnel_tex_b : source_color, repeat_enable, filter_linear; // v1.9z: the owner's warp gate tunnel wall
uniform bool use_tex_b = false;
uniform bool use_tex = false;
uniform bool organic = true;     // v10.9: the rift's wormhole is a living, see-through tube (false = the old tear)
uniform vec3 organ_a : source_color = vec3(0.3, 0.02, 0.05);    // deep flesh (v12.87: blood red, Pacific Rim)
uniform vec3 organ_b : source_color = vec3(0.85, 0.16, 0.14);   // lit tissue
uniform vec3 organ_c : source_color = vec3(1.0, 0.55, 0.3);     // veins / glow
uniform float membrane = 0.55;
uniform float bolt_rate = 0.55;
uniform vec3 bolt_col : source_color = vec3(1.0, 0.6, 0.35);
uniform vec3 hole_tint = vec3(1.0, 0.45, 0.85);   // v10.6: the warp gate's living pink
uniform float tint_amt = 0.6;
uniform float flow = 0.16;
uniform float pulse_speed = 2.6;
uniform float tex_spin = 0.0;
uniform float wind = 0.0;        // v2.5 (owner, MvC2's portal): the tube snakes left then right (S bends); 0 = straight
uniform float wind_freq = 0.45;
uniform float aspect = 1.78;
uniform float oval = 1.6;
uniform float ragged = 0.3;
uniform float mist = 0.85;
uniform float twist = 0.55;
uniform float bands = 3.0;
uniform float alpha = 0.96;
uniform float ring_amt = 0.55;    // v11.7 (owner): rings of light you pass through, in every tunnel
uniform float clarity = 0.8;     // v11.7 (owner: "the tube more clear, floating in a much bigger world"): how much of the sky shows through the rift's tube
float nz(vec2 uv) { return textureLod(noise_tex, uv, 0.0).r; }
// v12.87 (owner: "you're inside of organs and flesh, inside something alive, like a blood cell floating through a
// transparent tube, to see the massive world of life"): the giant living world round the clear tube: huge organ
// masses, great arteries branching across, light shining through the flesh, all beating slowly like a heart
vec3 life_world(vec3 dv, float t, float go) {
	float yaw = atan(dv.x, dv.z);
	float pit = acos(clamp(dv.y, -1.0, 1.0));
	vec2 u = vec2(yaw / 6.2832 * 3.0 + go * 0.015, pit / 3.1416 * 1.6);
	float m1 = nz(u * 0.6 + vec2(t * 0.003, 0.0));
	float m2 = nz(u * 1.7 + 0.4 - vec2(0.0, t * 0.004));
	float mass = smoothstep(0.3, 0.8, m1 * 0.65 + m2 * 0.45);
	float beat = 0.8 + 0.25 * pow(0.5 + 0.5 * sin(t * 1.3), 6.0);
	vec3 c = mix(vec3(0.05, 0.0, 0.01), vec3(0.6, 0.07, 0.08) * beat, mass);
	float a1 = 1.0 - abs(nz(u * 1.0 + vec2(0.13, t * 0.002)) * 2.0 - 1.0);
	float a2 = 1.0 - abs(nz(u * 2.4 + vec2(0.71, 0.29)) * 2.0 - 1.0);
	float a3 = 1.0 - abs(nz(u * 5.5 + vec2(0.2, 0.9)) * 2.0 - 1.0);
	float art = pow(smoothstep(0.84, 1.0, a1), 2.0) * 1.2 + pow(smoothstep(0.88, 1.0, a2), 2.0) * 0.7 + pow(smoothstep(0.92, 1.0, a3), 2.0) * 0.35 * mass;
	c += vec3(1.0, 0.3, 0.15) * art * beat;
	c += vec3(1.0, 0.5, 0.22) * pow(smoothstep(0.55, 0.95, m2), 3.0) * 0.8 * beat;   // light shining through the flesh
	return c;
}
// v12.87: blood cells drifting along with you inside the tube (a nearer, thinner layer than the wall)
vec3 cells_layer(vec3 col, float r, float th, float go, float t) {
	for (int L = 0; L < 2; L++) {
		float fl = float(L);
		float dep = (0.14 + fl * 0.06) / r;
		vec2 c = vec2(dep * 2.2 + go * (0.25 + fl * 0.1), th * (10.0 + fl * 4.0) + t * 0.01);
		vec2 id = floor(c);
		float h = fract(sin(dot(id + fl * 7.0, vec2(12.9898, 78.233))) * 43758.5453);
		if (h > 0.62) {
			vec2 f = fract(c) - 0.5 - (vec2(fract(h * 13.1), fract(h * 7.7)) - 0.5) * 0.4;
			float d = length(f * vec2(1.0, 1.3)) / (0.18 + 0.1 * fract(h * 3.3));
			float disc = 1.0 - smoothstep(0.85, 1.0, d);
			float dimple = 0.55 + 0.45 * smoothstep(0.2, 0.75, d);
			vec3 cc = vec3(0.75, 0.06, 0.07) * dimple + vec3(1.0, 0.5, 0.4) * pow(smoothstep(0.55, 0.9, d) * (1.0 - smoothstep(0.9, 1.0, d)), 1.5) * 0.6;
			col = mix(col, cc, disc * 0.85 * smoothstep(0.05, 0.25, r));
		}
	}
	return col;
}
// v11.7 (owner): a ring of light rushing out at you (it comes from far down the tunnel and passes round you).
// depth = how far down the tunnel this pixel looks; rings sit at fixed places along the tunnel, so riding forward they grow.
float light_rings(float depth, float go, float r) {
	float ph = depth * 1.4 + go;   // (riding forward, depth at a ring shrinks: it grows out at you)
	float ring = pow(0.5 + 0.5 * cos(ph * 6.2832), 24.0);
	return ring * smoothstep(0.04, 0.22, r) * smoothstep(9.0, 2.5, depth);
}
// v2.5: a winding tube. The path swings side to side (sin); the camera rides it looking along its heading, so the part
// of the tube D ahead sits off to the side by (its offset - where the heading points) / D on screen.
float path_x(float s) { return sin(s * wind_freq); }
float path_y(float s) { return 0.35 * sin(s * wind_freq * 0.7 + 1.3); }
vec2 bend(float D, float s) {
	float dx = path_x(s + D) - path_x(s) - wind_freq * cos(s * wind_freq) * D;
	float dy = path_y(s + D) - path_y(s) - 0.35 * wind_freq * 0.7 * cos(s * wind_freq * 0.7 + 1.3) * D;
	return wind * 0.26 * vec2(dx, dy) / max(D, 0.05);
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	if (wind > 0.0 && skin == 0) {   // v3.2 (owner): only the jump-gate tunnel winds; the warp-gate tunnel is straight again
		float s0 = travel * 0.6;
		float roll = -wind * wind_freq * wind_freq * sin(s0 * wind_freq) * 0.35;   // lean into the bend
		p = vec2(p.x * cos(roll) - p.y * sin(roll), p.x * sin(roll) + p.y * cos(roll));
		vec2 q = p;
		for (int i = 0; i < 3; i++) q = p - bend(0.26 / (length(q) + 0.0001), s0);
		p = q;
	}
	float r = length(p) + 0.0001;
	float th = atan(p.y, p.x) / TAU;
	vec3 col = vec3(0.0);
	if (skin == 1 && use_tex_b) {
		// v10.6 (owner: "the warp gate looks so alive ... the tunnel needs that feel, pulsing, that pink"): the warp
		// tunnel is the gate's hole from the inside. The owner's wall picture flows (noise warps it, not a rigid spin),
		// takes the gate's pink, breathes, rings of light rush out at you, and bright energy veins crawl along it.
		float depth = 0.26 / r;
		float t = TIME;
		vec2 w = vec2(nz(vec2(th * 3.0 + t * 0.05, depth * 0.15 - t * 0.1)), nz(vec2(th * 5.0 - t * 0.07, depth * 0.2 + t * 0.13))) - 0.5;
		vec2 tuv = vec2(depth + travel * 0.6, th + tex_spin + depth * twist * 0.08) + w * flow;
		vec3 c = textureLod(tunnel_tex_b, tuv, 0.0).rgb;
		float lum = dot(c, vec3(0.3, 0.5, 0.2));
		c = mix(c, hole_tint * lum * 2.0 + c * 0.25, tint_amt);
		float ring = pow(0.5 + 0.5 * sin((depth * 2.2 + t * pulse_speed) * 3.14159), 10.0);   // (v11.7 owner: they rush OUT at you, not away)
		float breath = 0.82 + 0.28 * sin(t * 2.4) * sin(t * 0.9 + 1.0);
		col = c * 1.35 * breath + mix(hole_tint, vec3(1.0), 0.35) * ring * 0.6 * smoothstep(0.05, 0.3, r);
		float v = nz(vec2(th * 6.0 + t * 0.2 + w.x, depth * 0.6 - t * 0.8));
		col += mix(hole_tint, vec3(1.0), 0.45) * smoothstep(0.7, 0.9, v) * 0.85;
		col *= 0.25 + 0.95 * smoothstep(0.0, 0.42, r);
		col += vec3(1.0, 0.86, 0.96) * (0.04 / (r * r * 6.0 + 0.04)) * breath;
	} else if (skin == 0 && use_tex) {
		// v1.9z (owner's pictures): his unwrapped tunnel wall rushing at you and spinning; streaks run along.
		// Jump gates: the blue one; warp gates: the red one.
		float depth = 0.26 / r;
		vec2 tuv = vec2(depth + travel * 0.6, th + tex_spin + depth * twist * 0.08);
		col = (skin == 0 ? textureLod(tunnel_tex, tuv, 0.0).rgb : textureLod(tunnel_tex_b, tuv, 0.0).rgb) * 1.25;
		col *= 0.25 + 0.95 * smoothstep(0.0, 0.42, r);
		col += vec3(0.85, 0.9, 1.0) * (0.03 / (r * r * 6.0 + 0.04));
		col += mix(color, vec3(1.0), 0.6) * light_rings(depth, travel * 0.84, r) * ring_amt;   // v11.7: rings of light you pass through
	} else if (skin == 0) {
		// energy tube: bands of light corkscrewing toward the viewer, a bright far end
		vec2 tuv = vec2(th * bands + twist * 0.18 / r + spin * 0.25, 0.22 / r + travel * 0.6);
		float n = nz(tuv) * 0.65 + nz(tuv * vec2(2.0, 0.5) + 0.37) * 0.5;
		float b = smoothstep(0.38, 0.9, n);
		vec3 warm = color.brg * 0.6 + color * 0.4;
		col = mix(color * 0.1, mix(color, warm, nz(tuv * 0.5 + 0.2)), b) + vec3(1.0) * pow(b, 5.0) * 0.25;
		col *= 0.35 + 0.9 * smoothstep(0.0, 0.45, r);
		col += mix(color, vec3(1.0), 0.7) * (0.035 / (r * r * 6.0 + 0.04));
	} else if (skin == 1) {
		// gas anomaly: layers of cloud rushing past, far to near
		float f = fract(travel);
		float fl = floor(travel);
		col = color * 0.07;
		for (int j = 0; j < 12; j++) {
			if (j >= layers) break;
			float ph = (f + float(j)) / float(layers);
			float id = mod(float(j) - fl, 12.0);
			float sc = mix(1.5, 0.05, ph);
			float ca = cos(id * 1.7 + spin * 0.3), sa = sin(id * 1.7 + spin * 0.3);
			vec2 q = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca) * sc + vec2(id * 0.37, id * 0.11);
			vec2 off = vec2(id * 0.37, id * 0.11);
			float n = (nz(q) + nz((q - off) * 0.9 + off) + nz((q - off) * 0.8 + off)) * 0.3667;   // smeared toward the centre: it rushes at you
			float a = smoothstep(0.42, 0.8, n) * sin(ph * 3.14159) * 0.85;
			col = mix(col, mix(tints[int(id)] * (0.35 + 0.65 * ph), vec3(1.0), 0.5 * smoothstep(0.6, 0.9, n)), a);
		}
		col *= 1.0 - 0.45 * smoothstep(0.35, 1.0, r);
		col += mix(color, vec3(1.0), 0.5) * (0.03 / (r * r * 5.0 + 0.05));
	} else {
		if (organic) {
		// v10.9 (owner: "a wormhole ... like a small organism inside a person's body, floating through a clear tube; not
		// clear, transparent, a fleshy vibe, the inside of an organ, something bigger; and electricity starting way in the
		// distance and coming at you"): a see-through membrane tube with veins rushes past (it breathes, a wave squeezes
		// along it), and through it a much bigger living tube moves slowly; lightning is born far down the tunnel and
		// races out past you. No spinning.
		float t = TIME;
		float squeeze = 1.0 + 0.07 * sin(t * 1.6 - 0.26 / r * 1.4) + 0.03 * sin(t * 2.7 + th * 12.566);
		float rq = r * squeeze;
		float depth = 0.26 / rq;
		float sway = 0.06 * sin(t * 0.7) ;
		// the big outer organ, far away and slow, seen through the membrane
		float d2 = 0.11 / rq;
		vec2 ouv = vec2(d2 + travel * 0.18, th + sway + 0.03 * sin(t * 0.4));
		float o1 = nz(ouv * vec2(1.3, 3.0)) * 0.6 + nz(ouv * vec2(3.1, 7.0) + 0.3) * 0.4;
		float folds = smoothstep(0.35, 0.75, o1);
		float opulse = 0.75 + 0.25 * sin(t * 1.1 + d2 * 3.0);
		vec3 outer = mix(organ_a * 0.25, organ_b, folds) * opulse;
		outer += organ_c * pow(smoothstep(0.6, 0.95, o1), 3.0) * 0.8 * opulse;
		// the near membrane: translucent, veined, rushing past
		vec2 muv = vec2(depth + travel * 0.35, th + sway * 0.5);   // (v12.87: slower, it floats)
		float cells = nz(muv * vec2(2.0, 6.0));
		float vein = 1.0 - abs(nz(muv * vec2(1.2, 4.0) + 0.17) * 2.0 - 1.0);
		vein = pow(smoothstep(0.75, 1.0, vein), 2.0);
		float wet = pow(nz(muv * vec2(4.0, 10.0) + 0.6), 6.0);
		vec3 tissue = mix(organ_a, organ_b * 1.2, cells * 0.5) * (0.55 + 0.45 * cells);
		float see = membrane;   // how much of the outer organ shows through
		col = mix(tissue, outer, see * (0.7 + 0.3 * cells)) + organ_c * vein * 0.9 + vec3(1.0, 0.9, 0.95) * wet * 0.35;
		// v11.7 (owner: "see a small skybox in there; the tube more clear; floating in a much bigger world"): through the
		// clear tube, the sky of the place you are going, huge and slow round you
		vec3 dv = normalize(vec3(p.x, p.y, 0.85));
		vec3 world = life_world(dv, t, travel) * 1.3;   // v12.87: a massive living world outside the clear tube
		float thin = clarity * (0.75 + 0.25 * (1.0 - cells));
		col = mix(col, world + organ_c * vein * 0.6, thin);
		col += mix(organ_c, vec3(1.0), 0.5) * light_rings(depth, travel * 0.84, r) * ring_amt;   // rings of light you pass through
		// lightning born far away, racing toward you along the wall
		for (int k2 = 0; k2 < 4; k2++) {
			float kk = float(k2);
			float ph = fract(t * bolt_rate + kk * 0.27 + 0.13 * sin(kk * 3.1));
			float a0 = fract(kk * 0.318 + floor(t * bolt_rate + kk * 0.27) * 0.618);
			float zr = 0.02 + pow(ph, 2.2) * 1.1;   // its head moves out from the centre (toward you)
			float span = 0.08 + 0.25 * ph;
			float along = (r - (zr - span)) / span;
			if (along > 0.0 && along < 1.0) {
				float jag = (nz(vec2(r * 9.0 + kk, t * 6.0)) - 0.5) * 0.06 + (nz(vec2(r * 31.0 - kk, t * 11.0)) - 0.5) * 0.02;
				float da = abs(fract(th - a0 - jag + 0.5) - 0.5) * r * 6.2832;
				float w = 0.004 + 0.01 * ph;
				float core = exp(-pow(da / w, 2.0));
				float glow = exp(-da / (w * 6.0));
				float fade = smoothstep(0.0, 0.15, along) * smoothstep(1.0, 0.7, along) * smoothstep(1.0, 0.85, ph);
				col += (bolt_col * glow * 0.6 + vec3(1.0) * core) * fade;
			}
		}
		col = cells_layer(col, r, th, travel, t);
		col *= 0.3 + 0.9 * smoothstep(0.0, 0.4, r);
		col += mix(organ_c, vec3(1.0), 0.6) * (0.035 / (r * r * 6.0 + 0.04)) * (0.8 + 0.2 * sin(t * 2.0));
		} else {
		// tear in space: sheets of sky, each with a ragged oval rip, turning opposite ways, far to near
		float f = fract(travel);
		float fl = floor(travel);
		col = tints[0] * 0.05 + vec3(1.0) * (0.01 / (r + 0.03));
		for (int j = 0; j < 12; j++) {
			if (j >= layers) break;
			float ph = (f + float(j)) / float(layers);
			float id = mod(float(j) - fl, 12.0);
			float dir = mod(id, 2.0) < 0.5 ? 1.0 : -1.0;
			float ang = spin * TAU * dir + id * 1.3;
			float ca = cos(ang), sa = sin(ang);
			vec2 q = vec2(p.x * ca - p.y * sa, p.x * sa + p.y * ca);
			q.y *= oval;
			float h = 0.045 * pow(70.0, ph);
			float rr = length(q) / h;
			float qa = atan(q.y, q.x) / TAU;
			float edge = 1.0 + ragged * ((nz(vec2(qa * 2.0, id * 0.13)) - 0.5) * 2.0 + (nz(vec2(qa * 9.0, id * 0.31 + 0.5)) - 0.5) * 0.8);
			vec3 tint = tints[int(id)];
			float seen = smoothstep(0.0, 0.18, ph);
			if (rr > edge) {
				vec2 suv = q / h * 0.07 + vec2(id * 0.173, id * 0.091);
				vec3 sk = dir > 0.0 ? textureLod(sky_a, suv, 0.0).rgb : textureLod(sky_b, suv, 0.0).rgb;
				vec3 sheet = mix(sk, tint * 0.5, 0.22) * (0.5 + 0.5 * ph) + tint * exp(-(rr - edge) * 5.0) * mist;
				col = mix(col, sheet, seen);
			} else {
				col += tint * exp(-(edge - rr) * 9.0) * mist * 0.45 * seen;
			}
		}
		}
	}
	COLOR = vec4(col, clamp(k, 0.0, 1.0) * alpha);
}
"""
const BLUR_SHADER := """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount = 0.0;
uniform float px = 6.0;
void fragment() {
	vec2 o = SCREEN_PIXEL_SIZE * px * amount;
	vec4 c = texture(screen_tex, SCREEN_UV) * 0.2;
	c += texture(screen_tex, SCREEN_UV + vec2(o.x, 0.0)) * 0.1;
	c += texture(screen_tex, SCREEN_UV - vec2(o.x, 0.0)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(0.0, o.y)) * 0.1;
	c += texture(screen_tex, SCREEN_UV - vec2(0.0, o.y)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + o) * 0.1;
	c += texture(screen_tex, SCREEN_UV - o) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(o.x, -o.y)) * 0.1;
	c += texture(screen_tex, SCREEN_UV + vec2(-o.x, o.y)) * 0.1;
	COLOR = vec4(c.rgb, 1.0);
}
"""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Job K: layered star streaks (far / mid / near): near streaks are brighter, thicker and rush past faster
	for layer in Data.JUMP_STREAK_LAYERS:
		for i in int(layer[0]):
			streaks.append([rng.randf() * TAU, rng.randf(), float(layer[1]), float(layer[2])])
	_blur_rect = ColorRect.new()
	_blur_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = BLUR_SHADER
	_blur_rect.material = sm
	_blur_rect.visible = false
	_blur_rect.show_behind_parent = true   # blurs the 3D view under the streaks, not the captions
	add_child(_blur_rect)
	_warp_rect = ColorRect.new()
	_warp_rect.name = "WarpEffect"
	_warp_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warp_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wm := ShaderMaterial.new()
	wm.shader = Shader.new()
	wm.shader.code = WARP_SHADER
	_warp_rect.material = wm
	_warp_rect.visible = false
	_warp_rect.show_behind_parent = true
	add_child(_warp_rect)
	var wn := FastNoiseLite.new()
	wn.seed = 23
	wn.frequency = 0.035
	wn.fractal_octaves = 3
	wm.set_shader_parameter("noise_tex", ImageTexture.create_from_image(wn.get_seamless_image(128, 128)))
	if ResourceLoader.exists("res://assets/fx/warp_tunnel.jpg"):   # v1.9z: the owner's jump-gate tunnel picture
		wm.set_shader_parameter("tunnel_tex", load("res://assets/fx/warp_tunnel.jpg"))
		wm.set_shader_parameter("use_tex", true)
		tunnel_tex_on = true
	if ResourceLoader.exists("res://assets/fx/warp_gate_tunnel.jpg"):   # v1.9z: the owner's warp gate tunnel picture
		wm.set_shader_parameter("tunnel_tex_b", load("res://assets/fx/warp_gate_tunnel.jpg"))
		wm.set_shader_parameter("use_tex_b", true)
		wm.set_shader_parameter("hole_tint", Data.WARP_TUNNEL_TINT)   # v10.6: the gate's pink, alive
		warp_tex_on = true
	wm.set_shader_parameter("organic", true)   # v10.9: the rift's wormhole is the living tube
	set_skies(null, null)
	for i in 34:
		puffs.append([rng.randf() * TAU, rng.randf(), rng.randf_range(0.6, 1.4), rng.randf_range(0.8, 1.0)])
	# one soft cloud puff texture made from noise
	var n := FastNoiseLite.new()
	n.seed = 11
	n.frequency = 0.06
	var img := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var d := Vector2(x - 47.5, y - 47.5).length() / 48.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * clampf(0.55 + n.get_noise_2d(x, y) * 0.9, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_puff_tex = ImageTexture.create_from_image(img)

func _process(dt: float) -> void:
	t += dt
	_blur_rect.visible = blur > 0.001
	if _blur_rect.visible:
		(_blur_rect.material as ShaderMaterial).set_shader_parameter("amount", blur)
		(_blur_rect.material as ShaderMaterial).set_shader_parameter("px", Data.JUMP_BLUR_PX)
	_warp_rect.visible = jumping and warp > 0.001
	if _warp_rect.visible:
		var before := int(travel)
		dt = minf(dt, Data.WARP_MAX_STEP)   # v1.5d: a long frame (a build step) never jumps the layers forward
		travel += dt * lerpf(Data.WARP_PACE_SLOW, Data.WARP_PACE_FAST, pace)
		spin += dt * lerpf(Data.WARP_SPIN_SLOW, Data.WARP_SPIN_FAST, pace)
		if int(travel) != before and skin != "tunnel" and pace < Data.WARP_BOOM_BELOW:   # a layer went by: the slow booms
			booms += 1
			Sfx.play("whoosh", -5.0)
		var m := _warp_rect.material as ShaderMaterial
		var S2 := get_viewport_rect().size
		m.set_shader_parameter("skin", maxi(SKINS.find(skin), 0))
		m.set_shader_parameter("k", warp)
		m.set_shader_parameter("travel", travel)
		m.set_shader_parameter("spin", spin)
		tex_spin = fmod(tex_spin + dt * lerpf(Data.JUMP_TUNNEL_SPIN[0], Data.JUMP_TUNNEL_SPIN[1], pace), 1.0)   # v1.9z (owner): it spins, faster as you speed up
		m.set_shader_parameter("tex_spin", tex_spin)
		m.set_shader_parameter("layers", clampi(Data.RIFT_LAYERS if skin == "rift" else Data.CLOUD_LAYERS, 1, 12))
		var wc := Color.from_hsv(warp_color.h, maxf(warp_color.s, Data.WARP_MIN_COLOUR), warp_color.v)   # a near-white star still gives a coloured tube
		m.set_shader_parameter("color", Vector3(wc.r, wc.g, wc.b))
		m.set_shader_parameter("aspect", S2.x / maxf(S2.y, 1.0))
		m.set_shader_parameter("oval", Data.RIFT_OVAL)
		m.set_shader_parameter("ragged", Data.RIFT_RAGGED)
		m.set_shader_parameter("mist", Data.RIFT_MIST)
		m.set_shader_parameter("twist", Data.TUNNEL_TWIST)
		m.set_shader_parameter("wind", Data.TUNNEL_WIND)
		m.set_shader_parameter("wind_freq", Data.TUNNEL_WIND_FREQ)
		m.set_shader_parameter("bands", Data.TUNNEL_BANDS)
		m.set_shader_parameter("alpha", Data.WARP_ALPHA)
	queue_redraw()

## Job AB: start a warp look from rest.
func begin_warp(look: String) -> void:
	skin = look if look in SKINS else "tunnel"
	jumping = true
	travel = 0.0
	spin = 0.0
	pace = 0.0
	booms = 0

func end_warp() -> void:
	jumping = false
	skin = "tunnel"
	pace = 0.0

## Job AB: the two sky pictures the tear is made of (the system you leave, then the one you reach) and the mist
## colours taken from them. With no picture, the colours come from `fallback`.
func set_skies(a: Texture2D, b: Texture2D, fallback: Array = []) -> void:
	if a != null: _sky_a = a
	if b != null: _sky_b = b
	if _sky_a == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color(0.05, 0.07, 0.14))
		_sky_a = ImageTexture.create_from_image(img)
	var tb: Texture2D = _sky_b if _sky_b != null else _sky_a
	var m := _warp_rect.material as ShaderMaterial
	m.set_shader_parameter("sky_a", _sky_a)
	m.set_shader_parameter("sky_b", tb)
	var pa := _picture_colors(_sky_a)
	var pb := _picture_colors(tb)
	var pool: Array = []
	for i in 6:
		if i < pa.size(): pool.append(pa[i])
		if i < pb.size(): pool.append(pb[i])
	for c in fallback: pool.append(c)
	if pool.is_empty(): pool = [Color(0.4, 0.8, 1.0)]
	tints = []
	for i in 12:
		var c: Color = pool[i % pool.size()]
		c = Color.from_hsv(c.h, clampf(maxf(c.s, 0.55), 0.0, 1.0), clampf(maxf(c.v, 0.75), 0.0, 1.0))
		if i > 0 and _hue_gap(c.h, (tints[i - 1] as Color).h) < Data.RIFT_TINT_MIN_HUE:   # never two alike in a row
			c = Color.from_hsv(fposmod((tints[i - 1] as Color).h + 0.27 + 0.11 * (i % 3), 1.0), c.s, c.v)
		tints.append(c)
	if _hue_gap((tints[11] as Color).h, (tints[0] as Color).h) < Data.RIFT_TINT_MIN_HUE:
		tints[11] = Color.from_hsv(fposmod((tints[0] as Color).h + 0.5, 1.0), (tints[11] as Color).s, (tints[11] as Color).v)
		if _hue_gap((tints[11] as Color).h, (tints[10] as Color).h) < Data.RIFT_TINT_MIN_HUE:
			tints[11] = Color.from_hsv(fposmod((tints[0] as Color).h + 0.36, 1.0), (tints[11] as Color).s, (tints[11] as Color).v)
	m.set_shader_parameter("tints", PackedVector3Array(tints.map(func(c: Color): return Vector3(c.r, c.g, c.b))))

func _hue_gap(a: float, b: float) -> float:
	var d := absf(a - b)
	return minf(d, 1.0 - d)

## The strongest colours of a picture (up to 6), brightest and most coloured first.
func _picture_colors(tex: Texture2D) -> Array:
	if tex == null: return []
	var img: Image = tex.get_image()
	if img == null or img.is_empty(): return []
	img = img.duplicate()
	if img.is_compressed() and img.decompress() != OK: return []
	img.resize(8, 4, Image.INTERPOLATE_BILINEAR)
	var found: Array = []
	for y in 4:
		for x in 8:
			var c := img.get_pixel(x, y)
			found.append([c.s * (0.3 + c.v), c])
	found.sort_custom(func(p, q): return p[0] > q[0])
	var out: Array = []
	for f in found:
		var c: Color = f[1]
		if c.s < 0.08: continue
		var near := false
		for o in out:
			if _hue_gap(c.h, (o as Color).h) < 0.06: near = true
		if not near: out.append(c)
		if out.size() >= 6: break
	return out

## Job K: the speed of each streak layer (far / mid / near) — for tests and tuning.
func streak_layers() -> Array:
	var out := {}
	for s in streaks: out[s[2]] = int(out.get(s[2], 0)) + 1
	return out.keys()

func _draw() -> void:
	var S := get_viewport_rect().size
	var c := S * 0.5
	if warp > 0.0:
		if not jumping: draw_rect(Rect2(Vector2.ZERO, S), Color(warp_color.darkened(0.85), warp * 0.85))
		var maxr := S.length() * 0.6
		for s in (streaks if skin == "tunnel" else []):   # v1.4x: the tube / cloud / tear itself is drawn by the warp shader
			var a: float = s[0] + t * 0.25
			var spd: float = s[2]
			var ph: float = fmod(s[1] + t * (0.3 + spd) * (0.5 + warp * 1.6), 1.0)
			var r0 := pow(ph, 2.2) * maxr
			var r1 := r0 + (30.0 + 260.0 * warp) * ph * (0.6 + 0.4 * spd)   # points stretched into lines moving outward
			var dir := Vector2(cos(a), sin(a))
			draw_line(c + dir * r0, c + dir * r1, Color(warp_color.lightened(0.3), warp * ph * clampf(0.35 + spd * 0.4, 0.0, 1.0)), float(s[3]) * (0.6 + 1.4 * ph))
		if not jumping: draw_circle(c, 40.0 + 140.0 * warp * (0.8 + 0.2 * sin(t * 9.0)), Color(1, 1, 1, warp * 0.35))
	if heat > 0.0:
		# plasma glow wrapping the nose: warm vignette from the bottom and edges, flickering
		var fl := 0.85 + 0.15 * sin(t * 23.0) * sin(t * 7.0)
		for i in 6:
			var r := S.y * (0.9 - i * 0.12)
			draw_circle(Vector2(c.x, S.y * 1.15), r, Color(1.0, 0.45 + i * 0.07, 0.1, heat * 0.07 * fl))
		for i in 5:
			var w := 40.0 + i * 36.0
			draw_rect(Rect2(Vector2.ZERO, Vector2(w, S.y)), Color(1.0, 0.5, 0.15, heat * 0.035 * fl))
			draw_rect(Rect2(Vector2(S.x - w, 0), Vector2(w, S.y)), Color(1.0, 0.5, 0.15, heat * 0.035 * fl))
			draw_rect(Rect2(Vector2(0, S.y - w), Vector2(S.x, w)), Color(1.0, 0.55, 0.15, heat * 0.05 * fl))
	if clouds > 0.0:
		# cloud puffs rushing outward from the centre, plus an overall haze that becomes a white-out at 1
		draw_rect(Rect2(Vector2.ZERO, S), Color(cloud_tint, clouds * clouds * 0.92))
		for p in puffs:
			var ph: float = fmod(p[1] + t * 0.55 * p[2], 1.0)
			var dir := Vector2(cos(p[0] + t * 0.05), sin(p[0] + t * 0.05))
			var pos := c + dir * pow(ph, 1.6) * S.length() * 0.55
			var sz: float = (80.0 + 520.0 * ph) * float(p[2])
			draw_texture_rect(_puff_tex, Rect2(pos - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(cloud_tint * p[3], clouds * minf(1.0, ph * 3.0) * 0.9))
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, S), Color(1, 1, 1, flash * Data.JUMP_FLASH_ALPHA))
	if fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, S), Color(fade_color, fade))
	if caption != "" and sub != "" and Data.LOADING_ART.size() > 0:
		# v13.546 (owner: "instead of looking at a black screen ... a couple of random manga pictures ... suspense of
		# what can happen"): one of his manga sheets behind the loading line, a new one each load
		# v13.547: shuffled, a new sheet every LOADING_ART_SECS with a 1 s cross-fade, no repeat until all were shown
		if _load_caption != caption or (t - _load_since) >= Data.LOADING_ART_SECS:
			_load_caption = caption
			_load_prev = _load_tex
			if _load_bag.is_empty():
				_load_bag = Data.LOADING_ART.duplicate()
				_load_bag.shuffle()
			_load_tex = load(_load_bag.pop_back())
			_load_since = t
		var aa := clampf(maxf(fade, clouds) * 1.5, 0.0, 1.0)
		var mix := 1.0   # v13.568 (owner: "very choppy, not a clear image"): a clean cut, never two sheets blended (a freeze mid-fade left a muddy double picture)
		for pair in [[_load_prev, aa * (1.0 - mix)], [_load_tex, aa * (mix if _load_prev != null else 1.0)]]:
			var tx: Texture2D = pair[0]
			if tx == null or float(pair[1]) <= 0.0: continue
			var ts := tx.get_size()
			var k := maxf(S.x / ts.x, S.y / ts.y)
			var sz := ts * k
			draw_texture_rect(tx, Rect2((S - sz) * 0.5, sz), false, Color(1, 1, 1, float(pair[1])))
		if _load_tex != null:
			draw_rect(Rect2(Vector2(c.x - 330, c.y - 52), Vector2(660, 172)), Color(0, 0, 0, 0.7 * aa))   # v13.568: the picture stays whole; only a small dark plate behind the words and the spinner
	elif sub == "":
		_load_caption = ""
		_load_prev = null
	if caption != "":
		var a2 := clampf(maxf(maxf(fade, warp), maxf(clouds, heat)) * 1.5, 0.0, 1.0)
		draw_string_outline(font, Vector2(0, c.y - 6), caption, HORIZONTAL_ALIGNMENT_CENTER, S.x, 38, 6, Color(0, 0, 0, a2 * 0.8))
		draw_string(font, Vector2(0, c.y - 6), caption, HORIZONTAL_ALIGNMENT_CENTER, S.x, 38, Color(1, 1, 1, a2))
		if sub != "":
			draw_string(font, Vector2(0, c.y + 30), sub, HORIZONTAL_ALIGNMENT_CENTER, S.x, 18, Color(0.6, 0.9, 1.0, a2))
			_spinner(Vector2(c.x, c.y + 78), a2)

## v13.544 (owner: "a little loading icon, so people know it's loading"): a ring of 12 cyan blades chasing round under
## the loading line (his own drawing can replace it later: Data.LOADING_ICON)
func _spinner(at: Vector2, a: float) -> void:
	if Data.LOADING_ICON != "" and ResourceLoader.exists(Data.LOADING_ICON):
		var tx: Texture2D = load(Data.LOADING_ICON)
		draw_set_transform(at, t * TAU * 0.6, Vector2.ONE)
		draw_texture_rect(tx, Rect2(-Vector2(28, 28), Vector2(56, 56)), false, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var n := 12
	var head := fmod(t * 1.4, 1.0) * n
	for i in n:
		var ang := TAU * float(i) / float(n) - PI * 0.5
		var lag := fmod(head - float(i) + n, float(n)) / float(n)   # 0 at the head, fading behind it
		var al := (1.0 - lag) * 0.9 + 0.1
		var d := Vector2(cos(ang), sin(ang))
		draw_line(at + d * 13.0, at + d * 24.0, Color(0.35, 0.85, 1.0, a * al), 4.0, true)
	draw_arc(at, 31.0, 0.0, TAU, 48, Color(0.35, 0.85, 1.0, a * 0.25), 1.5, true)
