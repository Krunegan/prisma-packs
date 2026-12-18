// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	The endless night: the same at any time of day. Every pass starts from
	atmosState().

	The sky is a thick overcast glowing green, lit from below by the light
	of a city; a cold moon shows through its gaps and casts Prisma's
	shadows. It is the body the shadows come from (prisma.lightDirection):
	by day the sun's place, by night the moon's, so it moves across the sky.

	Luanti draws each pixel as texture colour times its vertex light, which
	follows the time of day. The G-buffer keeps the two light banks (sky and
	block light), which do not change with the time, so the light Luanti
	used is worked out again and divided away (sceneAlbedo()); light.glsl
	lights what is left with the night.

	nodes_shader/opengl_vertex.glsl (Luanti 5.17):
	  light = level * (share * dayLight + (1 - share) * 1.04)
	        = (sky - block) * dayLight + block * 1.04
	  plus a little blue in dark places, then clamped to 0..1.
*/
#ifndef VERDIGRIS_ATMOSPHERE
#define VERDIGRIS_ATMOSPHERE

#include "weather.glsl"

const vec3 FLASH = vec3(0.80, 0.88, 1.00);
const vec3 MOON = vec3(0.72, 0.88, 1.00);

// ---- The palette -----------------------------------------------------------------

// The verdigris of the sky: hue (degrees) and saturation
const float SKY_HUE = 166.0;
const float SKY_SATURATION = 0.85;

// The colour of the night sky and of its light (linear, luminance 1)
vec3 skyTint()
{
	vec3 hue = toLinear(hueColor(SKY_HUE));
	return normalizeLum(mix(vec3(1.0), normalizeLum(hue), SKY_SATURATION));
}

// The colour of the lamps (linear, luminance 1)
vec3 lampTint()
{
	return normalizeLum(mix(vec3(1.0), vec3(1.0, 0.70, 0.40), options.lamp_warmth));
}

struct Atmos {
	vec3 lightDir;   // the moon: where Prisma's shadows come from
	float moonUp;    // 1 with the moon well above the horizon
	float overcast;  // the weather's grey veil over the glow (0..1)
	Weather w;
	vec3 tint;       // the sky's colour, luminance 1
	vec3 glow;       // the city glow that lights the clouds from below
	vec3 moonLight;  // the moon's direct light on the ground
	vec3 zenith;     // the sky in the gaps of the clouds
	vec3 horizon;
	vec3 ambient;    // the glowing sky's light on open ground
};

Atmos atmosState()
{
	Atmos a;
	a.w = weatherState();
	a.overcast = saturate(a.w.overcast);
	a.tint = skyTint();
	float b = options.sky_brightness;
	float storm = a.w.storm;
	a.glow = a.tint * 0.21 * b * mix(1.0, 0.7, storm);
	a.zenith = a.tint * 0.012 * b;
	a.horizon = a.tint * 0.05 * b * mix(1.0, 0.8, storm);
	a.lightDir = prisma.sunAvailable ? prisma.lightDirection : normalize(vec3(0.4, 0.75, 0.25));
	a.moonUp = smoothstep(0.02, 0.15, a.lightDir.y);
	a.moonLight = MOON / luminance(MOON) * 0.055 * options.moonlight * a.moonUp *
		mix(1.0, 0.35, a.overcast) * mix(1.0, 0.4, storm);
	a.ambient = a.tint * 0.06 * options.sky_light * b * mix(1.0, 0.8, storm) + vec3(0.0004);
	// Lightning lights the whole sky for an instant
	a.ambient += FLASH * a.w.flash * 0.35;
	return a;
}

// ---- Luanti's light, divided away ------------------------------------------------

// The vertex light Luanti multiplied the texture with (sRGB space)
vec3 luantiLight(float sky, float block)
{
	vec3 light = (sky > 0.0 ? max(sky - block, 0.0) * prisma.dayLight : vec3(0.0)) + block * 1.04;
	// "Emphase blue a bit in darker places"
	float b = (light.r + light.g + light.b) / 3.0;
	light.b += max(0.0, 0.021 - abs(0.2 * b - 0.021) + 0.07 * b);
	return clamp(light, 0.0, 1.0);
}

// Luanti's fog laid over `color`, taken off again
vec3 withoutLuantiFog(vec3 color, float clarity)
{
	vec3 oldFog = prismaLuantiFogTint(prisma.fogColor, clarity);
	return max((color - (1.0 - clarity) * oldFog) / max(clarity, 1e-3), vec3(0.0));
}

