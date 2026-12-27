// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// Round heaps of cloud with a flat base, in their place in the world. Lengths in km
const float LOW = 1.15, HIGH = 2.45, NODE = 0.002;

// How deep inside a cloud the column is: 0 at its rim
float cloudCover(vec2 p)
{
	float t = prisma.frameTimeCounter;
	vec3 at = hourClouds().xyz;
	float n = drift2((p + at.xy + t * vec2(0.0026, 0.0016)) / 58.0).x * 0.52 + drift2((p + at.yz + t * vec2(-0.0012, 0.0034)) / 26.0).x * 0.26
		+ drift2((p + at.zx + t * vec2(0.0040, -0.0010)) / 170.0).x * 0.22;
	return (n - mix(0.93, 0.36, options.clouds) + 0.03 * sin(at.x * 5.0 + t * 0.005)) * 4.2;
}

#ifdef CLOUDS_SEEN
vec2 puff(vec3 p)
{
	p = fract(p);
	float s = p.y * 64.0 - 0.5, a = floor(s);
	vec2 i = mod(vec2(a, a + 1.0), 64.0), f = 1.0 + p.xz * 64.0;
	vec2 one = textureLod(puffs, (vec2(mod(i.x, 8.0), floor(i.x / 8.0)) * 66.0 + f) / 528.0, 0.0).rg;
	vec2 two = textureLod(puffs, (vec2(mod(i.y, 8.0), floor(i.y / 8.0)) * 66.0 + f) / 528.0, 0.0).rg;
	return mix(one, two, s - a);
}

float cloudAt(vec3 p, float cover, bool near)
{
	float h = (p.y - LOW) / (HIGH - LOW);
	if (cover < -0.45 || h < 0.0 || h > 1.0)
		return 0.0;
	float body = min(cover, 1.0) - 1.05 * h * h - 0.55 * pow(max(1.0 - h * 7.0, 0.0), 2.0);
	if (body < -0.45)
		return 0.0;
	vec2 b = puff((p + hourClouds().yzx + prisma.frameTimeCounter * vec3(0.0026, -0.0022, 0.0016)) * vec3(0.42, 0.55, 0.42));
	body += (b.x * 0.72 + b.y * 0.28 - 0.62) * mix(0.55, 1.15, smoothstep(0.0, 0.35, h));
	if (near && body > -0.30 && body < 0.9) {
		vec2 f = puff(p * vec3(1.55, 1.9, 1.55) + hourClouds().zxy), g = puff(p * 4.3 + 0.57);
		body += (f.x * 0.55 + f.y * 0.45 - 0.62) * 0.62 + (g.x * 0.5 + g.y * 0.5 - 0.62) * 0.26;
	}
	return smoothstep(0.0, 0.08, body);
}

vec4 cloudsSeen(vec3 d, vec3 toward, vec3 beam, vec3 above, vec3 below, float dither, int N)
{
	if (d.y < 0.015)
		return vec4(0.0);
	vec3 from = vec3(prisma.cameraPosition.x, clamp(prisma.cameraPosition.y, 0.0, 500.0), prisma.cameraPosition.z) * NODE;
	float t0 = (LOW - from.y) / d.y, t1 = min((HIGH - from.y) / d.y, t0 + 7.0), wide = (t1 - t0) / float(N) * 1.7, t = t0 + wide * dither;
	float c = dot(d, toward);
	float phase = 0.0796 * mix(0.91 / pow(1.09 - 0.6 * c, 1.5), 0.36 / pow(1.64 - 1.6 * c, 1.5), 0.35);
	vec3 light = vec3(0.0);
	float clear_ = 1.0;
	int fine = 0;
	for (int i = 0; i < N && clear_ > 0.02 && t < t1; i++) {
		vec3 p = from + d * t;
		float here = cloudAt(p, cloudCover(p.xz), true), step_ = fine > 0 ? wide * 0.3 : wide;
		if (here > 0.0 && fine == 0) {
			t -= wide * 0.7;
			fine = 5;
			continue;
		}
		fine = here > 0.0 ? 5 : max(fine - 1, 0);
		t += step_;
		if (here <= 0.0)
			continue;
		float shade = 0.0, s = 0.045;
		for (int k = 0; k < 3; k++) {
			vec3 q = p + normalize(toward + vec3(0.0, 0.15, 0.0)) * s;
			shade += cloudAt(q, cloudCover(q.xz), k == 0) * s;
			s *= 2.4;
		}
		float h = clamp((p.y - LOW) / (HIGH - LOW), 0.0, 1.0);
		vec3 lit = beam * (exp(-shade * 15.0) * (phase * 3.4 + 0.17) + exp(-shade * 3.6) * 0.13)
			+ above * mix(0.26, 0.70, smoothstep(0.0, 0.6, h)) * (0.62 + 0.76 * drift2(p.xz * 0.09).z) + below * (1.0 - h);
		float keep = exp(-here * 26.0 * step_);
		light += clear_ * (1.0 - keep) * lit;
		clear_ *= keep;
	}
	return vec4(light, 1.0 - clear_) * smoothstep(0.02, 0.10, d.y);
}
#endif

// How much sun a place gets between the clouds
float cloudShade(vec3 world)
{
	vec2 p = world.xz * NODE + prisma.lightDirection.xz / max(prisma.lightDirection.y, 0.2) * (LOW + 0.1);
	return mix(1.0, 0.25, smoothstep(-0.15, 0.45, cloudCover(p)));
}
