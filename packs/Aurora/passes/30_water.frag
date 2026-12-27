// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Water seen from above: the bottom bent by the waves, tinted teal; the
	reflection with Fresnel; a sharp GGX sun glint. Also the reflections of
	metal, gems, ice and glass (shine.glsl).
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
#include "shine.glsl"
#include "mirror.glsl"

// GGX highlight of the sun on a surface of roughness `alpha`
vec3 glint(Atmos a, vec3 n, vec3 v, float alpha, float F0, vec3 player, vec3 world)
{
	vec3 L = a.lightDir;
	float nl = dot(n, L);
	if (nl <= 0.0 || maxOf(a.directLight) < 1e-5)
		return vec3(0.0);
	vec3 h = normalize(L - v);
	float nh = max(dot(n, h), 0.0);
	float nv = max(dot(n, -v), 0.05);
	float a2 = alpha * alpha;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float D = a2 / (PI * d * d);
	float F = F0 + (1.0 - F0) * pow(1.0 - max(dot(h, -v), 0.0), 5.0);
	float vis = hardShadow(player) * cloudShadow(world, L, min(CLOUD_SHADOW_OCTAVES, 2));
	return a.directLight * min(D * F * PI / (4.0 * nv), 400.0) * vis;
}

vec3 reflectionOf(Atmos a, vec3 view, vec3 player, vec3 world, vec3 n, vec3 v)
{
	vec3 rWorld = reflect(v, n);
#ifdef PRISMA_WATER_MIRROR
	if (inWaterMirror(world, n))
		return mirrorReflection(a, player, world, rWorld);
#endif
	// Where the trace misses: off-screen land, the far scene, or the sky
	vec3 far;
	float land = overheadReflection(player, rWorld, ign(gl_FragCoord.xy + 7.0));
	if (land > 0.0)
		far = hazeOnReflection(a, landColour(a, player + rWorld * land), world, rWorld, land);
	else
		far = farReflection(a, world, rWorld, skyReflection(rWorld), length(view));
	vec3 rView = normalize(mat3(prisma.viewMatrix) * rWorld);
	float hitDist;
	vec4 hit = traceReflection(view, rView, ign(gl_FragCoord.xy), hitDist);
	if (hit.a <= 0.0)
		return far;
	return mix(far, hazeOnReflection(a, hit.rgb, world, rWorld, hitDist), hit.a);
}

#ifdef AURORA_LAYERS
// Nodes of water behind its surface at `uv`, as far as `player`; 0 = none
float waterWay(vec2 uv, vec3 player)
{
	if (!gbufferLiquid(uv) || gbufferGlass(uv).a <= 0.0)
		return 0.0;
	if (!gbufferCovered(uv))
		return 1e3;
	return max(length(playerPosition(uv, texture(gbufferDepthTex, uv).r)) - length(player), 0.0);
}

// The bottom through the water: bent by the waves, less of its red and then
// of the rest the deeper it is, and the water's own colour in their place
vec3 waterBody(Atmos a, vec3 player, vec3 v, float dist, vec3 n)
{
	float way = waterWay(texcoord, player);
	vec2 shift = (n - waterFace(texcoord)).xz * 0.12 * min(way, 2.0) / (1.0 + dist * 0.12);
	vec2 uv = texcoord + vec2(shift.x, -shift.y) * vec2(prisma.viewSize.y / prisma.viewSize.x, 1.0);
	float there = onScreenUv(uv) ? waterWay(uv, player) : 0.0;
	if (there > 0.0)
		way = there;
	else
		uv = texcoord;
	vec4 glass = gbufferGlass(texcoord);
	vec3 own = toLinear(glass.rgb / glass.a);
	vec3 tint = mix(vec3(0.08, 0.56, 0.72), own / max(maxOf(own), 1e-3) * 0.8, 0.4);
	// Down from the surface and back up to it
	float down = way * max(-v.y, 0.0);
	vec3 lost = (vec3(1.05, 1.0, 1.0) - tint) * (0.02 + 0.22 * options.water_tint);
	vec3 clear = exp(-lost * (way + down));
	vec3 light = layerLight(a, player, n, gbufferGlassLight(texcoord), NO_GRID_LIGHT);
	vec3 scattered = tint * tint * light * 0.45;
	return toLinear(texture(colorTex, uv).rgb) * clear + scattered * (1.0 - clear);
}
#endif

void main()
{
	vec3 color = texture(colorTex, texcoord).rgb;
	float depth = texture(depthTex, texcoord).r;
	// Seen from inside water, its upright and sloped faces mirror nothing
	bool fromInside = inLiquidNode() && !isSky(depth) && waterFace(texcoord).y < 0.7;
	bool water = waterSurface(texcoord);
#ifdef AURORA_SHINES
	bool shines = options.shine > 0.0;
#else
	const bool shines = false;
#endif
	if (isSky(depth) || underwater() || fromInside || !(water || shines)) {
		fragColor = vec4(color, 1.0);
		return;
	}
	vec3 view = viewPosition(texcoord, depth);
	float dist = length(view);
	vec3 player = (prisma.viewMatrixInverse * vec4(view, 1.0)).xyz;
	vec3 v = player / max(dist, 1e-4);
	vec3 world = player + prisma.cameraPosition;
	float clarity = prismaLuantiFogClarity(dist);
	if (clarity < 0.01) {
		fragColor = vec4(color, 1.0);
		return;
	}

	Atmos a = atmosState();
#ifdef AURORA_SHINES
	if (!water) {
		vec3 lit = toLinear(color);
		fragColor = vec4(toSrgb(mix(lit, shine(a, lit, texcoord, view, v, dist), clarity)), 1.0);
		return;
	}
#endif
	vec3 n = waterSurfaceNormal(texcoord, world, dist);
	vec3 deep = (a.ambient * 0.4 + a.directLight * 0.05) * vec3(0.06, 0.40, 0.40);
	vec3 lin;
#ifdef AURORA_LAYERS
	if (gbufferGlass(texcoord).a > 0.0) {
		lin = waterBody(a, player, v, dist, n);
	} else
#endif
	{
	// Refraction: the bottom shifted by the waves (only onto water)
	vec2 shift = (n - waterFace(texcoord)).xz * 0.05 / (1.0 + dist * 0.12);
	vec2 uv = texcoord + vec2(shift.x, -shift.y) * vec2(prisma.viewSize.y / prisma.viewSize.x, 1.0);
	if (waterSurface(uv) && !isSky(texture(depthTex, uv).r))
		color = texture(colorTex, uv).rgb;
	// Luanti's blue towards a deep teal
	lin = mix(toLinear(color), deep, options.water_tint * 0.7);
	}

	float cosT = clamp(dot(-v, n), 0.0, 1.0);
#ifdef PRISMA_WATER_MIRROR
	float fresnel = 0.05 + 0.95 * pow(1.0 - cosT, 3.8);
#else
	float fresnel = 0.02 + 0.98 * pow(1.0 - cosT, 5.0);
#endif
	if (options.water > 0.0) {
		vec3 refl = reflectionOf(a, view, player, world, n, v);
		lin = mix(lin, refl, clamp(fresnel * options.water, 0.0, 1.0) * clarity);
		lin += glint(a, n, v, 0.03, 0.02, player, world) * options.water * clarity;
	}
	fragColor = vec4(toSrgb(lin), 1.0);
}
