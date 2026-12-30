// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#include "hour.glsl"
#include "air.glsl"
#include "clouds.glsl"

vec4 kept[STATE_COUNT], next[STATE_COUNT];

float lattice(ivec2 p, float seed)
{
	p &= 255;
	vec3 q = fract(vec3(p.xyx + 0.37 + seed * 157.0) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec4 noiseMade(ivec2 p)
{
	return vec4(lattice(p, 0.0), lattice(p + ivec2(37, 17), 0.0), lattice(p, 1.0), 1.0);
}

float eyeWants(Atmos a)
{
	float sum = 0.0, all = 0.0;
	for (int k = 0; k < 40; k++) {
		vec2 at = (vec2(k % 8, k / 8) + 0.5) / vec2(8.0, 5.0), d = at * 2.0 - 1.0;
		float w = exp(-dot(d, d) * 1.5);
		sum += log2(greyOf(textureLod(glow3, at, 0.0).rgb) + 1e-4) * w;
		all += w;
	}
	return clamp(log2(0.16 / max(exp2(sum / all), 1e-4)) * 0.5, -1.5, mix(1.4, 0.8, a.night));
}

void makeState(Atmos a)
{
	bool there = kept[BEGIN].a > 0.5;
	float frame = float(prisma.frameCounter & 1023), dt = clamp(prisma.frameTime, 0.0, 0.25);
	vec2 at = prisma.cameraPosition.xz, was = kept[LAST_PLACE].rb * 64.0 + kept[LAST_PLACE].ga;
	bool sun = prisma.sunAvailable;
	bool jumped = !there || (sun && distance(kept[LAST_SUN].rgb, prisma.sunDirection) > 0.05);
	bool begins = jumped || mod(frame - kept[BEGIN].b + 1024.0, 1024.0) > 8.0 || distance(at, was) > 300.0 ||
		(sun && kept[BEGIN].g < 0.5);
	next[BEGIN] = vec4(begins, sun, frame, 1.0);
	next[LAST_SUN] = vec4(sun ? prisma.sunDirection : kept[LAST_SUN].rgb, jumped ? 0.0 : min(kept[LAST_SUN].a + 1.0, 1000.0));
	next[LAST_PLACE] = vec4(floor(at / 64.0), 0.0, 0.0).xzyw;
	next[LAST_PLACE].ga = at - floor(at / 64.0) * 64.0;

	vec3 direct = evenly(a.directLight + 1e-5) * 1.2, up, down, tint;
	float strength = sun ? prismaLuantiShadowStrength(1.0) : 0.0, share = a.directShare * unit(strength * 2.0);
	tint = mix(mix(vec3(1.0), evenly(MOON_BLUE), 0.75) * mix(1.0, 0.1, options.night_darkness), vec3(mix(1.0, 0.8, a.overcast)), a.day);
	if (!sun)
		tint = vec3(1.0);
	tint *= textureLight(min(prisma.dayLight, vec3(1.0)));
	vec3 sunlit = direct * tint * (mix(2.2, 1.4, a.day) / 1.2 * share);
	next[SUNLIT] = vec4(sunlit, strength);
	float fill = (1.0 - share) * options.sky_light * (sun ? mix(0.5, 0.85, a.day) : 0.85);
	up = mix(vec3(1.0), evenly(a.zenith + 1e-4), 0.4) * tint * fill;
	down = mix(vec3(1.0), evenly(a.horizon + 1e-4), 0.4) * tint * fill;
	next[FILL_UP] = vec4(up, a.day);
	// The ground gives some of the sun back to what looks down
	next[FILL_DOWN] = vec4(down + sunlit * vec3(0.26, 0.23, 0.16) * max(prisma.lightDirection.y, 0.0) * cloudsMean(), a.golden);

	float haze = options.fog_density * (1.0 + a.overcast * 0.4 + a.golden * 1.2 + a.night * 0.2) * (sun ? 1.0 : 1.6);
	float dawn = a.golden * step(0.0, prisma.sunDirection.x);
	next[AIR_SKY] = vec4(a.ambient * 0.9, haze);
	next[AIR_SUN] = vec4(a.directLight * PI, sun ? options.mist * 0.008 * (0.05 + dawn * 2.0 + a.night * 0.4) : 0.0);
	vec3 aureole = a.sunLight * (0.06 * mix(0.14, 0.07, a.overcast) * (1.0 + 0.4 * a.golden));
	next[AUREOLE] = vec4(aureole * airOverSky(prisma.sunDirection, next[AIR_SKY], next[AIR_SUN]).a, a.night);
	next[DISC] = vec4(evenly(a.sunTop + 1e-5) * 80.0 * a.sunUp * options.sun_intensity * mix(1.0, 0.1, a.overcast), a.overcast);

	float wants = eyeWants(a), eye = kept[EYE].r;
	// Until there is a picture of this hour to look at, none; then it at once
	bool seenOne = !jumped && kept[LAST_SUN].a > 0.5 && textureLod(glow3, vec2(0.5), 0.0).a > 0.5;
	bool used = kept[EYE].a > 0.5 && kept[LAST_SUN].a > 4.0;
	next[EYE] = vec4(!seenOne ? 0.0 : used ? mix(eye, wants, 1.0 - exp(-dt * (wants < eye ? 1.8 : 0.5))) : wants,
		skyThere(prisma.cameraPosition), 0.0, seenOne);

	// The wind, frame by frame, from a start of its own each time
	vec4 seed = kept[SEED], cells = kept[CLOUD];
	vec2 rest = kept[REST].rg + WIND_DIR * options.cloud_speed * dt;
	if (seed.a < 0.5) {
		vec3 p = prisma.cameraPosition;
		float s = fract(sin(prisma.frameTimeCounter * 61.7 + prisma.timeOfDay * 2400.0 + dot(p, vec3(0.37, 0.13, 0.61))) * 43758.5);
		seed = vec4(s, 0.0, 0.0, 1.0);
		cells = vec4(0.0);
		rest = (fract(vec2(s * 7919.0, s * 6271.0)) * 2.0 - 1.0) * 4000.0;
	}
	vec2 carry = floor(rest * 8.0);
	next[REST] = vec4(rest - carry / 8.0, 0.0, 1.0);
	cells.ba += carry;
	carry = floor(cells.ba / 2048.0);
	next[CLOUD] = vec4(cells.rg + carry, cells.ba - carry * 2048.0);
	next[SEED] = seed;

	vec2 wind = next[CLOUD].rg * 256.0 + next[CLOUD].ba / 8.0 + next[REST].rg, from = at * CLOUD_SCALE + wind, whole = floor(from / 64.0);
	int sky = (prisma.frameCounter / CLOUD_TURN) % 3;
	next[HEIGHTS] = kept[HEIGHTS];
	for (int i = 0; i < 3; i++) {
		next[ANCHOR + i] = kept[ANCHOR + i];
		if (begins || (i == sky && prisma.frameCounter % CLOUD_TURN == 0)) {
			next[ANCHOR + i] = vec4(whole.x, from.x - whole.x * 64.0, whole.y, from.y - whole.y * 64.0);
			next[HEIGHTS][i] = clamp(prisma.cameraPosition.y * CLOUD_SCALE, -100.0, CLOUD_LOW - 40.0);
		}
	}
}

vec4 domeMade(Atmos a, ivec2 p)
{
	vec3 dir = domeDirection(vec2(p) / float(DOME_SIDE - 1));
	vec4 skys = vec4(a.ambient * 0.9, next[AIR_SKY].a), suns = next[AIR_SUN];
	vec4 air = airOverSky(dir, skys, suns);
	return vec4(skyDome(a, farDirection(dir)) * air.a + air.rgb, 1.0);
}

vec4 shadeMade(ivec2 p)
{
	vec3 to = prisma.lightDirection;
	if (!options.clouds || !prisma.sunAvailable || options.cloud_shadows <= 0.0 || to.y < 0.02)
		return vec4(1.0);
	vec3 eye = cloudEye();
	vec2 at = eye.xz + (vec2(p) / float(SHADE_SIDE - 1) - 0.5) * SHADE_WIDE * CLOUD_SCALE;
	float m = cloudCover(at + to.xz * ((CLOUD_LOW + CLOUD_THICK * 0.3 - eye.y) / max(to.y, 0.12)), 2);
	return vec4(1.0 - (1.0 - exp(-m * CLOUD_THICK * SIGMA * 0.12)) * options.cloud_shadows);
}
