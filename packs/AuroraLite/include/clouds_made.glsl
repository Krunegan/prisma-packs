// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// What a pixel of cloudMap holds. Needs hour.glsl, air.glsl and clouds.glsl

float curtains(vec2 p, float t)
{
	vec2 warp = vec2(vnoise2(p * 0.18 + vec2(t * 0.02, 1.7)), vnoise2(p * 0.18 + vec2(4.3, -t * 0.015)));
	float v = p.y * 0.12 + p.x * 0.04 + (warp.x - 0.5) * 3.0 + (vnoise2(p * 0.7 + t * 0.05) - 0.5) * 0.4;
	float u = p.x * 0.12 - p.y * 0.04 + (warp.y - 0.5) * 2.0;
	float north = mix(0.35, 1.0, smoothstep(-20.0, 20.0, p.y));
	float there = smoothstep(0.3, 0.7, vnoise2(p * 0.04 + vec2(t * 0.004, 9.1)) * north + 0.15 * north);
	return pow(1.0 - abs(fract(v) - 0.5) * 2.0, 14.0) * (0.35 + 0.65 * vnoise2(vec2(u * 30.0, t * 0.35))) * there;
}

vec3 northernLights(Atmos a, vec3 dir, float jitter)
{
	float amount = options.northern_lights * a.night * (1.0 - a.overcast);
	if (amount <= 0.001 || dir.y <= 0.0)
		return vec3(0.0);
	vec3 sum = vec3(0.0);
	const int N = 20;
	for (int i = 0; i < N; i++) {
		float f = (float(i) + jitter) / float(N);
		vec3 tint = mix(vec3(0.05, 1.0, 0.45), vec3(0.05, 0.75, 1.0), smoothstep(0.05, 0.3, f));
		tint = mix(tint, vec3(0.55, 0.15, 1.0), smoothstep(0.3, 0.75, f));
		sum += tint * (curtains(dir.xz / (dir.y + 0.06) * (3.0 + f * 4.8), prisma.frameTimeCounter) * exp(-f * 1.8) * smoothstep(0.0, 0.06, f));
	}
	return sum / float(N) * (smoothstep(0.0, 0.15, dir.y) * amount * 1.4);
}

float cloudPhase(float c)
{
	return 0.4 * hgPhase(c, -0.2) + 0.6 * hgPhase(c, 0.85) + 0.5 * hgPhase(c, 0.3);
}

vec4 cloudsMarched(Atmos a, vec3 eye, vec3 dir, float jitter)
{
	float first = (CLOUD_LOW - eye.y) / dir.y, last = min((CLOUD_LOW + CLOUD_THICK - eye.y) / dir.y, 8000.0);
	if (!options.clouds || last <= first)
		return vec4(0.0);
	bool moon = a.night > 0.5 && prisma.moonDirection.y > 0.0;
	vec3 to = moon ? prisma.moonDirection : prisma.sunDirection;
	vec3 beam = moon ? a.moonLight * PI * 0.9 : a.sunTop * mix(1.0, 0.6, a.overcast) * PI * 2.6;
	float c = dot(dir, to), phase = cloudPhase(c);
	vec3 top = mix(a.zenith, a.horizon, 0.5) * 3.0, base = a.horizon * 0.55 + a.sunLight * 0.06;
	float stride = (last - first) / float(CLOUD_STEPS), t = first + stride * jitter, left = 1.0;
	vec3 light = vec3(0.0);
	int detail = first < 1700.0 ? 3 : 2; // the map has no texels for more
	for (int i = 0; i < CLOUD_STEPS && left > 0.01; i++, t += stride) {
		vec3 p = eye + dir * t;
		float d = cloudDensity(p, detail);
		if (d <= 0.002)
			continue;
		float h = unit((p.y - CLOUD_LOW) / CLOUD_THICK), depth = cloudDepth(p, to, jitter);
		// Light turned once, a few times, many times
		float lit = 0.0, share = 1.0, reach = 1.0, sharp = 1.0;
		for (int k = 0; k < 3; k++) {
			lit += share * exp(-depth * reach) * mix(1.0 / (4.0 * PI), phase, sharp);
			share *= 0.55;
			reach *= 0.35;
			sharp *= 0.5;
		}
		float powder = 1.0 - exp(-d * SIGMA * 35.0) * 0.55;
		powder = mix(1.0, powder, unit(1.0 - abs(c)) * 0.8 + 0.2);
		float keep = exp(-d * SIGMA * stride);
		light += left * (1.0 - keep) * (beam * lit * powder + mix(base, top, h * h) * (0.3 + 0.7 * h));
		left *= keep;
	}
	// Far ones melt into the haze of the horizon
	return vec4(light, 1.0 - left) * ((1.0 - smoothstep(600.0, 3000.0, first) * 0.45) * (1.0 - smoothstep(1700.0, 4200.0, first)));
}

// `sky`: which of the three
vec4 cloudsMade(Atmos a, ivec2 pixel, int sky, bool begins)
{
	vec2 at = (vec2(pixel) + 0.5) / float(CLOUD_SIDE), off = at * 2.0 - 1.0;
	if (!prisma.sunAvailable || dot(off, off) > 1.02)
		return vec4(0.0);
	vec3 dir = cloudDirection(at);
	dir = normalize(vec3(dir.x, max(dir.y, 0.004), dir.z));
	vec3 eye = cloudAnchor(sky);
	float jitter = fract(52.9829189 * fract(dot(vec2(pixel), vec2(0.06711056, 0.00583715))) + float(prisma.frameCounter / CLOUD_TURN % 32) * 0.6180340);
	vec4 c = cloudsMarched(a, eye, dir, jitter);
	vec4 air = airOverSky(dir, stateAt(AIR_SKY), stateAt(AIR_SUN));
	c.rgb = (c.rgb + northernLights(a, dir, jitter) * (1.0 - c.a)) * air.a + air.rgb * c.a;
	if (!begins) {
		// With the sky before it, it has the steps of many
		vec4 before = cloudsIn((sky + 2) % 3, dir, eye);
		c = mix(c, clamp(before, c * 0.5 - 0.03, c * 1.6 + 0.03), 0.6);
	}
	return c;
}
