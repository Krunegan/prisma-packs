// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Volumetric clouds: a thick, low overcast lit from below by the green
	glow of a city. A drifting 2D map sets the cover (broad swells, soft
	edges); soft bottoms, rounded tops, 3D noise billows. The glow comes
	slanting up from a city far away under the deck: each step sees it
	through the cloud between it and the base (Beer's law, with multiple-
	scattering octaves), so the billows have a lit side and a shaded one,
	and thick parts of the deck send more of it back down. The moon
	silvers the tops; rain and storms bring the deck lower, thicker and
	darker; lightning lights it from inside. cloudShadow() reads the same
	map for the moon's shadows. 10_clouds.frag marches it at half
	resolution, averaged over frames; 08_skymap.frag for reflections.
*/
#ifndef VERDIGRIS_CLOUDS
#define VERDIGRIS_CLOUDS

#include "atmosphere.glsl"
#include "drift.glsl"

#if CLOUD_QUALITY == CLOUD_QUALITY_LOW
const int CLOUD_STEPS = 18;
const int CLOUD_LIGHT_STEPS = 3;
const int CLOUD_DETAIL = 2;
#elif CLOUD_QUALITY == CLOUD_QUALITY_MEDIUM
const int CLOUD_STEPS = 26;
const int CLOUD_LIGHT_STEPS = 4;
const int CLOUD_DETAIL = 3;
#elif CLOUD_QUALITY == CLOUD_QUALITY_HIGH
const int CLOUD_STEPS = 40;
const int CLOUD_LIGHT_STEPS = 5;
const int CLOUD_DETAIL = 3;
#else
const int CLOUD_STEPS = 64;
const int CLOUD_LIGHT_STEPS = 6;
const int CLOUD_DETAIL = 4;
#endif

const float CLOUD_FAR = 14000.0;

struct CloudLayer {
	float bottom;
	float top;
	float thickness;
	float cover;
	float scale;
	vec2 wind;        // offset of the cover map (nodes)
	vec3 drift;       // offset of the 3D detail
	float sigma;      // extinction per node at full density
};

CloudLayer cloudLayer(Atmos a)
{
	CloudLayer c;
	c.bottom = options.cloud_height;
	c.thickness = options.cloud_thickness;
	// Rain and storms bring the deck lower and thicker
	c.bottom -= a.w.storm * 0.25 * c.thickness;
	c.thickness *= 1.0 + 0.35 * a.w.storm;
	c.top = c.bottom + c.thickness;
	c.cover = saturate(options.cloud_cover + a.overcast * 0.3 + a.w.storm * 0.2);
	c.scale = options.cloud_size;
	float t = prisma.frameTimeCounter;
	// Moved frame by frame by the wind (drift.glsl), from a place of its own each session
	c.wind = cloudOffset();
	c.drift = vec3(c.wind.x, 0.0, c.wind.y) * 1.25 + vec3(0.0, -t * 0.3, 0.0);
	c.sigma = 0.022 * options.cloud_density * (1.0 + 0.6 * a.w.storm);
	return c;
}

// Cloud cover (0..1) at `xz`: broad, soft swells
float cloudMap(CloudLayer c, vec2 xz, int octaves)
{
	vec2 p = (xz + c.wind) / (1800.0 * c.scale);
	float big = fbm2(p, 3);
	float mid = fbm2(p * 3.7 + 11.0, octaves);
	float n = big * 0.65 + mid * 0.35;
	float threshold = mix(0.72, 0.18, c.cover);
	return smoothstep(threshold, threshold + 0.3, n);
}

// Density (0..1) at world position `p`; `column`: the cover there (how
// tall the cloud above and below is)
float cloudDensity(CloudLayer c, vec3 p, int detail, out float column)
{
	column = 0.0;
	float h = (p.y - c.bottom) / c.thickness;
	if (h <= 0.0 || h >= 1.0)
		return 0.0;
	float m = cloudMap(c, p.xz, detail > 1 ? 2 : 1);
	column = m;
	if (m <= 0.001)
		return 0.0;
	// Taller where there is more cloud; soft bottoms, rounded tops
	float top = mix(0.35, 1.0, m);
	float profile = smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(top * 0.4, top, h));
	float shape = m * profile;
	if (shape <= 0.001)
		return 0.0;
	// Billows carved everywhere, even where the deck is solid: small ones
	// and big lumps, deeper at the bottom (the undersides seen from below)
	vec3 q = (p + c.drift) / (110.0 * c.scale);
	float n = fbm3(q, detail);
	float billow = 1.0 - abs(n * 2.0 - 1.0);
	float lumps = vnoise3((p + c.drift * 0.5) / (420.0 * c.scale) + 3.7);
	float erosion = mix(n, billow, 0.5) * 0.75 + lumps * 0.4;
	float d = saturate(shape * 1.3 - erosion * mix(0.95, 0.6, h));
	return d * smoothstep(0.0, 0.15, d);
}

