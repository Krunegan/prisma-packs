// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// The colours of the hour, as Aurora has them. Only for the passes that keep
// them in `maps`
#include "common.glsl"
#include <prisma/luanti.glsl>

const vec3 CLEAR_ZENITH = vec3(0.045, 0.140, 0.600), CLEAR_HORIZON = vec3(0.420, 0.620, 0.980);
const vec3 GREY_ZENITH = vec3(0.230, 0.275, 0.350), GREY_HORIZON = vec3(0.520, 0.560, 0.610);
const vec3 GOLD_ZENITH = vec3(0.090, 0.120, 0.270), GOLD_HORIZON = vec3(1.300, 0.480, 0.220);
const vec3 GOLD_AWAY = vec3(0.620, 0.380, 0.560);
const vec3 DUSK_ZENITH = vec3(0.018, 0.024, 0.062), DUSK_HORIZON = vec3(0.230, 0.110, 0.110);
const vec3 NIGHT_ZENITH = vec3(0.0012, 0.0026, 0.0085), NIGHT_HORIZON = vec3(0.0035, 0.0060, 0.0150);
const vec3 SUN_NOON = vec3(1.00, 0.95, 0.87), SUN_LOW = vec3(1.00, 0.42, 0.13);
const vec3 MOON_BLUE = vec3(0.50, 0.62, 1.00);

struct Atmos {
	float sunUp, day, golden, night, overcast;
	bool moon;         // it is the moon that casts the shadows
	vec3 sunTop;       // the sun's light over the clouds
	vec3 sunLight;     // and under them
	vec3 moonLight;
	vec3 directLight;  // of the one that casts the shadows
	vec3 zenith, horizon, horizonAway, ambient;
	float directShare; // of the daylight on open ground
};

Atmos atmosState()
{
	Atmos a;
	if (!prisma.sunAvailable) {
		// A realm without a sky: the colour of its fog
		vec3 place = textureLight(clamp(prisma.fogColor, 0.0, 1.0));
		a.sunUp = a.day = a.golden = a.night = a.overcast = a.directShare = 0.0;
		a.moon = false;
		a.sunTop = a.sunLight = a.moonLight = a.directLight = vec3(0.0);
		a.zenith = a.horizon = a.horizonAway = place;
		a.ambient = place * 0.35 * options.sky_light + 0.0003;
		return a;
	}
	float h = prisma.sunDirection.y;
	a.sunUp = smoothstep(-0.04, 0.06, h);
	a.day = smoothstep(-0.12, 0.18, h);
	a.golden = (1.0 - smoothstep(0.02, 0.36, abs(h - 0.04))) * smoothstep(-0.12, 0.0, h);
	float dusk = (1.0 - smoothstep(0.0, 0.2, abs(h + 0.06))) * (1.0 - a.day * 0.5);
	a.night = 1.0 - smoothstep(-0.32, -0.04, h);
	a.overcast = options.clouds ? smoothstep(0.6, 1.0, options.cloud_cover) * 0.85 : 0.0;

	vec3 zenith = mix(CLEAR_ZENITH, GREY_ZENITH, a.overcast);
	vec3 horizon = mix(CLEAR_HORIZON, GREY_HORIZON, a.overcast);
	zenith = mix(zenith, GOLD_ZENITH, a.golden * 0.7);
	vec3 away = mix(horizon * 0.94, mix(GOLD_AWAY, GREY_HORIZON, a.overcast * 0.6), a.golden * 0.85);
	horizon = mix(horizon * 1.06, mix(GOLD_HORIZON, GREY_HORIZON * 1.1, a.overcast * 0.6), a.golden * 0.85);
	zenith = mix(zenith, DUSK_ZENITH, dusk);
	horizon = mix(horizon, DUSK_HORIZON, dusk);
	away = mix(away, DUSK_ZENITH * 1.6, dusk);
	float nights = mix(2.2, 0.35, options.night_darkness);
	a.zenith = mix(NIGHT_ZENITH * nights, zenith, a.day);
	a.horizon = mix(NIGHT_HORIZON * nights, horizon, a.day);
	a.horizonAway = mix(NIGHT_HORIZON * nights, away, a.day);

	vec3 sun = mix(SUN_NOON, SUN_LOW, pow(1.0 - smoothstep(0.0, 0.45, h), 1.3));
	sun *= prismaLuantiScatteringAtGround(prisma.sunDirection) * 0.3 + 0.7;
	a.sunTop = evenly(sun) * a.sunUp * options.sun_intensity * 1.2;
	a.sunLight = a.sunTop * mix(1.0, 0.25, a.overcast);
	a.moonLight = evenly(MOON_BLUE) * 0.08 * nights * smoothstep(-0.04, 0.08, prisma.moonDirection.y) * mix(1.0, 0.3, a.overcast);
	a.moon = dot(prisma.lightDirection, prisma.moonDirection) > dot(prisma.lightDirection, prisma.sunDirection);
	a.directLight = a.moon ? a.moonLight : a.sunLight;
	a.ambient = mix((a.horizon + a.horizonAway) * 0.5, a.zenith, 0.45) * options.sky_light + 0.0003;
	float clear_ = 1.0 - a.overcast;
	a.directShare = a.moon ? mix(0.2, 0.55, clear_) : mix(0.2, 0.74, clear_ * clear_) * a.sunUp;
	return a;
}

// The sky without haze, bodies, clouds, nor the tight glow around the sun
vec3 skyDome(Atmos a, vec3 dir)
{
	if (!prisma.sunAvailable)
		return a.zenith;
	float up = max(dir.y, 0.0);
	vec2 flat_ = dir.xz / max(length(dir.xz), 1e-4), sun = normalize(prisma.sunDirection.xz + vec2(1e-4, 0.0));
	vec3 horizon = mix(a.horizonAway, a.horizon, smoothstep(-0.7, 0.9, dot(flat_, sun)));
	vec3 c = mix(horizon, a.zenith, pow(smoothstep(0.0, 1.0, up), 0.45));
	float to = dot(dir, prisma.sunDirection);
	float side = pow(max(to * 0.5 + 0.5, 0.0), 3.0) * (1.0 - smoothstep(0.0, 0.55, up));
	c += evenly(a.sunTop + 1e-5) * horizon * side * (0.35 + 1.8 * a.golden) * a.day;
	c += a.sunLight * (hgPhase(to, 0.75) * 0.7 * mix(0.14, 0.07, a.overcast) * (1.0 + 0.4 * a.golden));
	return c + a.moonLight * hgPhase(dot(dir, prisma.moonDirection), 0.85) * 0.5;
}
