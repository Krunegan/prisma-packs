// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	The End of Mineclonia and VoxeLibre (Prisma 1.3): a storm turns around the
	island of the dragon, with a light in its eye that throws the shadows
	outwards; far from it, a dark mist that lightning lights from within.
	Prisma knows the place by the sky box of those games ([places.*] in
	pack.toml), which neither their Nether nor other realms have.
*/
#ifndef AURORA_THE_END
#define AURORA_THE_END

#include "common.glsl"

#ifdef PRISMA_PLACES
bool inEnd() { return prisma.place != 0; }
// Mineclonia's own terrain generator has its End higher
float endGround() { return prisma.place == PLACE_THE_END ? -27003.0 : -26810.0; }
#else
bool inEnd() { return false; }
float endGround() { return 0.0; }
#endif

const float EYE_HEIGHT = 170.0;      // of its light over the ground, as light_at in pack.toml
const float STORM_REACH = 400.0;     // from the axis to where it ends
const float END_FAR = 900.0;
const float STORM_SIGMA = 0.050;     // extinction per node at full density

const vec3 EYE_LIGHT = vec3(0.83, 0.84, 1.16);
const vec3 EYE_CORE = vec3(0.36, 0.70, 1.30);  // the sky at the top of the eye
const vec3 STORM_SHADE = vec3(0.036, 0.034, 0.088);
const vec3 VOID_SHADE = vec3(0.0062, 0.0098, 0.0245);
const vec3 LIGHTNING = vec3(1.0, 0.96, 0.97);
const vec3 LIGHTNING_MIST = vec3(0.46, 0.35, 0.60);

// From the middle of the island, on its ground
vec3 endPoint(vec3 world)
{
	return world - vec3(0.0, endGround(), 0.0);
}

// 1 around the island of the dragon, 0 among the outer ones
float nearStorm(vec3 p)
{
	return 1.0 - smoothstep(STORM_REACH * 0.8, STORM_REACH * 1.4, length(p.xz));
}

// On top of one of the ten towers, where the crystals are
bool onTower(vec3 p)
{
	float turn = round(atan(p.z, p.x) / (TAU * 0.1)) * TAU * 0.1;
	return p.y > 4.0 && length(p.xz - 43.0 * vec2(cos(turn), sin(turn))) < 2.4;
}

// ---- The storm --------------------------------------------------------------------

// Wide over the ground, closing above the towers, with a hole at the top
float eyeRadius(float y)
{
	float low = mix(96.0, 158.0, smoothstep(-12.0, 62.0, y));
	return mix(low, 62.0, smoothstep(85.0, 240.0, y)) + 90.0 * smoothstep(300.0, 460.0, y);
}

// Noise wound around the axis: turned more the farther in, it comes out in long arms
vec3 stormWound(vec3 p)
{
	float turn = 3.0 * log(length(p.xz) + 40.0) + p.y * 0.0060 - prisma.frameTimeCounter * 0.022;
	float c = cos(turn), s = sin(turn);
	return vec3(c * p.x - s * p.z, p.y * 1.25 - prisma.frameTimeCounter * 0.8, s * p.x + c * p.z);
}

// x = density, y = the noise there, for the light
vec2 storm(vec3 p, int octaves)
{
	float r = length(p.xz);
	if (r > STORM_REACH || p.y > 520.0)
		return vec2(0.0);
	vec3 q = stormWound(p);
	float n = fbm3(q / 74.0, octaves);
	float arms = vnoise3(q / 190.0 + 7.3);
	float wall = smoothstep(-6.0, 40.0, r - eyeRadius(p.y) + (n - 0.5) * 120.0);
	// Ruffled where the light comes in
	if (octaves > 2 && p.y > 60.0)
		n += (vnoise3(q / vec3(11.0, 8.0, 11.0)) - 0.5) * 0.16 * smoothstep(60.0, 110.0, p.y);
	float lumps = smoothstep(0.38, 0.62, n * 0.7 + arms * 0.3);
	float d = wall * (0.03 + lumps) * mix(0.03, 1.0, smoothstep(0.34, 0.56, arms));
	// Thin over the ground, so that the land is seen into it; the void below is full of it
	d *= mix(0.22, 1.0, smoothstep(0.0, 60.0, p.y));
	d = max(d, (0.25 + 0.75 * lumps) * smoothstep(-8.0, -60.0, p.y));
	// Thinner outside, where the light within shows through
	d *= mix(1.0, 0.30, smoothstep(190.0, 300.0, r));
	d *= (1.0 - smoothstep(205.0, STORM_REACH, r + (n - 0.5) * 90.0)) * (1.0 - smoothstep(300.0, 500.0, p.y));
	return vec2(d, n);
}

