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
	vec3 behind = dir.y >= 0.0 || prisma.skyHidden || inEnd() ? skyColor(a, dir) : background(a, dir);
	return behind * (1.0 - c.a) + c.rgb;
}

#ifdef AURORA_LAYERS
// Glass over what is `behind` it (linear), which Luanti drew as `luanti` (sRGB)
vec3 glassOver(Atmos a, vec3 behind, vec3 luanti, vec3 color, vec3 player, vec4 glass)
{
	float dist = length(player);
	vec3 normal = depthFaceNormal(texcoord);
	vec2 banks = gbufferGlassLight(texcoord);
	GridLight grid = gridLight(player + prisma.cameraPosition, normal);
	vec3 lit = toLinear(glass.rgb / glass.a) * layerLight(a, player, normal, banks, grid);
	vec3 seen = toSrgb(behind) * (1.0 - glass.a) + toSrgb(lit) * glass.a;
	// What Luanti drew over it: cracks, the box of the selected node
	float clarity = prismaLuantiFogClarity(dist);
	float share = banks.x > 0.0 ? 1.0 - min(banks.y / banks.x, 1.0) : 0.0;
	luanti = luanti * (1.0 - glass.a) + glass.rgb * luantiLight(banks.x, banks.y, share);
	vec3 over = color - mix(prismaLuantiFogTint(prisma.fogColor, clarity), luanti, clarity);
	seen += over * smoothstep(0.08, 0.16, maxOf(abs(over))) * clarity;
	return mix(background(a, player / max(dist, 1e-4)), toLinear(max(seen, vec3(0.0))), clarity);
}
#endif

/*
	Glass and water: what is behind is lit where it is, and then what they
	are is laid over it. Of water only the bottom: 30_water.frag bends it and
	adds the rest. Before Prisma 1.3 only the sky is known behind glass.
*/
void main()
{
	vec3 color = texture(colorTex, texcoord).rgb;
	float depth = texture(depthTex, texcoord).r;
	Atmos a = atmosState();
	if (isSky(depth) && underwater()) {
		fragColor = vec4(color, 1.0);
		return;
	}
	if (!isSky(depth) && underwater() && waterSurface(texcoord) && depthFaceNormal(texcoord).y < -0.7) {
		// The surface overhead (not the upright sides of a water column)
		fragColor = vec4(toSrgb(surfaceFromBelow(a, texcoord, depth)), 1.0);
		return;
	}

	// What is solid: its colour as Luanti drew it, and where it is
	vec3 solid = color, player = playerPosition(texcoord, depth);
	float solidAt = depth, through = 0.0;
	vec4 glass = isSky(depth) ? vec4(0.0) : glassAt(texcoord);
	bool layer = glass.a > 0.0, sky = isSky(depth);
#ifdef AURORA_LAYERS
	bool water = layer && gbufferLiquid(texcoord) && !underwater();
	if (layer) {
		solidAt = texture(gbufferDepthTex, texcoord).r;
		sky = !gbufferCovered(texcoord);
		solid = sky ? texture(skyTex, texcoord).rgb : gbufferAlbedo(texcoord) * luantiLight(texcoord);
		if (water)
			waterLevel = player.y + prisma.cameraPosition.y;
	}
#else
	if (!sky && !underwater())
		through = skyThroughGlass(texcoord);
	if (through > 0.0)
		solid = max(color - texture(skyTex, texcoord).rgb * through, vec3(0.0)) / (1.0 - through);
#endif

	vec3 lin = vec3(0.0), open = vec3(0.0);
	if (sky || through > 0.0) {
		vec3 dir = eyeDirection(texcoord);
		open = skyWithClouds(a, dir);
		if (layer || through > 0.0)
			open = hazeOnReflection(a, open, prisma.cameraPosition, farGlow(a, dir), SKY_FOG_DIST * options.sky_haze);
		else
			open += toLinear(max(skyOverlay(texcoord), vec3(0.0)));
	}
	if (sky)
		lin = open;
	else
		lin = lightWorld(solid, texcoord, solidAt, a, layer);
	if (through > 0.0)
		lin = toLinear(mix(toSrgb(lin), toSrgb(open), through));
#ifdef AURORA_LAYERS
	if (layer && !water)
		lin = glassOver(a, lin, solid, color, player, glass);
#endif
	fragColor = vec4(toSrgb(lin), 1.0);
}
