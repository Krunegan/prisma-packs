// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Lights a pixel of the world with the night, from its surface colour
	(atmosphere.glsl's sceneAlbedo(), the same at any time of day):
	  * the green sky: soft light from above, with ambient occlusion;
	  * the moon: soft, cloud and contact shadows, through leaves;
	  * the lamps: warm pools of light around them;
	  * coloured light of glowing blocks, caustics under water;
	  * wet streets: darker and richer (30_water.frag adds the shine).
	Luanti's fog is undone here; 40_fog_apply.frag adds the pack's.
*/
#ifndef VERDIGRIS_LIGHT
#define VERDIGRIS_LIGHT

#include "clouds.glsl"
#include "shadows.glsl"

// ---- Ambient occlusion ------------------------------------------------------------

// 16_ao.frag's occlusion, smoothed with neighbours at a similar distance
float occlusionAt(vec2 uv, float dist)
{
#if AO_QUALITY == AO_QUALITY_OFF
	return 1.0;
#else
	if (options.ambient_occlusion <= 0.0)
		return 1.0;
	vec2 size = vec2(textureSize(ao, 0));
	vec2 base = uv * size - 0.5;
	float sum = 0.0;
	float weight = 0.0;
	for (int x = -1; x <= 2; x++)
		for (int y = -1; y <= 2; y++) {
			ivec2 c = clamp(ivec2(floor(base)) + ivec2(x, y), ivec2(0), ivec2(size) - 1);
			vec2 s = texelFetch(ao, c, 0).rg;
			vec2 off = vec2(c) - base;
			float w = exp(-dot(off, off) * 0.6) * (1.0 - smoothstep(0.0, 0.05 * dist + 0.15, abs(s.g - dist)));
			sum += s.r * w;
			weight += w;
		}
	float occ = weight > 0.01 ? sum / weight : 1.0;
	return pow(occ, options.ambient_occlusion);
#endif
}

// ---- Wet streets ---------------------------------------------------------------------

// Wetness (0..1): the streets' own dampness and the rain's; open to the sky, facing up
float wetness(Atmos a, vec3 player, vec3 normal, float skyLevel)
{
	float wet = max(options.wetness, a.w.wet);
	if (wet <= 0.001 || underwater())
		return 0.0;
	float exposed = prisma.overheadAvailable ? overheadExposure(player + normal * 0.05, 0.4)
		: smoothstep(0.85, 1.0, skyLevel);
	float facing = dot(normal, normal) > 0.0 ? mix(0.25, 1.0, smoothstep(0.0, 0.8, normal.y)) : 0.5;
	return wet * exposed * facing;
}

// Puddles (0..1): flat, open, in the dips of a large noise; more in the rain
float puddleMask(Atmos a, vec3 world, vec3 normal, float wet)
{
	if (options.puddles <= 0.0 || wet <= 0.01 || normal.y < 0.9)
		return 0.0;
	float n = fbm2(world.xz * 0.11 + 3.0, 3);
	float amount = saturate(options.puddles * (1.0 + 0.6 * a.w.wet));
	float level = mix(0.86, 0.42, amount);
	return smoothstep(level, level + 0.06, n) * smoothstep(0.2, 0.6, wet);
}

// ---- Lamps --------------------------------------------------------------------------

float lampFlicker(vec3 world)
{
	if (options.lamp_flicker <= 0.0)
		return 1.0;
	float t = prisma.frameTimeCounter;
	// Each patch flickers on its own: slow breathing, quick sputters
	vec2 cell = floor(world.xz / 6.0);
	float seed = hash12(cell) * 50.0;
	float slow = vnoise2(vec2(t * 1.3 + seed, seed));
	float fast = vnoise2(vec2(t * 7.0 + seed * 3.0, seed + 9.0));
	return 1.0 + (slow * 0.6 + fast * 0.4 - 0.5) * 0.45 * options.lamp_flicker;
}

// ---- The light ------------------------------------------------------------------------

// What is past the end of Luanti's fog: the sky with its clouds (sky map)
vec3 farSky(Atmos a, vec3 dir)
{
	if (dir.y > 0.0 && !prisma.skyHidden)
		return texture(skymap, skymapUv(dir)).rgb;
	return skyDome(a, dir);
}

// Lights a pixel of the world: sRGB in (Luanti's colour), linear out
vec3 lightWorld(vec3 color, vec2 uv, float depth, Atmos a)
{
	vec3 view = viewPosition(uv, depth);
	vec3 player = (prisma.viewMatrixInverse * vec4(view, 1.0)).xyz;
	float dist = length(view);
	vec3 dir = player / max(dist, 1e-4);
	vec3 world = player + prisma.cameraPosition;

	// Past the end of Luanti's fog there is only fog: show the sky there
	float clarity = prismaLuantiFogClarity(dist);
	vec3 background = farSky(a, dir);
	if (clarity < 0.002)
		return background;
	vec3 albedoSrgb = sceneAlbedo(withoutLuantiFog(color, clarity), uv);
	vec3 albedo = toLinear(albedoSrgb);
	// Under water Luanti tints everything; the pack's water gives the colour
	if (underwater())
		albedo = mix(vec3(luminance(albedo)), albedo, 0.4);

	bool covered = gbufferCovered(uv);
	bool liquid = waterSurface(uv);
	int kind = liquid ? PRISMA_MAT_LIQUID : gbufferMaterial(uv);
	vec3 normal = liquid ? vec3(0.0, 1.0, 0.0) : gbufferNormal(uv);
	bool hasNormal = dot(normal, normal) > 0.0;
	float skyLevel = covered ? gbufferSkyLight(uv) : 1.0;
	// Entities carry the light where they stand, plus their glow
	float blockLevel = covered ? gbufferBlockLight(uv) : 0.0;

	float emissive = emissiveMask(uv, albedoSrgb);
	float occlusion = liquid ? 1.0 : occlusionAt(uv, dist);

	// ---- The moon, where the sky reaches
	vec3 L = a.lightDir;
	float open = smoothstep(0.55, 0.95, skyLevel);
	float vis = 0.0;
	float lit = 0.0;
	if (maxOf(a.moonLight) > 1e-5 && open > 0.0) {
		float strength = prisma.sunAvailable ? prismaLuantiShadowStrength(1.0) : 0.0;
		vis = 1.0;
		if (strength > 0.0) {
			float size = (0.004 + 0.008 * options.shadow_softness) * (1.0 + 2.0 * a.overcast);
			vis = softShadow(player, normal, size);
			if (options.contact_shadows && vis > 0.0 && dist < 48.0 && !liquid)
				vis *= mix(contactShadow(view, L, ign(gl_FragCoord.xy)), 1.0, smoothstep(24.0, 48.0, dist));
			// While the shadows switch body, the moon lights everything open
			vis = mix(1.0, vis, strength);
		}
		if (vis > 0.0)
			vis *= cloudShadow(a, world, L, 3);
		float facing = hasNormal ? smoothstep(-0.02, 0.22, dot(normal, L)) : 0.7;
		lit = vis * facing * open;
	}
	vec3 moon = a.moonLight * lit;

	// ---- The green sky: soft light from above, weaker on walls
	float up = hasNormal ? normal.y * 0.5 + 0.5 : 0.75;
	vec3 skyLight = a.ambient * pow(skyLevel, 1.5) * mix(0.35, 1.0, up) * occlusion;
	skyLight += vec3(0.0035) * options.cave_light * occlusion;
	// Lightning: a flash on everything under the open sky
	skyLight += FLASH * a.w.flash * skyLevel * skyLevel * 1.2;

	// ---- The lamps: hot pools of warm light
	float falloff = pow(max(blockLevel, 0.0), 1.0 + 1.2 * options.lamp_falloff);
	vec3 lampLight = lampTint() * options.lamp_brightness * falloff * lampFlicker(world) * mix(0.75, 1.0, occlusion);

	// ---- Coloured light of glowing blocks (and the only lamp light entities get)
	vec3 glowLight = glowAt(uv, 2, dist) * 0.35 + glowAt(uv, 3, dist) * 0.65;
	vec3 coloured = glowLight * options.colored_light * 3.0 * mix(0.6, 1.0, occlusion);

	// ---- Leaves and grass let the moon through when seen against it
	vec3 through = vec3(0.0);
	if ((kind == PRISMA_MAT_LEAVES || kind == PRISMA_MAT_PLANTS) && options.foliage > 0.0) {
		float against = pow(saturate(dot(dir, L)), 3.0);
		through = a.moonLight * vis * open * (0.15 + against) * options.foliage;
	}

	// ---- Wet ground: darker and richer (30_water.frag adds the shine)
	if (!liquid && covered && kind != PRISMA_MAT_ENTITY && kind != PRISMA_MAT_LIQUID_OPAQUE) {
		float wet = wetness(a, player, normal, skyLevel);
		if (wet > 0.0) {
			float puddle = puddleMask(a, world, normal, wet);
			albedo = mix(vec3(luminance(albedo)), albedo, 1.0 + 0.3 * wet);
			albedo = max(albedo, vec3(0.0)) * mix(1.0, 0.45, wet) * mix(1.0, 0.5, puddle);
		}
	}

	vec3 light = skyLight + moon + lampLight + coloured + through;
	// ---- Under the water: caustics where the moon reaches
	if (underwater() && hasNormal && options.caustics > 0.0) {
		vec2 p = world.xz - L.xz / max(L.y, 0.2) * world.y;
		float here = lit * max(dot(normal, L), 0.0) * (1.0 - smoothstep(6.0, 32.0, dist));
		light += a.moonLight * caustics(p, prisma.frameTimeCounter) * options.caustics * 4.0 * here;
	}

	vec3 col = albedo * light;
	// Light sources shine with their own colour
	vec3 glowing = albedo * options.lamp_glow * (kind == PRISMA_MAT_LIQUID_OPAQUE ? 3.0 : 6.0);
	col = mix(col, glowing, emissive);
	return mix(background, col, clarity);
}

#endif
