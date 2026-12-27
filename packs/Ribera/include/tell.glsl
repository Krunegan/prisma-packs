// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// Luanti's vertex colour: half the light of the place times the node's colour,
// and in alpha how much of it is the sky's
#include "colour.glsl"
#include "noise.glsl"
#include "hour.glsl"
#include "clouds.glsl"
#include "link.glsl"

void tellPixels(vec4 c, float side, vec3 world)
{
	float peak = most(c.rgb);
	vec3 hue = peak > 0.002 ? c.rgb / peak : vec3(1.0);
	float own = mix(0.8, 1.0, smoothstep(0.5, 0.95, min(hue.r, min(hue.g, hue.b))));
	dye = hue * own;
	float light = min(2.0 * peak / (own * side), 1.0);
	banks = vec2(light * min(c.a * mix(3.0, 12.0, smoothstep(0.7, 0.95, light)), 1.0), light * (1.0 - c.a));
	sunny = cloudShade(world);
}

float sideShade(vec3 n)
{
	n = n * n * vec3(1.0, sign(n.y), 1.0);
	float all = dot(abs(n), vec3(1.0));
	return all < 0.01 ? 1.0 : (abs(n.x) * 0.67082 + (n.y < 0.0 ? 0.447213 : 1.0) * abs(n.y) + abs(n.z) * 0.83666) / all;
}
