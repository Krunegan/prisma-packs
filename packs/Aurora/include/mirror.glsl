// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	What still water reflects, from Prisma's mirror (1.3): also what the
	screen doesn't show. What it does show keeps its colour there; the rest
	is lit here, as in light.glsl.
*/
#ifndef AURORA_MIRROR
#define AURORA_MIRROR

#ifdef PRISMA_WATER_MIRROR
#include "light.glsl"
#include "water.glsl"

bool inWaterMirror(vec3 world, vec3 n)
{
	return prisma.waterMirrorAvailable && n.y > 0.6 && abs(world.y - prisma.waterMirrorHeight) < 0.3;
}

vec3 lightMirrored(Atmos a, vec2 uv, vec3 place)
{
	vec3 world = place + prisma.cameraPosition, normal = waterMirrorNormal(uv), L = a.lightDir;
	bool hasNormal = dot(normal, normal) > 0.0;
	int kind = waterMirrorMaterial(uv);
	bool leaf = kind == PRISMA_MAT_LEAVES || kind == PRISMA_MAT_PLANTS;
	vec2 banks = texture(waterMirrorLightTex, uv).rg;
	float sunlight = texture(waterMirrorTex, uv).a;
	vec3 base = toLinear(texture(waterMirrorAlbedoTex, uv).rgb * luantiLight(banks.x, banks.y, sunlight));
	float natural = 1.0 - pow(max(0.0, 1.0 - sunlight), 0.6);
	float strength = prisma.sunAvailable ? prismaLuantiShadowStrength(1.0) : 0.0;
	float share = a.directShare * saturate(strength * 2.0), lit = 1.0;
	if (share > 0.001) {
		lit = hardShadow(place + normal * 0.08) * cloudShadow(world, L, 1);
		if (hasNormal)
			lit *= smoothstep(-0.02, 0.22, dot(normal, L));
	}
	vec3 direct = normalizeLum(a.directLight + vec3(1e-5)) * 1.2;
	vec3 skyTint = mix(vec3(1.0), normalizeLum(mix(a.horizon, a.zenith, hasNormal ? normal.y * 0.5 + 0.5 : 0.75) + vec3(1e-4)), 0.4);
	vec3 day = direct * directGain(a) * share * mix(1.0, lit, strength) +
		skyTint * (1.0 - share) * 0.85 * options.sky_light * mix(0.5, 0.85, a.day);
	float level = max(banks.y, 1e-3);
	vec3 torch = mix(vec3(1.0), normalizeLum(TORCH), options.torch_warmth) * options.torch_brightness *
		pow(level, 1.0 + 1.6 * options.torch_falloff) / level;
	vec3 c = base * mix(torch, day * dayTint(a), natural);
	if (leaf && options.foliage > 0.0)
		c += base * direct * lit * share * natural * 0.12 * options.foliage;
	return c;
}

vec3 mirrorReflection(Atmos a, vec3 player, vec3 world, vec3 dir)
{
	dir = normalize(vec3(dir.x, max(abs(dir.y), 0.005), dir.z));
	vec3 sky = skyReflection(dir);
	float far = waterMirrorSky(texcoord) ? 64.0 :
		min(distance(playerPosition(texcoord, texture(waterMirrorDepthTex, texcoord).r), player), 64.0);
	vec2 uv = waterMirrorAt(player, dir, far);
	if (waterMirrorSky(uv))
		return sky;
	vec3 place = waterMirrorPosition(uv);
	float dist = length(place), clarity = prismaLuantiFogClarity(dist);
	if (clarity < 0.01)
		return sky;

	vec4 clip = prisma.projectionMatrix * (prisma.viewMatrix * vec4(place, 1.0));
	vec2 at = clip.xy / max(clip.w, 1e-3) * 0.5 + 0.5;
	float shown = 0.0;
	if (clip.w > 0.0 && onScreenUv(at)) {
		vec2 edge = smoothstep(0.0, 0.1, at) * smoothstep(1.0, 0.9, at);
		float d = texture(depthTex, at).r;
		if (!isSky(d) && !waterSurface(at))
			shown = edge.x * edge.y * smoothstep(0.6 + 0.02 * dist, 0.3 + 0.01 * dist, abs(length(viewPosition(at, d)) - dist));
	}
	vec3 c = shown < 1.0 ? lightMirrored(a, uv, place) : vec3(0.0);
	if (shown > 0.0)
		c = mix(c, toLinear(texture(colorTex, at).rgb), shown);
	c = hazeOnReflection(a, c, world, dir, distance(place, player));
	return mix(sky, c, clarity);
}
#endif

#endif
