// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// Waves, the sky and the land mirrored in them, the sun's sparkle, and a teal
// that closes with the depth. Needs light.glsl, cloudmap.glsl and air.glsl

float waveHeight(vec2 p, float t)
{
	float h = vnoise2(p * 0.3 + WIND_DIR * t * 0.3) * 0.5;
	h += vnoise2(mat2(0.8, 0.6, -0.6, 0.8) * p * 0.85 - WIND_DIR.yx * t * 0.55) * 0.28;
	return h + vnoise2(p * 2.1 + vec2(t * 0.8, -t * 0.45)) * 0.14;
}

vec3 waveNormal(vec2 p, float far)
{
	const float E = 0.08;
	float t = prisma.frameTimeCounter, h = waveHeight(p, t);
	vec2 slope = vec2(waveHeight(p + vec2(E, 0.0), t) - h, waveHeight(p + vec2(0.0, E), t) - h) / E;
	slope *= options.water_waves * (1.0 - smoothstep(16.0, 120.0, far) * 0.8) * 0.125;
	return normalize(vec3(-slope.x, 1.0, -slope.y));
}

// Nodes of water behind the surface along `dir`
float waterWay(vec3 world, vec3 dir)
{
	float use = gridUse(world), way = 0.0, stride = 0.45, t = 0.3;
	float guess = 3.0 / max(-dir.y, 0.2);
	if (use <= 0.0)
		return guess;
	for (int i = 0; i < 6; i++) {
		float open = worldSample(lampField, world + dir * t).a;
		way += open * stride;
		if (open < 0.15)
			break;
		t += stride;
		stride *= 1.6;
	}
	return mix(guess, way, use);
}

float landFar = 0.0;
// What a ray meets in the last picture. a: 0 if nothing it can show
vec4 landTowards(vec3 from, vec3 dir)
{
	int steps = MIRROR_STEPS[options.profile];
	if (steps == 0)
		return vec4(0.0);
	from += prisma.cameraPosition - prisma.prevCameraPosition;
	vec3 a = (prisma.prevViewMatrix * vec4(from, 1.0)).xyz, b = mat3(prisma.prevViewMatrix) * dir;
	vec4 clipA = prisma.prevProjectionMatrix * vec4(a, 1.0), clipB = prisma.prevProjectionMatrix * vec4(b, 0.0);
	float grow = steps == 10 ? 1.62 : 1.32, t = 0.6, before = 0.0;
	vec2 uv = vec2(0.0);
	bool met = false;
	for (int k = 0; k < steps && !met; k++) {
		vec4 clip = clipA + clipB * t;
		uv = clip.xy / clip.w * 0.5 + 0.5;
		if (clip.w <= 0.05 || uv.y < 0.0 || uv.y > 1.0)
			return vec4(0.0);
		uv.x = clamp(uv.x, 0.004, 0.996); // past the sides, more of what is at them
		met = a.z + b.z * t > textureLod(seen, uv, 0.0).a + 0.05;
		if (!met) {
			before = t;
			t = t * grow + 0.35;
		}
	}
	if (!met)
		return vec4(0.0);
	float mid = t;
	for (int j = 0; j < 4; j++) {
		mid = 0.5 * (before + t);
		vec4 clip = clipA + clipB * mid;
		uv = clip.xy / clip.w * 0.5 + 0.5;
		uv.x = clamp(uv.x, 0.004, 0.996);
		if (a.z + b.z * mid > textureLod(seen, uv, 0.0).a)
			t = mid;
		else
			before = mid;
	}
	vec4 hit = textureLod(seen, uv, 0.0);
	// Behind something near, not on it. Behind a far tree there is more forest, not sky
	if (hit.a < 12.0 && abs(a.z + b.z * mid - hit.a) > 1.2 + 0.08 * hit.a)
		return vec4(0.0);
	landFar = hit.a;
	return vec4(hit.rgb, smoothstep(0.0, 0.06, uv.y) * smoothstep(0.0, 0.06, 1.0 - uv.y));
}

vec3 skyMirrored(vec3 dir)
{
	vec4 clouds = cloudsTowards(dir);
	return domeTowards(dir) * (1.0 - clouds.a) + clouds.rgb;
}

