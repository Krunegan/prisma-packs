// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#include "colour.glsl"
#include "hour.glsl"

// Leaves hide their own noise: one look at the map is enough for them, four for
// the rest. While the sun moves on from one map to the next, some pixels take each
float sunSeen(vec3 place, vec3 n, bool thin)
{
	if (!prisma.shadowAvailable)
		return 1.0;
	float dots = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
	bool late = dots < prisma.shadowBlend;
	float texel = 2.0 * prisma.shadowDistance / prisma.shadowMapSize.x;
	vec3 p = place + n * (thin ? 0.10 : texel * 1.6) + prisma.lightDirection * (thin ? 0.12 : texel * 0.5);
	vec3 s = ((late ? prisma.shadowMatrix : prisma.shadowMatrixPrev) * vec4(p, 1.0)).xyz;
	if (thin)
		return late ? prismaShadowTap(shadowTex, s.xy, s.z) : prismaShadowTap(shadowTexPrev, s.xy, s.z);
	float seen = 0.0;
	for (int i = 0; i < 4; i++) {
		float a = (dots + float(i)) * 1.5707963;
		vec2 o = vec2(cos(a), sin(a)) * 1.3 / prisma.shadowMapSize;
		seen += (late ? prismaShadowTap(shadowTex, s.xy + o, s.z) : prismaShadowTap(shadowTexPrev, s.xy + o, s.z)) * 0.25;
	}
	return seen;
}

// thin: 0 rock, 1 plants, 2 leaves. low: 1 at the foot of a plant
vec3 lightOn(vec3 albedo, vec3 place, vec3 n, vec3 view, vec2 bank, float sunThere, int thin, float low)
{
	vec3 L = prisma.lightDirection;
	float sky = bank.x * mix(bank.x, 1.0, 0.32), far = length(place.xz) / max(prisma.shadowDistance, 1.0);
	float seen = dot(place, place) > 0.0 ? sunSeen(place, n, thin > 0) : 1.0;
	seen = mix(seen, 1.0, smoothstep(0.85, 1.0, far)) * mix(smoothstep(0.02, 0.35, bank.x), smoothstep(0.62, 0.98, bank.x), smoothstep(0.75, 1.0, far));
	float turn = dot(n, L);
	float facing = thin > 0 ? max(turn * 0.62 + 0.30, 0.0) : max(turn, 0.0);
	vec3 beam = hourSun() * seen * sunThere;
	vec3 light = beam * facing;
	vec3 round_ = n.y > 0.0 ? mix(hourAround(), hourAbove(), n.y) : mix(hourAround(), hourBelow(), -n.y);
	float hollow = thin == 1 ? mix(1.0, 0.14, low * low) : 1.0;
	light = (light * mix(1.0, hollow, 0.6) + round_ * sky * hollow);
	vec3 c = albedo * light;
	if (thin > 0) {
		float through = pow(max(dot(view, L), 0.0), 5.0) * 1.5 + 0.16;
		c += pow(albedo, vec3(0.80)) * vec3(0.95, 1.0, 0.42) * beam * through * hollow * smoothstep(-0.05, 0.12, L.y);
		float sheen = pow(max(dot(normalize(L - view), n), 0.0), 9.0) * pow(1.0 - max(dot(-view, n), 0.0), 2.0);
		c += (beam * 0.16 + round_ * sky * 0.05) * sheen * hollow;
	}
	float lamp = bank.y * bank.y;
	c += albedo * (vec3(1.0, 0.52, 0.20) * lamp * lamp * 4.2 + vec3(1.0, 0.62, 0.32) * lamp * 0.9) * options.lamps / max(hourScale(), 1e-3) * mix(0.35, 1.0, smoothstep(0.25, 0.0, sky));
	return c + albedo * 0.004 / max(hourScale(), 1e-3);
}

vec3 toScene(vec3 light) { return toScreen(light * hourScale()); }
vec3 fromScene(vec3 c) { return fromScreen(c) / max(hourScale(), 1e-4); }
