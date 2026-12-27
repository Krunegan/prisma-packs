// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#include "wet.glsl"
#include "light.glsl"
#include "noise.glsl"
#include "dome.glsl"
#include "haze.glsl"
#include "clouds.glsl"

vec2 slope(vec2 p, float far)
{
	float t = prisma.frameTimeCounter * 0.02;
	vec2 s = vec2(0.0);
	float a = 1.0, f = 0.035;
	for (int i = 0; i < 4; i++) {
		vec2 q = p * f + t * (i % 2 == 0 ? vec2(1.0, 0.6) : vec2(-0.7, 0.9)) * (1.0 + float(i) * 0.5);
		const float e = 0.004;
		s += vec2(drift2(q + vec2(e, 0.0)).z - drift2(q - vec2(e, 0.0)).z, drift2(q + vec2(0.0, e)).z - drift2(q - vec2(0.0, e)).z) * a * exp(-far * f * 0.35);
		f *= 2.1;
		a *= 0.72;
		p = mat2(0.80, 0.60, -0.60, 0.80) * p;
	}
	return s;
}

#ifdef PRISMA_WATER_MIRROR
// The world as the water sees it, lit here with the light of its places
vec3 inMirror(vec3 place, vec3 way, vec3 sky, vec3 haze)
{
	float away = waterMirrorSky(texcoord) ? 70.0 : min(distance(playerPosition(texcoord, texture(waterMirrorDepthTex, texcoord).r), place), 70.0);
	vec2 uv = waterMirrorAt(place, way, away);
	if (waterMirrorSky(uv))
		return sky;
	vec3 at = waterMirrorPosition(uv), n = waterMirrorNormal(uv);
	int mat = waterMirrorMaterial(uv);
	int thin = mat == PRISMA_MAT_LEAVES ? 2 : mat == PRISMA_MAT_PLANTS ? 1 : 0;
	if (dot(n, n) < 0.5)
		n = vec3(0.0, 1.0, 0.0);
	vec2 bank = texture(waterMirrorLightTex, uv).rg;
	vec3 own = fromScreen(texture(waterMirrorAlbedoTex, uv).rgb);
	vec3 c = lightOn(own, at, n, normalize(at - place), bank, cloudShade(at + prisma.cameraPosition), thin, 0.0) * hourScale();
	return mix(haze, c, exp(-distance(at, place) * 0.0035 * hourMist()));
}
#endif

void main()
{
	fragColor = texture(colorTex, texcoord);
	if (!isWater(texcoord) || prisma.liquidColor.a > 0.0)
		return;
	float depth = texture(depthTex, texcoord).r;
	vec3 place = playerPosition(texcoord, depth), world = place + prisma.cameraPosition;
	vec3 flat_ = cross(dFdx(place), dFdy(place));
	bool level = abs(flat_.y) > 0.6 * length(flat_);
	float far = length(place);
	vec3 view = place / far;
	vec2 s = slope(world.xz, far) * 0.75;
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	vec3 way = reflect(view, normalize(vec3(-s.x * 0.45, 1.0, -s.y * 0.45)));
	way.y = abs(way.y) + 0.01;
	way = normalize(way);
	float sky = gbufferSkyLight(texcoord);
	float open_ = hourScale() * smoothstep(0.1, 0.8, sky);
	vec3 seen = domeSee(way, 2.0).rgb * open_;

#ifdef PRISMA_WATER_MIRROR
	bool still = prisma.waterMirrorAvailable && abs(world.y - prisma.waterMirrorHeight) < 0.3;
	if (still)
		seen = inMirror(place, way, seen, hazeSee(way) * open_);
#else
	const bool still = false;
#endif
	int steps = still ? 0 : options.profile == PROFILE_LOW ? 12 : options.profile == PROFILE_MEDIUM ? 22 : 40;
	vec3 at = (prisma.viewMatrix * vec4(place, 1.0)).xyz, go = mat3(prisma.viewMatrix) * way;
	float jump = max(0.35, far * 0.035), t = jump * (0.4 + 0.6 * fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))));
	for (int i = 0; i < steps; i++) {
		vec3 p = at + go * t;
		vec4 c = prisma.projectionMatrix * vec4(p, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (c.w <= 0.0 || any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))))
			break;
		float z = texture(depthTex, uv).r;
		float there = viewPosition(uv, z).z;
		if (!isSky(z) && there < p.z && there > p.z - jump * 2.5 && !isWater(uv)) {
			vec2 e = min(uv, 1.0 - uv);
			seen = mix(seen, fromScreen(texture(colorTex, uv).rgb), smoothstep(0.0, 0.10, min(e.x, e.y)));
			break;
		}
		t += jump;
		jump *= 1.17;
	}
	float turn = max(dot(-view, n), 0.0);
	float mirror = 0.07 + 0.93 * pow(1.0 - turn, 3.4);
	mirror = min(mirror * 0.86, 0.80) * (level || prisma.cameraPosition.y - world.y > 0.0 ? 1.0 : 0.3);
	vec3 c = mix(fromScreen(fragColor.rgb), seen * vec3(0.98, 1.0, 0.88), mirror);

	vec3 L = prisma.lightDirection, h = normalize(L - view);
	vec3 rough = normalize(n + vec3(drift2(world.xz * 0.23 + prisma.frameTimeCounter * 0.03).x - 0.5, 0.0, drift2(world.zx * 0.27 - prisma.frameTimeCounter * 0.026).x - 0.5) * 0.16);
	float sharp = pow(max(dot(rough, h), 0.0), 420.0) * 14.0 + pow(max(dot(n, h), 0.0), 60.0) * 0.25;
	sharp *= smoothstep(0.9, 0.5, far / max(prisma.fogDistance, 1.0));
	float lit = shadowVisibility(place, vec3(0.0, 1.0, 0.0), 1.5) * cloudShade(world) * smoothstep(0.5, 0.9, sky);
	c += hourSun() * hourScale() * sharp * lit * (0.10 + mirror);
	fragColor.rgb = toScreen(c);
}
