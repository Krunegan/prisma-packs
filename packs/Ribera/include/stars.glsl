// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
vec4 dice(vec3 p)
{
	uvec3 q = uvec3(ivec3(p) + 4096) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint h = (q.x ^ q.y ^ q.z) * 1597334673u;
	uvec4 r = h * uvec4(1u, 48271u, 2246822519u, 3266489917u);
	r ^= r >> 15;
	return vec4(r) / 4294967295.0;
}

// One star at most in each cell of a cube around the camera, as wide as a pixel
vec3 starsIn(vec3 d, float cells, float rare, float wide)
{
	vec3 a = abs(d);
	float face = a.x > a.y && a.x > a.z ? 0.0 : a.y > a.z ? 1.0 : 2.0;
	vec3 t = face < 0.5 ? d.yzx : face < 1.5 ? d.zxy : d;
	vec2 p = t.xy / abs(t.z) * cells, c = floor(p);
	vec4 r = dice(vec3(c, face * 2.0 + step(0.0, t.z) + cells * 7.0));
	if (r.x > rare)
		return vec3(0.0);
	float bright = r.x / rare;
	bright = 0.10 + 0.9 * bright * bright * bright * bright * bright;
	vec2 o = (p - c - 0.2 - r.yz * 0.6) / cells;
	float twinkle = 1.0 + 0.22 * sin(prisma.frameTimeCounter * (1.5 + r.w * 3.0) + r.y * 40.0);
	return mix(vec3(1.0, 0.80, 0.58), vec3(0.66, 0.80, 1.0), smoothstep(0.1, 0.55, r.w)) * exp(-dot(o, o) / (wide * wide)) * bright * twinkle;
}

// It turns with the sun
vec3 starSky(vec3 d, vec3 sun)
{
	vec3 up = normalize(vec3(-sun.y, sun.x, 0.0) + vec3(0.0, 1e-5, 0.0));
	vec3 s = normalize(vec3(dot(d, normalize(vec3(sun.xy, 0.0) + vec3(1e-5, 0.0, 0.0))), dot(d, up), d.z));
	s = vec3(s.x, s.y * 0.829 - s.z * 0.559, s.y * 0.559 + s.z * 0.829);
	const vec3 POLE = vec3(0.36, 0.48, 0.80);
	float off = dot(s, POLE);
	vec3 along = normalize(cross(POLE, vec3(0.0, 1.0, 0.0)));
	vec2 q = vec2(atan(dot(s, along), dot(s, cross(POLE, along))) / 6.2831853 * 2.0, off * 0.9);
	float dust = drift2(q * vec2(1.0, 0.8)).y, fine = drift2(q * vec2(3.0, 2.4) + 0.3).z;
	float band = exp(-off * off * 22.0) * smoothstep(0.25, 0.75, dust * 0.65 + fine * 0.35 + 0.08);
	band *= 1.0 - 0.75 * exp(-pow(off + (fine - 0.5) * 0.22, 2.0) * 500.0) * smoothstep(0.35, 0.6, dust);
	float wide = max(1.5 * prisma.texelSize.y / prisma.projectionMatrix[1][1], 0.0009);
	vec3 light = starsIn(s, 26.0, 0.42, wide * 1.25) * 1.6 + starsIn(s, 70.0, 0.20 + 0.5 * band, wide) * 0.5;
	return light + mix(vec3(0.45, 0.55, 0.95), vec3(0.95, 0.78, 0.72), smoothstep(0.35, 0.95, band)) * band * 0.085;
}

// rgb: its light, a: how much it hides behind it
vec4 moonDisc(vec3 d, vec3 moon)
{
	const float WIDE = 0.026;
	vec3 side = normalize(cross(moon, vec3(0.0, 0.0, 1.0)) + vec3(0.0, 1e-5, 0.0)), over = cross(side, moon);
	vec2 p = vec2(dot(d, side), dot(d, over)) / WIDE;
	float r = length(p), pixel = 2.0 * prisma.texelSize.y / (prisma.projectionMatrix[1][1] * WIDE);
	if (dot(d, moon) < 0.0 || r > 1.0 + pixel)
		return vec4(0.0);
	vec2 q = p * (1.0 + 0.25 * r * r) * 0.055 + vec2(0.31, 0.62);
	float seas = smoothstep(0.42, 0.62, drift2(q).y), spots = drift2(q * 3.0).z;
	vec3 c = mix(vec3(1.0, 0.98, 0.93), vec3(0.50, 0.54, 0.62), seas * 0.75) * mix(0.82, 1.12, spots);
	return vec4(c * (1.0 - 0.28 * r * r * r), smoothstep(1.0 + pixel, 1.0 - pixel, r));
}
