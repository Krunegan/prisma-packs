// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma target hour
#include "colour.glsl"
#include "dome.glsl"
#include "air.glsl"
#include "night.glsl"
#include "dusk.glsl"
#include "hour.glsl"

void main()
{
	int i = int(gl_FragCoord.x);
	vec3 sun = prisma.sunDirection;
	float dust = 0.011 + 0.012 * exp(-sun.y * sun.y * 14.0);
	bool day = dot(prisma.lightDirection, sun) > 0.0;
	vec3 beam = day ? lightThrough(0.05, max(sun.y, 0.0), dust) * smoothstep(-0.01, 0.08, sun.y)
		: MOONLIGHT * smoothstep(-0.05, -0.2, sun.y);
	float dusk = day ? duskNow(sun.y) : 0.0;
	beam = tinted(beam, vec3(1.42, 0.92, 0.66), dusk * 0.6);
	vec3 up = domeSee(vec3(0.0, 1.0, 0.0), 6.0).rgb, around = vec3(0.0);
	for (int k = 0; k < 6; k++) {
		float a = 1.0472 * float(k);
		vec3 d = normalize(vec3(cos(a), 0.35, sin(a)));
		vec3 s = domeSee(d, 6.0).rgb;
		around += s / 6.0;
		up += s * 0.25;
	}
	up /= 2.5;
	vec3 below = (beam * max(sun.y, 0.0) * 0.9 + up) * vec3(0.10, 0.11, 0.055);
	float mid = grey(beam) * max(abs(prisma.lightDirection.y), 0.22) + grey(up);
	float night = nightNow(sun.y);
	float scale = options.exposure * mix(mix(1.25, 0.72, dusk), 0.70, night) / pow(max(mid, 0.004), 0.80);

	vec4 kept = texelFetch(hour, ivec2(4, 0), 0);
	bool first = texelFetch(hour, ivec2(5, 0), 0).a < 0.5;
	float seen = 0.0, open_ = 0.0;
	for (int k = 0; k < 24; k++) {
		vec2 at = (vec2(k % 6, k / 6) + 0.5) / vec2(6.0, 4.0);
		open_ += (isSky(texture(depthTex, at).r) ? 1.0 : texture(colorTex, at).a) / 24.0;
		seen += log(grey(textureLod(glow3, at, 0.0).rgb) + 0.004) / 24.0;
	}
	open_ = smoothstep(0.1, 0.45, open_);
	float eye = clamp(pow(0.17 / exp(seen), 0.30), 0.80, mix(2.0, 1.3, night));
	eye = first || prisma.frameTime > 0.4 ? eye : mix(kept.g, eye, 1.0 - exp(-prisma.frameTime * 1.3));
	open_ = first || prisma.frameTime > 0.4 ? open_ : mix(kept.a, open_, 1.0 - exp(-prisma.frameTime * 2.0));
	float shut = 0.0, looked = 0.0;
	for (int k = 0; k < 21; k++) {
		float a = (float(k % 7) - 3.0) * 0.11;
		vec2 flat_ = mat2(cos(a), sin(a), -sin(a), cos(a)) * normalize(sun.xz + 1e-4);
		vec4 p = prisma.projectionMatrix * vec4(mat3(prisma.viewMatrix) * vec3(flat_.x, 0.012 + 0.014 * float(k / 7), flat_.y) * 100.0, 1.0);
		vec2 at = p.xy / p.w * 0.5 + 0.5;
		if (p.w <= 0.0 || any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0))))
			continue;
		looked += 1.0;
		shut += isSky(texture(depthTex, at).r) ? 0.0 : 1.0;
	}
	float shutKept = first ? 0.0 : hourShut();
	shut = looked > 0.0 ? smoothstep(0.15, 0.6, shut / looked) : shutKept;
	shut = first || prisma.frameTime > 0.4 ? shut : mix(shutKept, shut, 1.0 - exp(-prisma.frameTime * 2.5));
	float mist = options.haze * (0.45 + exp(-sun.y * sun.y * 9.0) * smoothstep(-0.25, 0.0, sun.y) * (prisma.timeOfDay > 0.5 ? 0.15 : 0.75));

	vec4 r = vec4(0.0);
	if (i == 0) r = vec4(beam, shut);
	else if (i == 1) r = vec4(up * 1.15, 1.0);
	else if (i == 2) r = vec4(around * 0.62 + below * 0.8, 1.0);
	else if (i == 3) r = vec4(below * 2.2 + around * 0.08, 1.0);
	else if (i == 4) r = vec4(scale, eye, mist, open_);
	else if (i == 5) r = vec4(sun, grey(up) > 0.0 ? 1.0 : 0.0);
	else if (i == 6) r = vec4(prisma.cameraPosition, 1.0);
	else if (i == 7) {
		vec3 q = prisma.cameraPosition * vec3(0.37, 0.13, 0.61) + vec3(prisma.frameTimeCounter * 61.7, prisma.timeOfDay * 2400.0, prisma.frameTime * 9000.0);
		r = hourClouds();
		r = r.a > 0.5 ? vec4(r.xyz, 2.0) : vec4(fract(sin(vec3(dot(q, vec3(12.99, 78.23, 37.72)), dot(q, vec3(39.35, 11.14, 83.16)), dot(q, vec3(73.16, 52.24, 9.15)))) * 43758.5) * 50.0, 1.0);
	}
	fragColor = r;
}
