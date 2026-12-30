// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// Aurora's clouds. They are three times as big and as far, which looks the same
// from the ground: CLOUD_SCALE turns nodes into lengths in here
#ifndef LITE_CLOUDS
#define LITE_CLOUDS
#include "common.glsl"
#include "cloudmap.glsl"

const float SIGMA = 0.08;

float fbm2(vec2 p, int octaves)
{
	const mat2 turn = mat2(0.80, 0.60, -0.60, 0.80);
	float f = 0.0, w = 0.5, all = 0.0;
	for (int i = 0; i < octaves; i++) {
		f += w * vnoise2(p);
		all += w;
		p = turn * p * 2.07 + 13.7;
		w *= 0.5;
	}
	return f / all;
}

float fbm3(vec3 p, int octaves)
{
	float f = 0.0, w = 0.5, all = 0.0;
	for (int i = 0; i < octaves; i++) {
		f += w * vnoise3(p);
		all += w;
		p = p * 2.13 + vec3(17.1, 31.7, 7.3);
		w *= 0.5;
	}
	return f / all;
}

// `at`: with the wind in it
float cloudCover(vec2 at, int octaves)
{
	vec2 p = at / (1150.0 * options.cloud_size);
	float n = fbm2(p, 3) * 0.58 + fbm2(p * 4.1 + 11.0, octaves) * 0.42;
	float least = mix(0.70, 0.28, options.cloud_cover);
	return smoothstep(least, least + 0.16, n);
}

float cloudDensity(vec3 p, int detail)
{
	float h = (p.y - CLOUD_LOW) / CLOUD_THICK;
	if (h <= 0.0 || h >= 1.0)
		return 0.0;
	float m = cloudCover(p.xz, detail > 1 ? 2 : 1);
	if (m <= 0.001)
		return 0.0;
	// Taller further in; flat below and round on top
	float top = mix(0.3, 1.0, m);
	float d = m * smoothstep(0.0, 0.05, h) * (1.0 - smoothstep(top * 0.4, top, h));
	if (d <= 0.001)
		return 0.0;
	vec3 q = vec3(p.x * 1.02, p.y - prisma.frameTimeCounter * 0.1, p.z * 1.02) / (75.0 * options.cloud_size);
	float n = fbm3(q, detail);
	float erosion = mix(n, 1.0 - abs(n * 2.0 - 1.0), 0.5) * mix(0.75, 0.55, h);
	d = unit((d - erosion) / max(1.0 - erosion, 0.05));
	return d * smoothstep(0.0, 0.12, d + 0.04);
}

float cloudDepth(vec3 p, vec3 to, float jitter)
{
	float depth = 0.0, stride = CLOUD_THICK * 0.06, t = stride * (0.5 + 0.5 * jitter);
	for (int i = 0; i < CLOUD_LIGHT_STEPS; i++) {
		depth += cloudDensity(p + to * t, 2) * stride;
		stride *= 1.7;
		t += stride;
	}
	return depth * SIGMA;
}
#endif
