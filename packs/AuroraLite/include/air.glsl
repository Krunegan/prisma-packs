// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// Haze, thinner with height, and mist over the low ground, in closed form
#ifndef LITE_AIR
#define LITE_AIR
#include "common.glsl"

const float HAZE_FALLOFF = 0.035, MIST_TOP = 6.0, MIST_FALLOFF = 0.12;
const float SKY_FAR = 3500.0, SKY_HAZE = 0.35;

// Optical depth of d0 * exp(-k * (height - h0)), even `under` nodes below h0
float layerPart(float d0, float h0, float k, float y, float dy, float t)
{
	float end = y + dy * t;
	if (abs(k * dy * t) < 1e-3)
		return d0 * exp(-k * (0.5 * (y + end) - h0)) * t;
	return max(d0 * (exp(-k * (y - h0)) - exp(-k * (end - h0))) / (k * dy), 0.0);
}

float layerDepth(float d0, float h0, float k, float y, float dy, float t, float under)
{
	float low = h0 - under, most = d0 * exp(under * k);
	bool below = y < low;
	float cross_ = abs(dy) > 1e-6 ? (low - y) / dy : -1.0;
	if (cross_ > 0.0 && cross_ < t)
		return below ? most * cross_ + layerPart(d0, h0, k, low, dy, t - cross_)
			: layerPart(d0, h0, k, y, dy, cross_) + most * (t - cross_);
	return below ? most * t : layerPart(d0, h0, k, y, dy, t);
}

float airDepth(vec3 dir, float far, float haze, float mist)
{
	float y = prisma.cameraPosition.y;
	float depth = layerDepth(haze, MIST_TOP, HAZE_FALLOFF, y, dir.y, far, 12.0);
	if (mist > 1e-6)
		depth += layerDepth(mist * 0.25, MIST_TOP, MIST_FALLOFF, y, dir.y, far, 0.0);
	return depth;
}

float farPhase(vec3 dir)
{
	float c = dot(dir, prisma.lightDirection);
	return 0.4 * hgPhase(c, -0.2) + 0.6 * hgPhase(c, 0.5);
}

float cloudsMean() { return options.clouds ? 1.0 - options.cloud_shadows * options.cloud_cover * 0.45 : 1.0; }

// The horizon in that direction, for what is below it. The sun's glow stays
// there, or it would run down to the feet in a strip
vec3 farDirection(vec3 dir)
{
	if (dir.y >= 0.0)
		return dir;
	vec2 axis = normalize(prisma.sunDirection.xz + vec2(1e-4, 0.0));
	float along = clamp(dot(dir.xz, axis) / max(length(dir.xz), 1e-4), -1.0, 1.0) * (1.0 - smoothstep(0.0, 0.25, -dir.y));
	vec2 flat_ = axis * along + vec2(-axis.y, axis.x) * sqrt(1.0 - along * along);
	return vec3(flat_.x, 0.0, flat_.y);
}

// What is behind everything: the sky without clouds nor bodies
vec3 skyBehind(vec3 dir)
{
	vec4 glow = stateAt(AUREOLE);
	return domeTowards(dir) + glow.rgb * hgPhase(dot(farDirection(dir), prisma.sunDirection), 0.95);
}

// Between the eye and a place (player space): rgb: light to add, a: how much is
// left of the place. `sky`: how much of the sky's light gets there
vec4 airTo(vec3 place, float sky)
{
	float far = length(place);
	vec3 dir = place / max(far, 1e-3);
	if (eyeInLiquid()) {
		vec3 own = textureLight(prisma.liquidColor.rgb);
		if (prisma.liquidColor.a > 0.6) // lava
			return vec4(own * 1.5 * (1.0 - exp(-far * 1.2)), exp(-far * 1.2));
		vec3 tint = mix(vec3(0.16, 0.46, 0.52), evenly(own + 0.02) * 0.4, 0.35);
		vec3 light = stateAt(AIR_SKY).rgb * mix(0.15, 0.6, dir.y * 0.5 + 0.5) + stateAt(AIR_SUN).rgb * 0.05;
		float left = exp(-options.underwater_fog * far);
		return vec4(tint * light * (1.0 - left) * 1.6, left);
	}
	vec4 skys = stateAt(AIR_SKY), suns = stateAt(AIR_SUN);
	float depth = airDepth(dir, far, skys.a, suns.a) * mix(0.35, 1.0, sky);
	float left = exp(-depth);
	vec3 light = skys.rgb * (max(sky, 0.12) * (1.0 - left));
	light += suns.rgb * (farPhase(dir) * cloudsMean() * sky * (1.0 - left));
	// Into the sky before the end of what Luanti draws
	float clear_ = clamp(prisma.fogShading * (1.0 - far / max(prisma.fogDistance, 1.0)), 0.0, 1.0);
	if (clear_ < 1.0)
		return vec4(mix(skyBehind(dir), light, clear_), left * clear_);
	return vec4(light, left);
}

// The same over the open sky
vec4 airOverSky(vec3 dir, vec4 skys, vec4 suns)
{
	dir = farDirection(dir);
	float left = exp(-airDepth(dir, SKY_FAR, skys.a, suns.a) * SKY_HAZE);
	return vec4((skys.rgb + suns.rgb * farPhase(dir) * cloudsMean()) * (1.0 - left), left);
}

#endif
