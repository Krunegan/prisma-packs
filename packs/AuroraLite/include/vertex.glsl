// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#include "common.glsl"
#include "link.glsl"

// Luanti darkens the sides of nodes by where they look
float sideShade(vec3 n)
{
	n *= n;
	float all = n.x + n.y + n.z;
	return all < 0.01 ? 1.0 : dot(n, vec3(0.67082, 1.0, 0.83666));
}

// Its vertices have half of the brighter light of the two banks times the
// node's own colour; and in a, the part of it that the sky has over the lamps
void tellPixels(vec4 colour, float shade)
{
	float peak = mostOf(colour.rgb);
	vec3 hue = peak > 0.002 ? colour.rgb / peak : vec3(1.0);
	// How dark the colour itself is can't be told from how dark the place is:
	// the greens of biomes have about 0.78
	float level = mix(0.78, 1.0, smoothstep(0.50, 0.95, leastOf(hue)));
	ownColour = hue * level;
	float light = min(2.0 * peak / (level * shade), 1.0);
	// Where lamps are as bright, there is no telling how much sky there is; but
	// out in the open there is no doubt
	float sky = min(colour.a * mix(4.0, 14.0, smoothstep(0.75, 0.95, light)), 1.0);
	banks = vec2(light * sky, light * (1.0 - colour.a));
}
