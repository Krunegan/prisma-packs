// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Water and wet streets: waves, rain ripples, reflections traced on screen
	(SSR). Where the trace misses: land off screen through the overhead map,
	then what the camera sees far in that direction, then the sky map.
	Rough wet ground reflects the lamps blurred into long streaks.
	Reflections get the haze of the way back.
*/
#ifndef VERDIGRIS_WATER
#define VERDIGRIS_WATER

#include "fog.glsl"

#if REFLECTION_QUALITY == REFLECTION_QUALITY_LOW
const int SSR_STEPS = 14;
const int SSR_REFINE = 3;
const int WATER_LAND_STEPS = 12;
#elif REFLECTION_QUALITY == REFLECTION_QUALITY_MEDIUM
const int SSR_STEPS = 22;
const int SSR_REFINE = 4;
const int WATER_LAND_STEPS = 16;
#else
const int SSR_STEPS = 36;
const int SSR_REFINE = 6;
const int WATER_LAND_STEPS = 22;
#endif

// ---- Waves ---------------------------------------------------------------------------

// Moving value noise octaves: long swells with faster ripples
float waveHeight(vec2 p, float t, float storm)
{
	float h = vnoise2(p * 0.3 + WIND_DIR * t * 0.3) * 0.5;
	h += vnoise2(mat2(0.8, 0.6, -0.6, 0.8) * p * 0.85 - WIND_DIR.yx * t * 0.55) * 0.28;
	h += vnoise2(p * 2.1 + vec2(t * 0.8, -t * 0.45)) * 0.14;
	h += vnoise2(mat2(0.6, -0.8, 0.8, 0.6) * p * 4.7 + vec2(-t * 1.3, t * 0.9)) * 0.08;
	return h * (1.0 + storm * 1.5);
}

// Rain ripples: rings from random points; returns their slope (x, z)
vec2 rainRipples(vec2 p, float t, float rain)
{
	if (rain <= 0.01)
		return vec2(0.0);
	p *= 2.2;
	vec2 cell0 = floor(p);
	vec2 slope = vec2(0.0);
	for (int y = -1; y <= 1; y++)
		for (int x = -1; x <= 1; x++) {
			vec2 cell = cell0 + vec2(float(x), float(y));
			vec2 h = hash22(cell);
			if (h.x > rain * 0.9 + 0.1)
				continue;
			float age = fract(t * 1.1 + h.y);
			vec2 centre = cell + 0.2 + 0.6 * hash22(cell + 7.7);
			vec2 d = p - centre;
			float r = length(d);
			float front = r - age * 1.2;
			float ring = cos(front * 28.0) * exp(-front * front * 60.0) * (1.0 - age) * (1.0 - age);
			slope += d / max(r, 1e-3) * ring;
		}
	return slope * 0.6;
}

// World normal of open water at `world`, softened with distance
vec3 waterNormal(Atmos a, vec3 world, float dist)
{
	float t = prisma.frameTimeCounter;
	vec2 p = world.xz;
	float amp = options.water_waves * (0.6 + options.wind) * (1.0 - smoothstep(16.0, 120.0, dist) * 0.8);
	float e = 0.06;
	float h0 = waveHeight(p, t, a.w.storm);
	float hx = waveHeight(p + vec2(e, 0.0), t, a.w.storm);
	float hz = waveHeight(p + vec2(0.0, e), t, a.w.storm);
	vec2 slope = vec2(hx - h0, hz - h0) / e * amp * 0.13;
	slope += rainRipples(p, t, a.w.rain) * (1.0 - smoothstep(8.0, 40.0, dist));
	return normalize(vec3(-slope.x, 1.0, -slope.y));
}

// The surface normal: its face, with waves only on faces that look up
vec3 waterSurfaceNormal(Atmos a, vec2 uv, vec3 world, float dist)
{
	vec3 face = depthFaceNormal(uv);
	float level = smoothstep(0.7, 0.95, face.y);
	return normalize(face + (waterNormal(a, world, dist) - vec3(0.0, 1.0, 0.0)) * level);
}

// ---- Reflections -----------------------------------------------------------------------

// The sky and the clouds in direction `dir` (world), from the sky map
vec3 skyReflection(Atmos a, vec3 dir)
{
	vec3 d = normalize(vec3(dir.x, max(dir.y, 0.02), dir.z));
	return texture(skymap, skymapUv(d)).rgb + skyBodies(a, d);
}

/*
	Traces the reflection of `view` along `r` (view space). rgb = colour
	found (no fog), a = confidence (0 = use the sky); also returns the
	distance and where on screen it was found.
*/
vec4 traceReflection(vec3 view, vec3 r, float jitter, out float hitDist, out vec2 hitUv)
{
	hitDist = 0.0;
	hitUv = vec2(0.0);
#if REFLECTION_QUALITY == REFLECTION_QUALITY_SKY_ONLY
	return vec4(0.0);
#else
	float dist = length(view);
	float stepLen = 0.15 + dist * 0.02;
	vec3 p = view + r * stepLen * jitter;
	vec3 prev = view;
	for (int i = 0; i < SSR_STEPS; i++) {
		prev = p;
		p += r * stepLen;
		stepLen *= 1.2;
		if (p.z < prisma.nearPlane)
			return vec4(0.0);
		vec2 uv = viewToUv(p);
		if (!onScreenUv(uv))
			return vec4(0.0);
		float d = texture(depthTex, uv).r;
		if (isSky(d))
			continue;
		float sceneZ = viewPosition(uv, d).z;
		float diff = p.z - sceneZ;
		// Only beyond the reflecting point (not a post between camera and water)
		if (diff > 0.0 && diff < stepLen * 1.5 + 0.3 && sceneZ > view.z + 0.5) {
			// Halve the last step to find the surface
			vec3 lo = prev, hi = p;
			for (int k = 0; k < SSR_REFINE; k++) {
				vec3 mid = (lo + hi) * 0.5;
				vec2 muv = viewToUv(mid);
				float md = texture(depthTex, muv).r;
				if (!isSky(md) && mid.z > viewPosition(muv, md).z)
					hi = mid;
				else
					lo = mid;
			}
			vec2 huv = viewToUv(hi);
			// Fade at the screen edges and for rays coming back at the camera
			vec2 edge = smoothstep(0.0, 0.08, huv) * smoothstep(1.0, 0.92, huv);
			float conf = edge.x * edge.y * smoothstep(-0.1, 0.2, r.z + 0.25);
			// Water reflecting water: unreliable
			if (waterSurface(huv))
				conf *= 0.5;
			hitDist = length(hi - view);
			hitUv = huv;
			return vec4(toLinear(texture(colorTex, huv).rgb), conf);
		}
	}
	return vec4(0.0);
#endif
}

