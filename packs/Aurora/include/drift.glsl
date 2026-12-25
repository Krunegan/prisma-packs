// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Where the clouds are, kept in the state (maps.glsl) by 02_maps.frag.

	The cloud map's offset is moved every frame by that frame's wind, so a
	change of speed (a storm coming, the Wind option) changes how fast the
	clouds drift on from where they are. (An offset of time x speed would
	instead jump them along the whole way travelled since the game started.)

	Each session starts from a seed of its own (the moment the pack's first
	frame came, the time of day, where the camera is): the clouds start
	somewhere else, every time.

	  CLOUD_TEXEL  the offset: rg = whole cells of CLOUD_CELL nodes, ba =
	               whole eighths of a node
	  REST_TEXEL   rg = the rest (small, so adding a frame's drift stays precise)
	  SEED_TEXEL   r = the seed (0..1), a = 1 once written
*/
#ifndef AURORA_DRIFT
#define AURORA_DRIFT

#include "common.glsl"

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
	return stateAt(SEED_TEXEL).a > 0.0;
}

// This session's seed, 0..1
float sessionSeed()
{
	vec4 s = stateAt(SEED_TEXEL);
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
	vec4 c = stateAt(CLOUD_TEXEL);
	return driftReady() ? c.rg * CLOUD_CELL + (c.ba / 8.0 + stateAt(REST_TEXEL).rg) : cloudStart(freshSeed());
}

// The clouds' wind
vec2 cloudVelocity()
{
	return WIND_DIR * options.cloud_speed;
}

// ---- 02_maps.frag -------------------------------------------------------------

// The offset for this frame, moved by `velocity` (nodes per second): what
// goes in CLOUD_TEXEL, or in REST_TEXEL
vec4 updateCloudOffset(vec2 velocity, bool rest)
{
	vec4 c = stateAt(CLOUD_TEXEL);
	vec2 cells = c.rg;
	vec2 eighths = c.ba;
	vec2 left = stateAt(REST_TEXEL).rg + velocity * clamp(prisma.frameTime, 0.0, 0.25);
	if (!driftReady()) {
		cells = vec2(0.0);
		eighths = vec2(0.0);
		left = cloudStart(freshSeed());
	}
	vec2 carry = floor(left * 8.0);
	left -= carry / 8.0;
	eighths += carry;
	carry = floor(eighths / (CLOUD_CELL * 8.0));
	return rest ? vec4(left, 0.0, 1.0) : vec4(cells + carry, eighths - carry * CLOUD_CELL * 8.0);
}

vec4 updateSeed()
{
	vec4 s = stateAt(SEED_TEXEL);
	return s.a > 0.0 ? s : vec4(freshSeed(), 0.0, 0.0, 1.0);
}

#endif
