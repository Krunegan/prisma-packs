// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Metal, gems, ice and glass mirror the world: what the screen shows of it,
	then the nodes of the world grid (also behind the camera), then the sky.
	Prisma 1.1 and older don't say what things are made of (PRISMA_SURFACES).
*/
#ifndef AURORA_SHINE
#define AURORA_SHINE

#if defined(PRISMA_SURFACES) && defined(AURORA_GRID) && MIRROR_REACH > 0
#define AURORA_SHINES

#include "water.glsl"

struct Finish {
	float mirror;     // reflected looking straight at it; 0 = matte
	float roughness;  // of the highlight of the sun
	float tinted;     // 1 = reflections take the colour of the surface
};

Finish finishOf(int surface)
{
	if (surface == PRISMA_SURFACE_METAL)
		return Finish(0.42, 0.28, 1.0);
	if (surface == PRISMA_SURFACE_GEM)
		return Finish(0.14, 0.10, 0.3);
	if (surface == PRISMA_SURFACE_ICE)
		return Finish(0.08, 0.12, 0.0);
	if (surface == PRISMA_SURFACE_GLASS)
		return Finish(0.06, 0.05, 0.0);
	return Finish(0.0, 1.0, 0.0);
}

// The light of a node that is seen in a reflection
vec3 nodeLit(Atmos a, vec3 at, vec3 face, vec3 albedo)
{
	GridLight g = gridLight(at, face);
	vec3 day = vec3(0.0);
	if (prisma.sunAvailable) {
		float share = a.directShare * saturate(prismaLuantiShadowStrength(1.0) * 2.0);
		float sun = smoothstep(0.0, 0.2, dot(face, a.lightDir)) * smoothstep(0.0, 0.05, g.sky);
		if (sun > 0.0)
			sun *= hardShadow(at + face * 0.05 - prisma.cameraPosition);
		day = normalizeLum(a.directLight + vec3(1e-5)) * 1.2 * directGain(a) * share * sun +
			(1.0 - share) * options.sky_light * mix(0.5, 0.85, a.day) * g.sky;
		day *= dayTint(a) * toLinear(min(prisma.dayLight, vec3(1.0)) * faceShade(face));
		day += g.bounce * options.bounce;
	}
	return albedo * withSky(day, g.lamps * options.torch_brightness * LAMP_LEVEL);
}

/*
	What the grid has along `dir` from `from` (absolute), `far` from the
	camera. `none`: the light where it has nothing and no sky gets to.
*/
vec3 gridReflection(Atmos a, vec3 from, vec3 dir, float far, vec3 none)
{
	vec3 at = from + 0.5;
	ivec3 cell = ivec3(floor(at)), way = ivec3(sign(dir));
	vec3 each = 1.0 / max(abs(dir), vec3(1e-4));
	vec3 within = at - vec3(cell);
	vec3 next = mix(within, 1.0 - within, greaterThan(dir, vec3(0.0))) * each;
	vec3 through = vec3(1.0), glow = vec3(0.0);
	float gone = 0.0;
	// Texels of a node's texture in a pixel, for each node of distance
	float grain = 32.0 * prisma.texelSize.y / prisma.projectionMatrix[1][1];
	int most = min(MIRROR_REACH, int(prisma.worldSize.x));
	for (int i = 0; i < most; i++) {
		float before = gone;
		gone = min(next.x, min(next.y, next.z));
		bvec3 side = lessThanEqual(next, vec3(gone));
		cell += ivec3(side) * way;
		next += vec3(side) * each;
		if (!worldInside(cell)) {
			gone = before;
			break;
		}
		int kind;
		vec3 color = worldColor(cell, kind);
		if (kind == PRISMA_CELL_EMPTY)
			continue;
		vec4 light = worldLight(cell);
		vec3 shining = light.a > 0.0 ? evenColor(light.rgb) * (light.a / 14.0) : vec3(0.0);
		if (kind == PRISMA_CELL_PARTIAL) { // torches, plants: they cover little
			glow += through * shining * 0.5;
			continue;
		}
		vec3 hit = from + dir * gone;
		vec3 face = -vec3(side) * vec3(way);
		if (dot(face, face) > 1.0)
			face = side.y ? vec3(0.0, float(-way.y), 0.0) : vec3(float(-way.x), 0.0, 0.0);
		vec4 seen = worldTexture(cell, face, hit, log2(max((far + gone) * grain, 1.0)));
		if (kind == PRISMA_CELL_LEAVES && seen.a < 0.5)
			continue;
		if (kind == PRISMA_CELL_TRANSLUCENT && light.a <= 0.0 && seen.a < 0.7) {
			through *= glassDye(color, true);
			continue;
		}
		color = seen.rgb;
		vec3 lit = light.a > 0.0 ? color * 1.8 + shining * 0.2 : nodeLit(a, hit, face, color);
		return glow + through * hazeOnReflection(a, lit, from, dir, gone);
	}
	vec3 end = from + dir * max(gone - 0.5, 0.0);
	float open = smoothstep(0.1, 0.5, max(worldSample(dayField, end).a - 1.0, 0.0) / UNDYED);
	vec3 beyond = dir.y > 0.0 ? skyReflection(dir) : landColour(a, end + dir * 8.0 - prisma.cameraPosition);
	return glow + through * mix(none, beyond, open);
}