/*
	The surface colour at `uv` (sRGB, 0..1) from Luanti's colour `color`
	(its fog already removed). Things the G-buffer doesn't hold (particles,
	nearly clear glass) are guessed from the day light alone.
*/
vec3 sceneAlbedo(vec3 color, vec2 uv)
{
	vec3 light;
	if (gbufferCovered(uv))
		light = luantiLight(gbufferSkyLight(uv), gbufferBlockLight(uv));
	else
		light = max(prisma.dayLight, vec3(0.3));
	return clamp(color / max(light, vec3(0.004)), 0.0, 1.0);
}

/*
	How much a pixel is a light source itself (0..1): the faces of glowing
	nodes carry their own light on top of the block light bank, so it is
	near its top; lava always. Entities carry the light where they stand
	plus their `glow`: a glow above what a lamp gives its neighbours makes
	them shine (portals, spells, glowing mobs).
*/
float emissiveMask(vec2 uv, vec3 albedo)
{
	if (glowingLiquid(uv))
		return 1.0;
	if (!gbufferCovered(uv))
		return 0.0;
	float bright = smoothstep(0.3, 0.75, maxOf(albedo));
	if (gbufferMaterial(uv) == PRISMA_MAT_ENTITY)
		return smoothstep(0.86, 0.94, gbufferBlockLight(uv)) * bright;
	return smoothstep(0.90, 0.99, gbufferBlockLight(uv)) * bright;
}

// ---- The sky ---------------------------------------------------------------------

/*
	How brightly the glow from below lights the clouds seen at elevation
	`up`: most some way above the horizon, a little dimmer towards it and
	overhead, never dark.
*/
float glowBand(float up)
{
	float elev = abs(up);
	return mix(1.0, 0.45, smoothstep(0.15, 0.9, elev)) * mix(0.6, 1.0, smoothstep(0.0, 0.12, elev));
}

// `dir` on the plane facing `body`, in units of `size`; z < 0 behind
vec3 bodyPlane(vec3 dir, vec3 body, float size)
{
	vec3 up = abs(body.y) > 0.999 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(up, body));
	vec3 top = cross(body, right);
	float d = dot(dir, body);
	if (d <= 0.0)
		return vec3(0.0, 0.0, -1.0);
	return vec3(vec2(dot(dir, right), dot(dir, top)) / (d * size), 1.0);
}

float starField(vec3 dir)
{
	vec3 p = dir * 300.0;
	vec3 cell = floor(p);
	vec3 h = hash33(cell);
	if (h.x < 0.9965)
		return 0.0;
	vec3 centre = cell + 0.25 + 0.5 * h;
	float d = length(p - centre);
	float twinkle = 0.65 + 0.35 * sin(prisma.frameTimeCounter * (1.5 + 3.0 * h.y) + h.z * 40.0);
	return smoothstep(0.55, 0.0, d) * (0.3 + 1.7 * h.z * h.z) * twinkle;
}

// The sky behind the clouds: green, brighter low down, the moon's halo
vec3 skyDome(Atmos a, vec3 dir)
{
	if (prisma.skyHidden)
		return toLinear(prisma.fogColor) * 0.08;
	float up = max(dir.y, 0.0);
	vec3 col = mix(a.horizon, a.zenith, pow(smoothstep(0.0, 1.0, up), 0.45));
	col += a.moonLight * (hgPhase(dot(dir, a.lightDir), 0.85) * 0.5 + hgPhase(dot(dir, a.lightDir), 0.98) * 0.03);
	// Below the horizon: the dark land under the haze
	col *= mix(1.0, 0.55, smoothstep(0.0, -0.3, dir.y));
	if (a.w.flash > 0.0)
		col += FLASH * a.w.flash * (0.08 + 0.6 * pow(max(dot(dir, a.w.flashDir), 0.0), 6.0));
	return col;
}

// The moon and the stars, seen through the gaps
vec3 skyBodies(Atmos a, vec3 dir)
{
	if (prisma.skyHidden || dir.y <= 0.0)
		return vec3(0.0);
	vec3 col = vec3(0.0);
	vec3 m = bodyPlane(dir, a.lightDir, 0.03);
	if (m.z > 0.0) {
		float r = length(m.xy);
		if (r < 1.05) {
			float seas = 0.72 + 0.28 * fbm2(m.xy * 2.2 + 7.0, 3);
			float shade = sqrt(max(1.0 - r * r, 0.0)) * 0.4 + 0.6;
			col += MOON * 1.4 * seas * shade * smoothstep(1.0, 0.96, r) * a.moonUp *
				options.moonlight * mix(1.0, 0.15, a.overcast);
		}
	}
	if (options.stars > 0.0)
		col += vec3(0.85, 0.9, 1.0) * starField(dir) * 0.03 * options.stars * smoothstep(0.05, 0.3, dir.y) *
			(1.0 - a.overcast);
	return col;
}

vec3 skyColor(Atmos a, vec3 dir)
{
	return skyDome(a, dir) + skyBodies(a, dir);
}

#endif
