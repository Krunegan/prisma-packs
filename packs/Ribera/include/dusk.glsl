// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
float duskNow(float sunY) { return exp(-sunY * sunY * 20.0) * smoothstep(-0.24, -0.06, sunY); }

vec3 tinted(vec3 light, vec3 hue, float much) { return mix(light, hue / grey(hue) * grey(light), much); }

// Gold by the sun, rose around, violet and blue above
vec3 duskSky(vec3 light, vec3 d, vec3 sun, float dusk)
{
	float s = 0.5 + 0.5 * dot(normalize(d.xz + 1e-4), normalize(sun.xz + 1e-4));
	vec3 low = mix(vec3(1.12, 0.72, 0.98), vec3(1.75, 0.82, 0.30), s * s * s);
	vec3 hue = mix(low, mix(vec3(1.10, 0.66, 1.05), vec3(1.65, 0.70, 0.66), s), smoothstep(0.02, 0.20, d.y));
	hue = mix(hue, vec3(0.42, 0.62, 1.60), smoothstep(0.16, 0.62, d.y));
	return tinted(light, hue, dusk * 0.90);
}
