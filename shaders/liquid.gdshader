shader_type canvas_item;
render_mode unshaded;

// En fazla iki damla; yumuşak birleşim (smooth-min) sıvı boynunu kendiliğinden üretir.
uniform int blob_count = 1;
uniform vec2 center_a;
uniform vec2 center_b;
uniform float radius_a = 70.0;
uniform float radius_b = 70.0;
uniform vec2 axis_a = vec2(0.0, -1.0);
uniform vec2 axis_b = vec2(0.0, -1.0);
uniform float stretch_a = 1.0;
uniform float stretch_b = 1.0;
uniform float wobble_a = 0.0;
uniform float wobble_b = 0.0;
uniform float phase_a = 0.0;
uniform float phase_b = 0.0;
uniform vec4 color_a : source_color = vec4(0.2, 0.8, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(0.7, 0.5, 1.0, 1.0);
uniform float blend_k = 42.0;
uniform float clock = 0.0;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

// xy: damlanın kendi eksenindeki koordinat, z: işaretli mesafe
float blob_sdf(vec2 p, vec2 c, float r, vec2 axis, float st, float wob, float ph) {
	vec2 d = p - c;
	vec2 side = vec2(-axis.y, axis.x);
	// Alanı koruyan elips: eksende uzar, yanda daralır.
	vec2 q = vec2(dot(d, axis) / st, dot(d, side) * st);
	float ang = atan(q.y, q.x + 0.00001);
	float edge = r * (1.0
		+ wob * 0.65 * sin(ang * 3.0 + ph)
		+ wob * 0.35 * sin(ang * 5.0 - ph * 1.4)
		+ 0.012 * sin(ang * 4.0 + clock * 3.1 + ph * 0.1));
	return (length(q) - edge) / st;
}

float smooth_union(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

float field(vec2 p) {
	float da = blob_sdf(p, center_a, radius_a, axis_a, stretch_a, wobble_a, phase_a);
	if (blob_count < 2) {
		return da;
	}
	float db = blob_sdf(p, center_b, radius_b, axis_b, stretch_b, wobble_b, phase_b);
	return smooth_union(da, db, blend_k);
}

void fragment() {
	float d = field(world);

	vec4 tint = color_a;
	vec2 near_c = center_a;
	float near_r = radius_a;
	if (blob_count > 1) {
		float da = blob_sdf(world, center_a, radius_a, axis_a, stretch_a, wobble_a, phase_a);
		float db = blob_sdf(world, center_b, radius_b, axis_b, stretch_b, wobble_b, phase_b);
		float t = clamp(0.5 + (da - db) / max(blend_k, 1.0), 0.0, 1.0);
		tint = mix(color_a, color_b, t);
		near_c = mix(center_a, center_b, t);
		near_r = mix(radius_a, radius_b, t);
	}

	float aa = max(fwidth(d), 0.8);
	float inside = 1.0 - smoothstep(-aa, aa, d);

	// Kenardan içeri derinliğe göre kubbe normali (sahte 3B hacim).
	vec2 e = vec2(2.0, 0.0);
	vec2 grad = vec2(field(world + e.xy) - field(world - e.xy),
		field(world + e.yx) - field(world - e.yx));
	grad = length(grad) > 0.0001 ? normalize(grad) : vec2(0.0);
	float depth = clamp(-d / (near_r * 0.75), 0.0, 1.0);
	float slope = 1.0 - depth;
	vec3 normal = normalize(vec3(grad * slope, sqrt(max(1.0 - slope * slope, 0.04))));

	vec3 light = normalize(vec3(-0.45, -0.65, 0.62));
	float diffuse = max(dot(normal, light), 0.0);
	float spec = pow(max(dot(reflect(-light, normal), vec3(0.0, 0.0, 1.0)), 0.0), 28.0);
	float rim = pow(slope, 2.4);

	// Parlaklık lekesi ve alttaki kırılma ışığı
	vec2 rel = (world - near_c) / near_r;
	float glint = 1.0 - smoothstep(0.06, 0.22, length((rel - vec2(-0.32, -0.40)) * vec2(1.0, 1.5)));
	float caustic = (1.0 - smoothstep(0.1, 0.55, length((rel - vec2(0.18, 0.45)) * vec2(1.0, 1.8)))) * depth;

	vec3 body = tint.rgb * (0.40 + 0.40 * diffuse) + tint.rgb * rim * 0.65
		+ tint.rgb * caustic * 0.45 + vec3(spec * 0.55 + glint * 0.75);
	float alpha = clamp(0.62 + rim * 0.33 + spec * 0.3 + glint * 0.35, 0.0, 1.0);

	// Dış ışıma
	float glow = exp(-max(d, 0.0) / 17.0) * 0.34 * (1.0 - inside);

	float out_alpha = alpha * inside + glow;
	vec3 out_color = (body * alpha * inside + tint.rgb * glow) / max(out_alpha, 0.0001);
	COLOR = vec4(out_color, out_alpha);
}
