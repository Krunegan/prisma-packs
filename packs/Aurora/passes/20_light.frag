// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Sky pixels: the pack's sky with 10_clouds.frag upsampled on top, plus what
	Luanti drew over the sky (skyOverlay()). World pixels: lightWorld().
	From under water, the surface above shows the sky bent by the waves.
*/
#if 0
#prisma group 1 1 1 /* Prisma 1.0 has no world grid: there this comment goes on
#endif
#define AURORA_GRID
#if 0
*/
#endif
#include "light.glsl"
#include "water.glsl"

vec3 surfaceFromBelow(Atmos a, vec2 uv, float depth)
{
	vec3 view = viewPosition(uv, depth);
	vec3 player = (prisma.viewMatrixInverse * vec4(view, 1.0)).xyz;
	float dist = length(player);
	vec3 v = player / max(dist, 1e-4);
	vec3 n = waterNormal(player + prisma.cameraPosition, dist);
	// The sky we look at, bent by the waves
	vec3 t = normalize(vec3(v.x, max(v.y, 0.05), v.z) - (n - vec3(0.0, 1.0, 0.0)) * 0.6);
	// With the haze seen from above
	vec3 sky = hazeOnReflection(a, skyReflection(t), player + prisma.cameraPosition, t,
		SKY_FOG_DIST * options.sky_haze * 0.3);
	sky += normalizeLum(a.sunLight + vec3(1e-5)) * pow(max(dot(t, a.sunDir), 0.0), 400.0) * 14.0 * a.sunUp;
	// Solid things above the water hide the sky behind them: they show
	// alone, shaded and washed out (no clouds through trees and hills)
	if (dot(gbufferNormal(uv), gbufferNormal(uv)) > 0.04) {
		vec3 above = toLinear(texture(colorTex, uv).rgb);
		above = mix(vec3(dot(above, vec3(0.2126, 0.7152, 0.0722))), above, 0.5);
		sky = above * 0.4;
	}
	// At grazing angles the surface mirrors the depths
	vec3 deep = a.ambient * waterTint() * 0.18;
	float grazing = 1.0 - saturate(v.y * 2.5);
	return mix(sky * 0.9, deep, grazing * grazing * 0.55);
}

// Clouds at `uv`, from the half-resolution texels that saw sky
vec4 cloudsAt(vec2 uv)
{
	vec2 size = vec2(textureSize(clouds, 0));
	vec2 p = uv * size - 0.5;
	vec2 f = fract(p);
	ivec2 i = ivec2(floor(p));
	ivec2 hi = ivec2(size) - 1;
	vec4 sum = vec4(0.0);
	float weight = 0.0;
	for (int y = 0; y <= 1; y++)
		for (int x = 0; x <= 1; x++) {
			vec4 c = texelFetch(clouds, clamp(i + ivec2(x, y), ivec2(0), hi), 0);
			float w = (x == 0 ? 1.0 - f.x : f.x) * (y == 0 ? 1.0 - f.y : f.y);
			if (c.a >= 0.0) {
				sum += c * w;
				weight += w;
			}
		}
	return weight > 1e-4 ? sum / weight : vec4(0.0);
}

vec3 skyWithClouds(Atmos a, vec3 dir)
{
	vec4 c = cloudsAt(texcoord);
	// (under a hidden sky the dome continues below the horizon)
	vec3 behind = dir.y >= 0.0 || prisma.skyHidden ? skyColor(a, dir) : background(a, dir);
	return behind * (1.0 - c.a) + c.rgb;
}

void main()
{
	vec3 color = texture(colorTex, texcoord).rgb;
	float depth = texture(depthTex, texcoord).r;
	Atmos a = atmosState();
	vec3 lin;
	if (isSky(depth)) {
		if (underwater()) {
			fragColor = vec4(color, 1.0);
			return;
		}
		lin = skyWithClouds(a, eyeDirection(texcoord));
		lin += toLinear(max(skyOverlay(texcoord), vec3(0.0)));
	} else if (underwater() && waterSurface(texcoord) && depthFaceNormal(texcoord).y < -0.7) {
		// The surface overhead (not the upright sides of a water column)
		lin = surfaceFromBelow(a, texcoord, depth);
	} else {
		// Glass in front of the sky: Luanti's own sky is taken out of it
		float through = underwater() ? 0.0 : skyThroughGlass(texcoord);
		if (through > 0.0)
			color = max(color - texture(skyTex, texcoord).rgb * through, vec3(0.0)) / (1.0 - through);
		lin = lightWorld(color, texcoord, depth, a);
		if (through > 0.0) {
			vec3 dir = eyeDirection(texcoord);
			vec3 sky = hazeOnReflection(a, skyWithClouds(a, dir), prisma.cameraPosition, farGlow(a, dir),
				SKY_FOG_DIST * options.sky_haze);
			lin = toLinear(mix(toSrgb(lin), toSrgb(sky), through));
		}
	}
	fragColor = vec4(toSrgb(lin), 1.0);
}
