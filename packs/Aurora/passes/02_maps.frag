// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	The noise and the state (maps.glsl), kept between frames: the camera under
	the water surface, where the clouds are (drift.glsl), whether the light has
	jumped, how strong it is, and whether the camera has looked around. The
	exposure is 55_exposure.frag's.
*/
#prisma target maps
#include "atmosphere.glsl"
#include "drift.glsl"

/*
	The noise (common.glsl): 257 x 257, the last row and column repeat the
	first. r: lattice value; g: r at (+37, +17), the next z-slice; b: 2D noise.
*/
float lattice(ivec2 p, float seed)
{
	p = p & 255;
	return hash12(vec2(p) + vec2(0.37, 0.71) + seed * 157.0);
}

/*
	Under the water surface? In a liquid node the camera floats if a water
	surface is at or just below the eyes (seen this frame, or the last one
	seen); otherwise it is under. WATER_TEXEL has it, with the height of the
	last surface.
*/

vec4 cameraSubmerged()
{
	vec4 previous = stateAt(WATER_TEXEL);
	float best = 1e9;
	float surface = 0.0;
	for (int y = 0; y < 12; y++)
		for (int x = 0; x < 16; x++) {
			vec2 uv = (vec2(float(x), float(y)) + 0.5) / vec2(16.0, 12.0);
			if (!waterSurface(uv))
				continue;
			float d = texture(depthTex, uv).r;
			if (isSky(d))
				continue;
			vec3 p = playerPosition(uv, d);
			float h = length(p.xz);
			if (h < 4.0 && h < best) {
				best = h;
				surface = p.y + prisma.cameraPosition.y;
			}
		}
	bool seen = best < 1e8;
	bool known = seen || previous.a > 0.5;
	float level = seen ? surface : previous.g * 16.0 + previous.b;
	float y = prisma.cameraPosition.y;
	float under = 0.0;
	if (inLiquidNode()) {
		// Floating: a surface at or just below the eyes; anything else is under
		bool atEyes = level <= y + 0.05 && level > y - 1.0;
		bool floating = seen ? (best < 2.5 && atEyes) : (known && atEyes);
		under = floating ? 0.0 : 1.0;
	}
	float whole = floor(level / 16.0);
	return vec4(under, whole, level - whole * 16.0, known ? 1.0 : 0.0);
}

// The hour was set, or the sun gave way to the moon: a = frames since then
vec4 updateSun()
{
	vec4 before = stateAt(SUN_TEXEL);
	bool jumped = distance(before.rgb, prisma.lightDirection) > 0.05;
	return vec4(prisma.lightDirection, jumped ? 0.0 : min(before.a + 1.0, 1000.0));
}

/*
	Luanti gives Prisma's world grid only what the camera has looked at: where
	it has just appeared there are holes, and light comes in by them. So light
	goes past where Luanti's ends (light.glsl) only near daylight:
	r: a bit for each of eight ways looked at since the camera got here
	g: how much the light may go on
	b: daylight has been on screen for a while. Little by little, because the
	   sky also shows while Luanti loads the nodes around
	a: how far the camera has gone since it saw daylight
*/
bool daylightSeen()
{
	for (int y = 0; y < 12; y++)
		for (int x = 0; x < 16; x++) {
			vec2 uv = (vec2(float(x), float(y)) + 0.5) / vec2(16.0, 12.0);
			if (isSky(texture(depthTex, uv).r) || gbufferSkyLight(uv) > 0.02)
				return true;
		}
	return false;
}

vec4 lookedAround()
{
	const float FAR = 32.0;
	vec4 before = stateAt(LOOK_TEXEL);
	float gone = length(prisma.cameraPosition - prisma.prevCameraPosition);
	if (gone > 24.0 || before.r < 0.5)
		before = vec4(0.0, 0.0, 0.0, FAR);
	vec3 ahead = (prisma.viewMatrixInverse * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	int ways = int(before.r + 0.5);
	if (length(ahead.xz) > 0.5) {
		// What is well within the sides of the screen
		float wide = cos(max(atan(1.0 / prisma.projectionMatrix[0][0]) - 0.1, 0.4));
		for (int i = 0; i < 8; i++) {
			float angle = float(i) / 8.0 * TAU;
			if (dot(normalize(ahead.xz), vec2(cos(angle), sin(angle))) > wide)
				ways |= 1 << i;
		}
	}
	bool daylight = daylightSeen();
	float went = daylight ? 0.0 : min(before.a + gone, FAR);
	// (steps that a half float can hold at any frame rate)
	float lasts = daylight ? max(prisma.frameTime * 0.1, 5e-4) : -max(prisma.frameTime * 0.2, 5e-4);
	lasts = saturate(before.b + lasts);
	bool open = daylight || lasts > 0.0 || (ways == 255 && went < 16.0);
	float on = saturate(before.g + prisma.frameTime * (daylight ? 5.0 : open ? 0.7 : -1.5));
	return vec4(float(ways), on, lasts, went);
}

void main()
{
	ivec2 p = ivec2(gl_FragCoord.xy);
	if (inside(p, NOISE_TEXELS)) {
		fragColor = vec4(lattice(p, 0.0), lattice(p + ivec2(NOISE_SLICE), 0.0), lattice(p, 1.0), 1.0);
		return;
	}
	ivec2 texel = p - STATE_AT;
	if (!inside(texel, STATE_TEXELS) || texel == EXPOSURE_TEXEL)
		fragColor = texelFetch(maps, p, 0);
	else if (texel == CLOUD_TEXEL || texel == REST_TEXEL)
		fragColor = updateCloudOffset(cloudVelocity(), texel == REST_TEXEL);
	else if (texel == SEED_TEXEL)
		fragColor = updateSeed();
	else if (texel == SUN_TEXEL)
		fragColor = updateSun();
	else if (texel == LIGHT_TEXEL)
		fragColor = vec4(sunOnGround(atmosState()), 1.0);
	else if (texel == LOOK_TEXEL)
		fragColor = lookedAround();
	else if (texel == WATER_TEXEL)
		fragColor = cameraSubmerged();
	else
		fragColor = vec4(0.0);
}