// The light of the eye at `p`, without what is in between
float eyeLight(vec3 p)
{
	vec3 to = vec3(0.0, EYE_HEIGHT, 0.0) - p;
	float d2 = dot(to, to);
	float k = 1.0 + d2 / 17000.0;
	return 1.0 / (k * sqrt(k));
}

// ---- Lightning in the mist of the outer islands ---------------------------------------

const float BOLT_CELL = 170.0;

// Where cell `i` (0..8, around the camera) has its lightning now; w = how strong it is
vec4 lightning(int i, vec3 camera)
{
	vec2 cell = floor(camera.xz / BOLT_CELL) + vec2(float(i % 3), float(i / 3)) - 1.0;
	float h = hash12(cell + 31.7);
	float t = prisma.frameTimeCounter / mix(7.0, 17.0, h) + h * 57.0;
	vec3 where = hash33(vec3(cell, floor(t)) + 0.5);
	float e = fract(t);
	float flicker = 0.62 + 0.38 * vnoise2(vec2(prisma.frameTimeCounter * 9.0, h * 91.0));
	float strong = smoothstep(0.0, 0.05, e) * exp(-1.9 * e) * (1.0 - smoothstep(0.8, 1.0, e)) * flicker;
	vec3 at = vec3((cell.x + where.x) * BOLT_CELL, mix(12.0, 125.0, where.y), (cell.y + where.z) * BOLT_CELL);
	return vec4(at, strong * mix(0.45, 1.3, fract(where.x * 7.0)));
}

// Now and then a whole side of the mist lights up in violet, for some seconds
const float SURGE_CELL = 420.0;

vec4 surge(int i, vec3 camera)
{
	vec2 cell = floor(camera.xz / SURGE_CELL - 0.5) + vec2(float(i & 1), float(i >> 1));
	float h = hash12(cell + 77.1);
	float t = prisma.frameTimeCounter / mix(23.0, 37.0, h) + h * 41.0;
	vec3 where = hash33(vec3(cell, floor(t)) + 9.5);
	float e = fract(t);
	float strong = smoothstep(0.0, 0.10, e) * smoothstep(0.55, 0.22, e);
	strong *= 0.8 + 0.2 * vnoise2(vec2(prisma.frameTimeCounter * 5.0, h * 57.0));
	return vec4((cell.x + where.x) * SURGE_CELL, mix(20.0, 110.0, where.y), (cell.y + where.z) * SURGE_CELL, strong);
}

// Light that a point at `h` nodes from the ray gives to the air along it, up to `far`
float airGlow(float closest, float h, float far)
{
	return (atan((far - closest) / h) + atan(closest / h)) / h;
}

vec3 lightningAlong(vec3 camera, vec3 dir, float dist)
{
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		vec4 bolt = lightning(i, camera);
		vec3 to = bolt.xyz - camera;
		float closest = dot(to, dir);
		float away = length(to - dir * closest);
		float lost = exp(-length(to) * 0.0075) * bolt.w;
		// The cloud around it, in shreds
		vec3 at = camera + dir * clamp(closest, 0.0, dist);
		float shreds = smoothstep(0.35, 0.75, fbm3(at / vec3(26.0, 17.0, 26.0) + float(i), 3));
		sum += LIGHTNING * airGlow(closest, away + 7.0, dist) * lost * shreds * smoothstep(48.0, 6.0, away) * 6.0;
		sum += LIGHTNING_MIST * airGlow(closest, away + 55.0, dist) * lost * 3.2;
	}
	// The mist that a surge lights, in long veils
	vec3 far = (camera + dir * min(dist, 150.0)) / vec3(130.0, 46.0, 130.0);
	float veils = mix(0.35, 1.35, smoothstep(0.30, 0.72, fbm3(far + vec3(0.0, 0.0, prisma.frameTimeCounter * 0.02), 3)));
	for (int i = 0; i < 4; i++) {
		vec4 s = surge(i, camera);
		vec3 to = s.xyz - camera;
		float closest = dot(to, dir);
		float away = length(to - dir * closest);
		sum += LIGHTNING_MIST * airGlow(closest, away + 70.0, dist) * exp(-length(to) * 0.0040) * s.w * veils * 44.0;
	}
	return sum;
}