// rgb: its light, a: how much it hides of what is under it
vec4 waterLight(vec3 own, vec3 place, vec3 normal, vec3 view, float far)
{
	vec3 world = place + prisma.cameraPosition, to = prisma.lightDirection;
	float open = greyOf(textureLight(vec3(banks.x)));
	vec4 sunlit = stateAt(SUNLIT);
	vec3 lamps = lampsOn(world, vec3(0.0, 1.0, 0.0), gridUse(world));
	float sun = sunlit.a > 0.0 && banks.x > 0.02 ? sunReaches(place, vec3(0.0, 1.0, 0.0), max(to.y, 0.05), banks.x) * cloudShade(place) : 0.0;
	vec3 around = withSky(stateAt(FILL_UP).rgb * open + sunlit.rgb * mix(open, sun * 0.7, sunlit.a), lamps);
	vec3 tint = mix(vec3(0.10, 0.66, 0.76), own / max(mostOf(own), 1e-3) * 0.8, 0.18);

	if (abs(normal.y) < 0.4) {
		// Falling: its own texture, whiter where that is lighter
		float foam = smoothstep(0.30, 0.75, greyOf(sqrt(own)));
		return vec4(mix(tint * tint * 0.6, vec3(0.75, 0.85, 0.92), 0.15 + 0.6 * foam) * around, 0.55 + 0.35 * foam);
	}
	vec3 n = waveNormal(world.xz, far);
	if (eyeInLiquid()) {
		// From below: the sky through a round window
		float window = smoothstep(0.50, 0.74, abs(dot(view, n)));
		vec3 sky = skyMirrored(normalize(vec3(view.x, max(view.y, 0.05), view.z) - (n - vec3(0.0, 1.0, 0.0)) * 0.6)) * open;
		return vec4(mix(tint * tint * around * 0.3, sky, window), mix(0.92, 0.5, window));
	}
	float bend = 1.0 - clamp(-dot(view, n), 0.0, 1.0), two = bend * bend;
	float mirror = (0.03 + 0.97 * two * two * bend) * options.water;
	vec3 down = normalize(vec3(view.x, view.y - 0.35, view.z)); // it bends the way there
	float way = waterWay(world, down);
	vec3 lost = (vec3(1.05, 1.0, 1.0) - tint) * (0.03 + 0.24 * options.water_tint);
	vec3 left = exp(-lost * way * (1.0 - down.y));
	vec3 body = tint * tint * around * 0.55;

	vec3 dir = reflect(view, n);
	dir.y = abs(dir.y) + 0.004;
	dir = normalize(dir);
	vec3 mirrored = skyMirrored(normalize(dir + vec3(0.0, 0.03, 0.0))) * smoothstep(0.0, 0.3, open);
	vec4 land = mirror > 0.06 ? landTowards(place, dir) : vec4(0.0);
	land.rgb = mix(domeTowards(vec3(dir.x, 0.02, dir.z)), land.rgb, exp(-stateAt(AIR_SKY).a * landFar) * (1.0 - smoothstep(0.7, 1.0, landFar / max(prisma.fogDistance, 1.0))));
	mirrored = mix(mirrored, land.rgb, land.a * smoothstep(0.06, 0.12, mirror));
	vec3 light = mirrored * mirror + body * (1.0 - left) * (1.0 - mirror);
	if (sun > 0.0) {
		vec3 h = normalize(to - view);
		float nh = max(dot(n, h), 0.0), d = nh * nh * (0.0016 - 1.0) + 1.0;
		float f = 0.02 + 0.98 * pow(1.0 - max(dot(h, -view), 0.0), 5.0);
		vec3 spark = stateAt(AIR_SUN).rgb / PI * min(0.0016 / (d * d) * f / (4.0 * max(dot(n, -view), 0.05)), 120.0) * sun * options.water;
		light += spark;
	}
	// One number hides all colours alike: that of the colour water stops most,
	// and what is missing of the others comes from a bottom like most. They mix as
	// square roots
	float least = leastOf(left) * (1.0 - mirror), whole = 1.0 - sqrt(least) * (1.0 - min(greyOf(light) * 0.02, 1.0));
	vec3 bottom = vec3(0.17, 0.16, 0.12) * around;
	light += (left * (1.0 - mirror) - least) * bottom;
	vec3 shown = (sqrt(light + least * bottom) - sqrt(least * bottom)) / max(whole, 0.05);
	return vec4(shown * shown, whole);
}
