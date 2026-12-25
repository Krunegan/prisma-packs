// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Where the clouds are, kept in the state buffer by 02_state.frag.

	The cloud map's offset is moved every frame by that frame's wind, so a
	change of speed (a storm coming, the Wind option) changes how fast the
	clouds drift on from where they are. (An offset of time x speed would
	instead jump them along the whole way travelled since the game started.)

	Each session starts from a seed of its own (the moment the pack's first
	frame came, the time of day, where the camera is): the clouds start
	somewhere else, and the dynamic weather at another point of its walk, every time.

	  CLOUD_TEXEL  the offset: rg = whole cells of CLOUD_CELL nodes, ba = the
	               rest (small, so adding a frame's drift stays precise)
	  SEED_TEXEL   r = the seed (0..1), a = 1 once written
*/
#ifndef VERDIGRIS_DRIFT
#define VERDIGRIS_DRIFT

#include "common.glsl"

const ivec2 CLOUD_TEXEL = ivec2(6, 0);
const ivec2 SEED_TEXEL = ivec2(6, 1);
const float CLOUD_CELL = 256.0;

// A new seed, 0..1 (the same on every pixel and pass of a frame)
float freshSeed()
{
	vec3 p = prisma.cameraPosition;
	return prismaHash13(vec3(prisma.frameTimeCounter * 61.7, prisma.timeOfDay * 2400.0 + 0.5,
		p.x * 0.37 + p.z * 0.61 + p.y * 0.13));
}

bool driftReady()
{
	return texelFetch(state, SEED_TEXEL, 0).a > 0.0;
}

// This session's seed, 0..1
float sessionSeed()
{
	vec4 s = texelFetch(state, SEED_TEXEL, 0);
	return s.a > 0.0 ? s.r : freshSeed();
}

// Where the clouds start: up to 4000 nodes either way
vec2 cloudStart(float seed)
{
	return (vec2(hash11(seed * 7919.0 + 1.3), hash11(seed * 6271.0 + 4.7)) * 2.0 - 1.0) * 4000.0;
}

// The offset of the cloud map (nodes)
vec2 cloudOffset()
{
	vec4 c = texelFetch(state, CLOUD_TEXEL, 0);
	return driftReady() ? c.rg * CLOUD_CELL + c.ba : cloudStart(freshSeed());
}

// The clouds' wind: faster in a storm
vec2 cloudVelocity(float storm)
{
	return normalize(vec2(1.0, 0.35)) * options.cloud_speed * (1.0 + 1.5 * options.wind + storm);
}

// ---- 02_state.frag -------------------------------------------------------------

// The offset for this frame, moved by `velocity` (nodes per second)
vec4 updateCloudOffset(vec2 velocity)
{
	vec4 c = texelFetch(state, CLOUD_TEXEL, 0);
	vec2 cells = c.rg;
	vec2 rest = c.ba + velocity * clamp(prisma.frameTime, 0.0, 0.25);
	if (!driftReady()) {
		cells = vec2(0.0);
		rest = cloudStart(freshSeed());
	}
	vec2 carry = floor(rest / CLOUD_CELL);
	return vec4(cells + carry, rest - carry * CLOUD_CELL);
}

vec4 updateSeed()
{
	vec4 s = texelFetch(state, SEED_TEXEL, 0);
	return s.a > 0.0 ? s : vec4(freshSeed(), 0.0, 0.0, 1.0);
}

#endif