vec3 lightningOn(vec3 p, vec3 normal, vec3 camera)
{
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		vec4 bolt = lightning(i, camera);
		vec3 to = bolt.xyz - p;
		float d2 = dot(to, to);
		float faces = dot(normal, normal) > 0.0 ? saturate(dot(normal, to) / sqrt(d2) * 0.7 + 0.3) : 0.6;
		sum += mix(LIGHTNING_MIST, LIGHTNING, 0.6) * (bolt.w * faces / (1.0 + d2 / 2400.0));
	}
	for (int i = 0; i < 4; i++) {
		vec4 s = surge(i, camera);
		vec3 to = s.xyz - p;
		sum += LIGHTNING_MIST * (s.w * (0.6 + 0.4 * dot(normal, normalize(to))) * 0.45 / (1.0 + dot(to, to) / 32000.0));
	}
	return sum;
}

// ---- What the eye sees ------------------------------------------------------------------

// Behind it all: the void, and the sky over the eye of the storm
vec3 endSky(vec3 dir)
{
	vec3 p = endPoint(prisma.cameraPosition);
	float near = nearStorm(p);
	vec3 col = VOID_SHADE * mix(0.65, 1.25, smoothstep(0.7, -0.2, dir.y));
	float c = max(dot(dir, normalize(vec3(0.0, 460.0, 0.0) - p)), 0.0);
	col += EYE_CORE * (pow(c, 5.0) * 0.10 + pow(c, 26.0) * 0.95) * near;
	// A few faint stars
	vec3 q = dir * 230.0, cell = floor(q), h = hash33(cell);
	if (h.x > 0.9955)
		col += vec3(0.7, 0.75, 1.0) * smoothstep(0.5, 0.0, length(q - cell - 0.25 - 0.5 * h)) * h.z * h.z * 0.35;
	return col;
}

/*
	The storm and the mist along `dir`: rgb = light, a = transmittance.
*/
vec4 endAlong(vec3 dir, float dist, float jitter, int steps)
{
	vec3 camera = endPoint(prisma.cameraPosition);
	float end = min(dist, END_FAR);
	float T = 1.0, t = 0.0, pace = 1.7;
	vec3 light = vec3(0.0);
	float thick = options.fog_density / 0.0013;
	for (int i = 0; i < steps && t < end; i++) {
		// Longer where there is nothing
		float dt = (7.0 + t * 0.070) * pace * 30.0 / float(steps);
		if (i == 0)
			dt *= jitter + 0.05;
		dt = i == steps - 1 ? end - t : min(dt, end - t);
		vec3 p = camera + dir * (t + dt * (i == 0 ? 0.5 : jitter));
		t += dt;
		float near = nearStorm(p);
		vec2 cloud = near > 0.0 ? storm(p, END_DETAIL) : vec2(0.0);
		pace = cloud.x > 0.02 ? 0.85 : 1.9;
		float mist = 0.0;
		if (near < 1.0)
			mist = (1.0 - near) * (0.10 + 0.42 * smoothstep(0.42, 0.78,
				fbm3(p / vec3(95.0, 60.0, 95.0) + vec3(prisma.frameTimeCounter * 0.012, 0.0, 0.0), 3)));
		float sigma = STORM_SIGMA * cloud.x + (0.0005 * near + 0.017 * mist) * thick;
		if (sigma < 1e-6)
			continue;
		vec3 S = mix(VOID_SHADE * 1.5, STORM_SHADE * mix(0.40, 1.05, exp(-length(p.xz) / 260.0)) *
			mix(0.35, 1.5, smoothstep(0.36, 0.64, cloud.y)), near);
		if (near > 0.0) {
			vec3 to = vec3(0.0, EYE_HEIGHT, 0.0) - p;
			float d = length(to);
			to /= max(d, 1e-3);
			float od = 0.0;
			if (cloud.x > 0.01)
				od = STORM_SIGMA * (storm(p + to * min(9.0, d), 2).x * 17.0 + storm(p + to * min(34.0, d), 2).x * 42.0);
			float reaches = exp(-od) + 0.20 * exp(-od * 0.25);
			float phase = 0.8 + 1.1 * pow(saturate(dot(dir, to)), 3.0);
			// Deeper in the cloud the light turns violet
			vec3 deep = mix(vec3(0.58, 0.51, 1.02), vec3(0.42, 0.46, 0.92), smoothstep(200.0, 330.0, d));
			vec3 tint = mix(deep, EYE_LIGHT, exp(-od * 0.9) * smoothstep(230.0, 80.0, d));
			float streaks = mix(1.0, mix(0.35, 1.45, smoothstep(0.32, 0.68, cloud.y)), saturate(cloud.x * 8.0));
			// From outside, a lit funnel in the dark
			float shell = mix(1.0, 0.35, smoothstep(190.0, 310.0, length(p.xz)));
			S += tint * (eyeLight(p) * shell * reaches * phase * streaks * 1.95 * near) * (1.0 + EYE_CORE * exp(-d * d / 9000.0));
		}
		float stepT = exp(-sigma * dt);
		light += T * S * (1.0 - stepT);
		T *= stepT;
		if (T < 0.004)
			break;
	}
	// Under what the tone curve would turn cream
	float bright = maxOf(light) / 1.45;
	light /= pow(1.0 + bright * bright * bright, 1.0 / 3.0);
	float outside = 1.0 - nearStorm(camera);
	if (outside > 0.0)
		light += lightningAlong(camera, dir, min(dist, 420.0)) * outside;
	return vec4(light, T);
}

