// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#ifndef LITE_COMMON
#define LITE_COMMON
#include "quality.glsl"
#include "maps.glsl"

const float PI = 3.14159265;
const float TAU = 6.28318531;
const vec3 TORCH = vec3(1.00, 0.56, 0.24);
const vec2 WIND_DIR = vec2(0.94, 0.33);

// The picture keeps the square root of the light; the last pass gives it the
// screen's curve
vec3 toLight(vec3 c) { c = max(c, 0.0); return c * c; }
vec3 toPicture(vec3 c) { return sqrt(max(c, 0.0)); }
// A colour of Luanti's (sRGB) as light
vec3 textureLight(vec3 c) { return c * (c * (c * 0.305306 + 0.682171) + 0.012523); }

float greyOf(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
float mostOf(vec3 c) { return max(c.r, max(c.g, c.b)); }
float leastOf(vec3 c) { return min(c.r, min(c.g, c.b)); }
vec3 evenly(vec3 c) { return c / max(greyOf(c), 1e-5); }
float unit(float x) { return clamp(x, 0.0, 1.0); }

// Henyey-Greenstein
float hgPhase(float c, float g)
{
	float x = max(1.0 + g * g - 2.0 * g * c, 1e-4);
	return (1.0 - g * g) / (4.0 * PI * x * sqrt(x));
}

bool eyeInLiquid() { return prisma.liquidColor.a > 0.001; }

#endif