// `lit`: the surface as it is without reflections (linear)
vec3 shine(Atmos a, vec3 lit, vec2 uv, vec3 view, vec3 v, float dist)
{
	vec3 world = v * dist + prisma.cameraPosition;
	float use = options.shine * worldFade(world) * gridReady(world);
	if (use <= 0.0)
		return lit;
	int surface = gbufferSurface(uv);
	vec3 n = gbufferNormal(uv);
	int kind;
	// The G-buffer has what is behind clear glass
	ivec3 cell = worldCellAt(v * (dist + 0.02));
	vec3 own = worldColor(cell, kind);
	bool pane = kind == PRISMA_CELL_TRANSLUCENT && worldSurface(cell) != surface;
#ifdef AURORA_LAYERS
	if (gbufferGlass(uv).a > 0.0) {
		surface = gbufferGlassSurface(uv);
		n = depthFaceNormal(uv);
		pane = true;
	} else
#endif
	if (pane) {
		surface = worldSurface(cell);
		n = depthFaceNormal(uv);
	}
	Finish f = finishOf(surface);
	if (f.mirror <= 0.0 || dot(n, n) < 0.5)
		return lit;

	float facing = saturate(dot(-v, n));
	float fresnel = f.mirror + (1.0 - f.mirror) * (1.0 - 0.6 * f.roughness) * pow(1.0 - facing, 5.0);
	vec3 r = reflect(v, n);
	float hitDist;
	vec4 hit = traceReflection(view, normalize(mat3(prisma.viewMatrix) * r), ign(gl_FragCoord.xy), hitDist);
	vec3 seen = hit.a < 0.99 ? gridReflection(a, world + n * 0.02, r, dist, lit) : vec3(0.0);
	if (hit.a > 0.0)
		seen = mix(seen, hazeOnReflection(a, hit.rgb, world, r, hitDist), hit.a);
	if (pane)
		own = vec3(1.0);
	vec3 tint = mix(vec3(1.0), own / max(maxOf(own), 1e-3), f.tinted * (1.0 - pow(1.0 - facing, 5.0)));
	vec3 L = a.lightDir;
	float nl = dot(n, L);
	if (nl > 0.0 && prisma.sunAvailable) {
		vec3 h = normalize(L - v);
		float nh = max(dot(n, h), 0.0), a2 = f.roughness * f.roughness;
		float d = nh * nh * (a2 - 1.0) + 1.0;
		float peak = min(a2 / (4.0 * max(facing, 0.05) * d * d), 60.0);
		seen += a.directLight * peak * hardShadow(world + n * 0.05 - prisma.cameraPosition) * cloudShadow(world, L, 1);
	}
	return mix(lit, seen * tint, saturate(fresnel * use));
}

#endif
#endif
