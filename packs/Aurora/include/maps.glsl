// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Where things are in the buffer `maps`: the noise, the sky map, the state
	and the last level of the bloom. Each pass that writes some of them copies
	the others.
*/
#ifndef AURORA_MAPS
#define AURORA_MAPS

const vec2 MAPS_SIZE = vec2(450.0, 272.0);
const ivec2 NOISE_TEXELS = ivec2(257, 257);  // at (0, 0)
const ivec2 SKYMAP_AT = ivec2(258, 0);
const ivec2 SKYMAP_TEXELS = ivec2(192, 192);
const ivec2 STATE_AT = ivec2(258, 200);
const ivec2 STATE_TEXELS = ivec2(4, 2);
const ivec2 BLOOM_AT = ivec2(258, 203);
const ivec2 BLOOM_MOST = ivec2(192, 69);

/*
	The state's texels. Half floats: whole numbers are exact up to 2048, so
	big values are kept in parts.
*/
const ivec2 EXPOSURE_TEXEL = ivec2(0, 0);  // r = the eye's exposure, a = 1 once there is one
const ivec2 WATER_TEXEL = ivec2(1, 0);     // r = under the surface, g * 16 + b = its height, a = 1 if known
const ivec2 CLOUD_TEXEL = ivec2(2, 0);     // where the clouds are (drift.glsl)
const ivec2 REST_TEXEL = ivec2(0, 1);      // and the rest of it
const ivec2 SEED_TEXEL = ivec2(1, 1);      // r = this session's seed (0..1), a = 1 once written
const ivec2 SUN_TEXEL = ivec2(2, 1);       // rgb = where the light came from, a = frames since it jumped
const ivec2 LOOK_TEXEL = ivec2(3, 1);      // g = how much light goes past where Luanti's ends; the rest, in 02_maps.frag
const ivec2 LIGHT_TEXEL = ivec2(3, 0);     // rgb = the sun's (or moon's) light on the ground (sunOnGround())

bool inside(ivec2 texel, ivec2 size)
{
	return all(greaterThanEqual(texel, ivec2(0))) && all(lessThan(texel, size));
}

// The last level of the bloom: 1/32 of the screen
ivec2 bloomTexels()
{
	return clamp(ivec2(floor(prisma.viewSize / 32.0 + 0.5)), ivec2(1), BLOOM_MOST);
}

vec4 stateAt(ivec2 texel)
{
	return texelFetch(maps, STATE_AT + texel, 0);
}

#endif
