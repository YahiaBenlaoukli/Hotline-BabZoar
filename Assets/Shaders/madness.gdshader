shader_type canvas_item;
// Blood creeping in from the edges of the screen, in the same big pixels as the art

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float madness = 0.0; // 0 to 1, from the combo
uniform float kick = 0.0; // 1 on a kill, then fades
uniform float beat = 0.0; // 0 to 1, the heartbeat
uniform float twitches = 6.0; // of the outline, per second

const vec2 PIXELS = vec2(384.0, 216.0);

float random(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	return mix(mix(random(cell), random(cell + vec2(1.0, 0.0)), part.x),
			mix(random(cell + vec2(0.0, 1.0)), random(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void fragment() {
	vec2 at = (floor(UV * PIXELS) + 0.5) / PIXELS;
	vec2 out_there = pow(abs(at - 0.5) * 2.0, vec2(2.5));
	float edge = length(out_there); // 0 in the middle, 1 at the edges
	float jump = floor(TIME * twitches) * 7.0;
	float ragged = noise(at * vec2(32.0, 18.0) + jump) * 0.6 + noise(at * vec2(80.0, 45.0) - jump) * 0.4;
	float reach = madness * 0.5 + kick * 0.16 + beat * madness * 0.1;
	float blood = smoothstep(1.0 - reach, 1.35 - reach * 0.5, edge + (ragged - 0.5) * 0.5 * madness);
	blood = floor(blood * 5.0 + 0.5) / 5.0 * min(1.0, 0.45 + madness);

	// the colours drift apart, only towards the edges
	vec2 split = (UV - 0.5) * min(edge, 1.0) * (madness * madness * 0.014 + kick * madness * 0.012);
	vec3 seen = vec3(texture(screen, SCREEN_UV + split).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV - split).b);
	vec3 red = mix(vec3(0.75, 0.02, 0.05), vec3(0.28, 0.0, 0.03), clamp(edge - 0.6, 0.0, 1.0));
	COLOR = vec4(mix(seen, red, blood * 0.9), 1.0);
}
