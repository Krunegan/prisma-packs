// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma target maps
#prisma fallback
// 01_maps.comp for graphics without compute shaders
#include "maps_made.glsl"

void main()
{
	ivec2 p = ivec2(gl_FragCoord.xy), dome = p - DOME_AT, shade = p - SHADE_AT, state = p - STATE_AT;
	fragColor = texelFetch(maps, p, 0);
	if (p.x < NOISE_SIDE && p.y < NOISE_SIDE) {
		if (fragColor.a < 0.5)
			fragColor = noiseMade(p);
		return;
	}
	if (all(greaterThanEqual(shade, ivec2(0))) && all(lessThan(shade, ivec2(SHADE_SIDE)))) {
		fragColor = shadeMade(shade);
		return;
	}
	bool inDome = all(greaterThanEqual(dome, ivec2(0))) && all(lessThan(dome, ivec2(DOME_SIDE)));
	if (!inDome && (state.y != 0 || state.x < 0 || state.x >= STATE_COUNT))
		return;
	for (int i = 0; i < STATE_COUNT; i++)
		kept[i] = stateAt(i);
	Atmos a = atmosState();
	makeState(a);
	fragColor = inDome ? domeMade(a, dome) : next[state.x];
}