// Where a ray from `origin` enters and leaves the layer
vec2 cloudSpan(CloudLayer c, vec3 origin, vec3 dir)
{
	float y = origin.y;
	if (abs(dir.y) < 1e-4)
		return (y > c.bottom && y < c.top) ? vec2(0.0, CLOUD_FAR) : vec2(-1.0);
	float tb = (c.bottom - y) / dir.y;
	float tt = (c.top - y) / dir.y;
	float t0 = max(min(tb, tt), 0.0);
	float t1 = min(max(tb, tt), CLOUD_FAR);
	return t1 > t0 ? vec2(t0, t1) : vec2(-1.0);
}

/*
	The glow comes from a city far away, low under the deck: it reaches the
	clouds slanting up, so each billow has a lit side and a shaded one.
	TO_CITY points from the clouds down towards it.
*/
const vec3 TO_CITY = vec3(0.55, -0.42, 0.72);

// Optical depth from `p` towards the city, until the ray leaves the deck's base
float depthToCity(CloudLayer c, vec3 p, float jitter)
{
	vec3 L = normalize(TO_CITY);
	float len = min((p.y - c.bottom) / -L.y, c.thickness * 2.5);
	float stepLen = len / float(CLOUD_LIGHT_STEPS);
	float od = 0.0;
	float t = stepLen * (0.5 + 0.5 * jitter);
	for (int i = 0; i < CLOUD_LIGHT_STEPS; i++) {
		float column;
		od += cloudDensity(c, p + L * t, 1, column) * stepLen;
		t += stepLen;
	}
	return od * c.sigma;
}

/*
	Marches the clouds along `dir`: rgb = light (linear), a = coverage.
	`steps` and `detail` allow a cheaper march (sky map).
*/
vec4 marchClouds(Atmos a, vec3 dir, float jitter, int steps, int detail)
{
	if (prisma.skyHidden)
		return vec4(0.0);
	CloudLayer c = cloudLayer(a);
	vec3 origin = prisma.cameraPosition;
	vec2 span = cloudSpan(c, origin, dir);
	if (span.x < 0.0)
		return vec4(0.0);

	// Broad swells of the glow and faint streaks smeared along the wind
	vec3 entry = origin + dir * span.x;
	float swell = fbm2((entry.xz + c.wind * 0.5) / 3200.0 + 4.1, 2);
	vec2 q = (entry.xz + c.wind) / 900.0;
	float streaks = fbm2(vec2(dot(q, WIND_DIR) * 0.35, dot(q, vec2(-WIND_DIR.y, WIND_DIR.x)) * 2.2) + 7.1, 3);
	vec3 glowLight = a.glow * glowBand(dir.y) * (0.75 + 0.6 * (swell - 0.5)) * (0.85 + 0.35 * (streaks - 0.5));
	// The tops: the dark sky above and the moon
	vec3 topLight = a.zenith * 2.0 + a.moonLight * 1.5;
	vec3 flash = FLASH * a.w.flash * (0.4 + 3.0 * pow(max(dot(dir, a.w.flashDir), 0.0), 4.0));

	float len = span.y - span.x;
	float stepLen = len / float(steps);
	float t = span.x + stepLen * jitter;
	float T = 1.0;
	vec3 light = vec3(0.0);
	for (int i = 0; i < steps; i++) {
		if (T < 0.01)
			break;
		vec3 p = origin + dir * t;
		float column;
		float d = cloudDensity(c, p, detail, column);
		if (d > 0.002) {
			float sigma = d * c.sigma;
			float h = saturate((p.y - c.bottom) / c.thickness);
			float od = depthToCity(c, p, jitter);
			// Multiple scattering: each octave deeper, dimmer, softer
			float ms = exp(-od) + 0.5 * exp(-od * 0.35) + 0.25 * exp(-od * 0.12);
			// Thick columns send more of the glow back down: the bright,
			// heavy parts of the deck; thin ones stay dim
			float bounce = 0.35 + 1.05 * column * column;
			vec3 S = glowLight * ms / 1.75 * bounce + topLight * h * h + flash * (0.5 + 0.5 * h);
			float stepT = exp(-sigma * stepLen);
			light += T * S * (1.0 - stepT);
			T *= stepT;
		}
		t += stepLen;
	}
	float alpha = 1.0 - T;
	// Far clouds melt into the horizon haze
	float fade = 1.0 - smoothstep(CLOUD_FAR * 0.3, CLOUD_FAR, span.x);
	float haze = smoothstep(1500.0, 12000.0, span.x) * 0.8;
	light = mix(light, a.horizon * 1.4 * alpha, haze);
	return vec4(light, alpha) * fade;
}

// Moonlight from `L` that reaches `world` through the clouds (1 = clear):
// the cover map where the ray crosses mid-layer
float cloudShadow(Atmos a, vec3 world, vec3 L, int octaves)
{
	if (options.cloud_shadows <= 0.0 || L.y <= 0.02)
		return 1.0;
	CloudLayer c = cloudLayer(a);
	float mid = c.bottom + c.thickness * 0.3;
	if (world.y > mid)
		return 1.0;
	vec3 p = world + L * ((mid - world.y) / L.y);
	float m = cloudMap(c, p.xz, octaves);
	float shade = 1.0 - exp(-m * c.thickness * c.sigma * 0.3);
	return 1.0 - shade * options.cloud_shadows;
}

#endif