// ---- Light on things ------------------------------------------------------------------------

#ifdef PRISMA_PLACES
// Shadows of the light of the eye: the map is in perspective, seen from it
float eyeShadow(vec3 playerPos, vec3 normal)
{
	if (!prisma.shadowAvailable || !options.shadows || prisma.shadowPoint.w <= 0.0)
		return 1.0;
	vec3 to = prisma.shadowPoint.xyz - playerPos;
	if (to.y < 4.0)
		return 1.0;
	vec3 L = normalize(to);
	bool hasNormal = dot(normal, normal) > 0.01;
	float cosL = hasNormal ? clamp(dot(normal, L), 0.05, 1.0) : 0.5;
	float sinL = sqrt(1.0 - cosL * cosL);
	float texel = shadowTexel(playerPos);
	vec3 p = playerPos + (hasNormal ? normal : L) * texel * (1.0 + 1.5 * sinL) + L * texel * (1.0 + 2.0 * min(sinL / cosL, 4.0));
	vec4 at = prisma.shadowMatrixPrev * vec4(p, 1.0);
	vec3 sc = at.xyz / at.w;
	if (any(lessThan(sc.xy, vec2(0.0))) || any(greaterThan(sc.xy, vec2(1.0))))
		return 1.0;
	const float SIZE = 2.6;
	float toUv = 0.5 / (prisma.shadowPoint.w * at.w); // of a node, there
	float rot = ign(gl_FragCoord.xy) * TAU;
	float radius = 1.5 / prisma.shadowMapSize.x;
#if SHADOW_SEARCH > 0
	float blockers = 0.0, count = 0.0;
	for (int i = 0; i < SHADOW_SEARCH; i++) {
		float r = sqrt((float(i) + 0.5) / float(SHADOW_SEARCH)), t = float(i) * 2.39996323 + rot;
		float d = texture(shadowTexPrev, sc.xy + vec2(cos(t), sin(t)) * r * SIZE * 0.6 * toUv).r;
		if (d < sc.z) {
			blockers += shadowPointDepth(d);
			count += 1.0;
		}
	}
	if (count < 0.5)
		return 1.0;
	float over = blockers / count;
	radius = max(SIZE * (at.w - over) / over * toUv, radius);
#endif
	float sum = 0.0;
	for (int i = 0; i < SHADOW_TAPS; i++) {
		float r = sqrt((float(i) + 0.5) / float(SHADOW_TAPS)), t = float(i) * 2.39996323 + rot + 1.3;
		sum += prismaShadowTap(shadowTexPrev, sc.xy + vec2(cos(t), sin(t)) * r * radius, sc.z);
	}
	vec2 edge = abs(sc.xy * 2.0 - 1.0);
	return mix(sum / float(SHADOW_TAPS), 1.0, smoothstep(0.9, 1.0, max(edge.x, edge.y)));
}
#else
float eyeShadow(vec3 playerPos, vec3 normal) { return 1.0; }
#endif

// The light that gets to `player` from the eye: rgb without the way the surface looks
vec3 eyeLightAt(vec3 player, vec3 normal)
{
	vec3 p = endPoint(player + prisma.cameraPosition);
	float near = nearStorm(p);
	if (near <= 0.0)
		return vec3(0.0);
	float past = max(length(p.xz) - 105.0, 0.0);
	return EYE_LIGHT * ((0.25 + 0.75 * eyeLight(p)) * exp(-past / 95.0) * near * eyeShadow(player, normal));
}

vec3 endAmbient(vec3 p, vec3 normal)
{
	float up = dot(normal, normal) > 0.0 ? normal.y * 0.5 + 0.5 : 0.7;
	vec2 in_ = -p.xz / max(length(p.xz), 1.0);
	float inwards = dot(normal.xz, in_) * 0.5 + 0.5;
	vec3 storm = mix(vec3(0.030, 0.024, 0.070), vec3(0.150, 0.125, 0.250), up) * mix(0.75, 1.15, inwards);
	vec3 outer = mix(vec3(0.012, 0.013, 0.030), vec3(0.075, 0.098, 0.135), up);
	return mix(outer, storm, nearStorm(p)) * options.sky_light;
}

#endif