// The haze between a reflecting surface and what it reflects
vec3 hazeOnReflection(Atmos a, vec3 color, vec3 world, vec3 dirWorld, float dist)
{
	FogParams f = fogParams(a);
	float od = fogDepth(f, world, dirWorld, dist);
	float T = exp(-od);
	vec3 S = a.moonLight * PI * hazePhase(dot(dirWorld, a.lightDir)) * 0.6 + a.horizon * 0.6;
	return color * T + S * (1.0 - T);
}

/*
	Land off screen along the reflected ray, marched through the overhead
	map. Returns the distance where it went under the land, or -1.
*/
float overheadReflection(vec3 player, vec3 dir, float jitter)
{
	if (!prisma.overheadAvailable || dir.y <= -0.05)
		return -1.0;
	float t = 0.4 + 0.4 * jitter;
	float stepLen = 0.5;
	float before = 0.0;
	for (int i = 0; i < WATER_LAND_STEPS; i++) {
		vec3 p = player + dir * t;
		if (max(abs(p.x), abs(p.z)) > prisma.overheadDistance)
			return -1.0;
		if (p.y < overheadHeight(p)) {
			float mid = (before + t) * 0.5;
			vec3 q = player + dir * mid;
			return q.y < overheadHeight(q) ? mid : t;
		}
		before = t;
		t += stepLen;
		stepLen *= 1.22;
	}
	return -1.0;
}

// Colour of off-screen land at `p`: the scene if on screen, else dark ground in the night
vec3 landColour(Atmos a, vec3 p)
{
	vec4 clip = prisma.projectionMatrix * (prisma.viewMatrix * vec4(p, 1.0));
	if (clip.w > 0.0) {
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (onScreenUv(uv)) {
			float d = texture(depthTex, uv).r;
			float dist = length(p);
			if (!isSky(d) && abs(length(viewPosition(uv, d)) - dist) < 1.5 + 0.05 * dist)
				return toLinear(texture(colorTex, uv).rgb);
		}
	}
	return vec3(0.07, 0.10, 0.06) * (a.ambient + a.moonLight * hardShadow(p) * 0.5);
}

/*
	What is far along `dirWorld`, as the camera sees it (a far hill is in
	almost the same direction from the water). Off screen the edge is
	stretched, then `sky`. Only what is farther than `from` is mirrored.
*/
vec3 farReflection(Atmos a, vec3 world, vec3 dirWorld, vec3 sky, float from)
{
	vec3 s = prismaOnScreen(dirWorld);
	if (s.z <= 0.0)
		return sky;
	vec2 uv = clamp(s.xy, vec2(0.002), vec2(0.998));
	vec2 off = abs(s.xy - uv);
	float outside = max(off.x, off.y);
	if (outside > 0.15)
		return sky;
	float d = texture(depthTex, uv).r;
	if (isSky(d))
		return sky;
	float dist = length(viewPosition(uv, d));
	if (dist < from + 2.0)
		return sky;
	vec3 c = toLinear(texture(colorTex, uv).rgb);
	return mix(hazeOnReflection(a, c, world, dirWorld, dist), sky, smoothstep(0.08, 0.15, outside));
}

/*
	The reflection at a surface of roughness `rough` (0 = mirror): the trace,
	else land and far scene, else the sky. Rough surfaces see the lamps
	blurred and stretched (the glow buffer's mips around the hit).
*/
vec3 reflectionOf(Atmos a, vec3 view, vec3 player, vec3 world, vec3 n, vec3 v, float rough, bool trace)
{
	vec3 rWorld = reflect(v, n);
	vec3 sky = skyReflection(a, rWorld) * mix(1.0, 0.7, rough);
	vec3 far = sky;
	if (rough < 0.5) {
		float land = overheadReflection(player, rWorld, ign(gl_FragCoord.xy + 7.0));
		if (land > 0.0)
			far = hazeOnReflection(a, landColour(a, player + rWorld * land), world, rWorld, land);
		else
			far = farReflection(a, world, rWorld, sky, length(view));
	}
	if (!trace)
		return far;
	vec3 rView = normalize(mat3(prisma.viewMatrix) * rWorld);
	float hitDist;
	vec2 hitUv;
	vec4 hit = traceReflection(view, rView, ign(gl_FragCoord.xy), hitDist, hitUv);
	if (hit.a <= 0.0)
		return far;
	vec3 sharp = hit.rgb;
	if (rough > 0.0) {
		vec3 blurred = glowSample(hitUv, 2).rgb * 6.0 + glowSample(hitUv, 3).rgb * 4.0 + hit.rgb * 0.04;
		sharp = mix(sharp, blurred, rough);
	}
	return mix(far, hazeOnReflection(a, sharp, world, rWorld, hitDist), hit.a);
}

#endif
