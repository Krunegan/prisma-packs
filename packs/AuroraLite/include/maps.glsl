// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// Where things are in the buffer `maps` (01_maps.comp)
#ifndef LITE_MAPS
#define LITE_MAPS

const vec2 MAPS_SIZE = vec2(450.0, 272.0);
const int NOISE_SIDE = 257;
const ivec2 DOME_AT = ivec2(258, 0), SHADE_AT = ivec2(258, 130), STATE_AT = ivec2(258, 200);
const int DOME_SIDE = 128, SHADE_SIDE = 64;
const float SHADE_WIDE = 512.0; // nodes

const int STATE_COUNT = 20;
const int BEGIN = 0;    // r: the sky has jumped, make it whole; g: there is a sun; b: frame; a: 1 = written
const int SUNLIT = 1;   // the sun on what faces it; a: how much shadows count
const int FILL_UP = 2;  // the sky on what looks up,
const int FILL_DOWN = 3; // and down
const int AIR_SKY = 4;  // light of the sky in the air; a: haze
const int AIR_SUN = 5;  // of the sun; a: mist
const int EYE = 6;      // r: exposure; g: how open the sky is at the eye; a: 1 = known
const int AUREOLE = 7;  // tight glow around the sun; a: night
const int DISC = 8;     // the sun's disc; a: overcast
const int ANCHOR = 9;   // where each of the three skies of clouds was seen from (three)
const int HEIGHTS = 12; // and how high
const int CLOUD = 13;   // how far the wind has moved them: 256 nodes, eighths
const int REST = 14;
const int SEED = 15;
const int LAST_SUN = 16; // a: frames since it jumped
const int LAST_PLACE = 17;

vec4 stateAt(int i)
{
	return texelFetch(maps, STATE_AT + ivec2(i, 0), 0);
}

// Smooth value noise, 0..1, with one fetch each
float vnoise3(vec3 x)
{
	vec3 p = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	vec2 cell = mod(p.xy + vec2(37.0, 17.0) * p.z, 256.0);
	vec2 rg = textureLod(maps, (cell + f.xy + 0.5) / MAPS_SIZE, 0.0).rg;
	return mix(rg.x, rg.y, f.z);
}

float vnoise2(vec2 x)
{
	vec2 p = floor(x), f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(maps, (mod(p, 256.0) + f + 0.5) / MAPS_SIZE, 0.0).b;
}

// The dome by the angle from the sun around the horizon and by height, closer
// together where there is more to see
vec3 domeTowards(vec3 dir)
{
	vec2 sun = normalize(prisma.sunDirection.xz + vec2(1e-4, 0.0));
	float c = clamp(dot(dir.xz, sun) / max(length(dir.xz), 1e-4), -1.0, 1.0);
	vec2 at = vec2(sqrt(acos(c) / 3.14159265), 0.5 + 0.5 * sign(dir.y) * sqrt(abs(dir.y)));
	return textureLod(maps, (vec2(DOME_AT) + 0.5 + at * float(DOME_SIDE - 1)) / MAPS_SIZE, 0.0).rgb;
}

vec3 domeDirection(vec2 at)
{
	vec2 sun = normalize(prisma.sunDirection.xz + vec2(1e-4, 0.0));
	float around = at.x * at.x * 3.14159265, v = at.y * 2.0 - 1.0, y = sign(v) * v * v;
	vec2 flat_ = (cos(around) * sun + sin(around) * vec2(-sun.y, sun.x)) * sqrt(max(1.0 - y * y, 0.0));
	return vec3(flat_.x, y, flat_.y);
}

// How open the sky is at a place (absolute), as far as the grid knows
float skyThere(vec3 world)
{
	float use = options.colored_light ? worldFade(world) * smoothstep(100.0, 200.0, prisma.worldAge) : 0.0;
	return use > 0.0 ? mix(1.0, smoothstep(0.02, 0.25, worldSample(sunField, world).a), use) : 1.0;
}

// How much sun the clouds let through to a place (player space)
float cloudShade(vec3 place)
{
	vec3 to = prisma.lightDirection;
	vec2 at = (place.xz - to.xz * (place.y / max(to.y, 0.12))) / SHADE_WIDE + 0.5;
	at = clamp(at, 0.0, 1.0) * float(SHADE_SIDE - 1);
	return textureLod(maps, (vec2(SHADE_AT) + 0.5 + at) / MAPS_SIZE, 0.0).r;
}

#endif
