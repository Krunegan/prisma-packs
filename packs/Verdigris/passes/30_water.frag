// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Water: a dark teal mirror (Fresnel) with waves and rain ripples, the
	bottom bent by the waves, the moon's glint, the lamps shimmering on it.
	Wet streets shine with the lamps stretched into blurred streaks;
	puddles are flat mirrors that ripple in the rain.
*/
#include "light.glsl"
#include "water.glsl"

// GGX highlight of the moon on a surface of roughness `alpha`
vec3 glint(Atmos a, vec3 n, vec3 v, float alpha, float F0, vec3 player, vec3 world)
{
	vec3 L = a.lightDir;
	float nl = dot(n, L);
	if (nl <= 0.0 || maxOf(a.moonLight) < 1e-6)
		return vec3(0.0);
	vec3 h = normalize(L - v);
	float nh = max(dot(n, h), 0.0);
	float nv = max(dot(n, -v), 0.05);
	float a2 = alpha * alpha;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float D = a2 / (PI * d * d);
	float F = F0 + (1.0 - F0) * pow(1.0 - max(dot(h, -v), 0.0), 5.0);
	float vis = hardShadow(player) * cloudShadow(a, world, L, 2);
	return a.moonLight * min(D * F * PI / (4.0 * nv), 400.0) * vis;
}

void main()
{
	vec3 color = texture(colorTex, texcoord).rgb;
	float depth = texture(depthTex, texcoord).r;
	// Seen from inside water, its upright and sloped faces mirror nothing
	bool fromInside = inLiquidNode() && !isSky(depth) && depthFaceNormal(texcoord).y < 0.7;
	if (isSky(depth) || underwater() || fromInside) {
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

	if (waterSurface(texcoord)) {
		Atmos a = atmosState();
		vec3 face = depthFaceNormal(texcoord);
		vec3 n = waterSurfaceNormal(a, texcoord, world, dist);
		// Refraction: the bottom shifted by the waves (only onto water)
		vec2 shift = (n - face).xz * 0.05 / (1.0 + dist * 0.12);
		vec2 uv = texcoord + vec2(shift.x, -shift.y) * vec2(prisma.viewSize.y / prisma.viewSize.x, 1.0);
		if (waterSurface(uv) && !isSky(texture(depthTex, uv).r))
			color = texture(colorTex, uv).rgb;
		vec3 lin = toLinear(color);
		// Luanti's blue towards a dark, deep teal
		vec3 deep = (a.ambient * 0.35 + a.moonLight * 0.05) * vec3(0.20, 0.55, 0.50);
		lin = mix(vec3(luminance(lin)), lin, 0.5);
		lin = mix(lin, deep, options.water_murk * 0.85);

		float cosT = clamp(dot(-v, n), 0.0, 1.0);
		float fresnel = 0.02 + 0.98 * pow(1.0 - cosT, 5.0);
		if (options.water > 0.0) {
			vec3 refl = reflectionOf(a, view, player, world, n, v, 0.0, true);
			lin = mix(lin, refl, clamp(mix(0.12, 1.0, fresnel) * options.water, 0.0, 1.0) * clarity);
			lin += glint(a, n, v, mix(0.03, 0.08, a.w.rain), 0.02, player, world) * options.water * clarity;
		}
		fragColor = vec4(toSrgb(lin), 1.0);
		return;
	}

	// Wet streets and puddles
	Atmos a = atmosState();
	vec3 normal = gbufferNormal(texcoord);
	int kind = gbufferMaterial(texcoord);
	if (options.reflections <= 0.0 || dot(normal, normal) < 0.5 || kind == PRISMA_MAT_ENTITY ||
		kind == PRISMA_MAT_LIQUID_OPAQUE || !gbufferCovered(texcoord)) {
		fragColor = vec4(color, 1.0);
		return;
	}
	float wet = wetness(a, player, normal, gbufferSkyLight(texcoord));
	if (wet <= 0.01) {
		fragColor = vec4(color, 1.0);
		return;
	}
	float puddle = puddleMask(a, world, normal, wet);
	vec3 n = normal;
	if (puddle > 0.0) {
		vec2 ripples = rainRipples(world.xz, prisma.frameTimeCounter, a.w.rain) * (1.0 - smoothstep(8.0, 40.0, dist));
		n = normalize(mix(normal, normalize(vec3(-ripples.x, 1.0, -ripples.y)), puddle));
	}
	vec3 lin = toLinear(color);
	float cosT = clamp(dot(-v, n), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - cosT, 5.0);
	float rough = 1.0 - puddle;
	vec3 refl = reflectionOf(a, view, player, world, n, v, rough, true) * options.reflections;
	// A damp sheen everywhere, a mirror in the puddles
	float sheen = wet * mix(0.06, 0.45, fresnel) * (1.0 - puddle);
	float mirror = puddle * mix(0.3, 1.0, fresnel);
	lin = mix(lin + refl * sheen, refl, saturate(mirror) * clarity);
	lin += glint(a, n, v, mix(0.25, 0.05, puddle), 0.02, player, world) * mix(wet * 0.3, 1.0, puddle) * clarity;
	fragColor = vec4(toSrgb(lin), 1.0);
}
