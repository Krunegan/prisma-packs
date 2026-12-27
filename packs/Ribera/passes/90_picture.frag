// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#include "colour.glsl"
#include "hour.glsl"

vec3 take(vec2 o) { return texture(colorTex, texcoord + o * prisma.texelSize).rgb; }

vec3 smoothed()
{
	vec3 m = take(vec2(0.0));
	vec3 a = take(vec2(-0.5, -0.5) * 1.6), b = take(vec2(0.5, -0.5) * 1.6), c = take(vec2(-0.5, 0.5) * 1.6), d = take(vec2(0.5, 0.5) * 1.6);
	float la = grey(a), lb = grey(b), lc = grey(c), ld = grey(d), lm = grey(m);
	float lo = min(lm, min(min(la, lb), min(lc, ld))), hi = max(lm, max(max(la, lb), max(lc, ld)));
	vec2 way = vec2((lc + ld) - (la + lb), (la + lc) - (lb + ld));
	float k = 1.0 / (min(abs(way.x), abs(way.y)) + max((la + lb + lc + ld) * 0.03, 0.008));
	way = clamp(way * k, -5.0, 5.0);
	vec3 one = 0.5 * (take(way * (1.0 / 3.0 - 0.5)) + take(way * (2.0 / 3.0 - 0.5)));
	vec3 two = one * 0.5 + 0.25 * (take(way * -0.5) + take(way * 0.5));
	float l2 = grey(two);
	return hi - lo < 0.04 ? m : l2 < lo || l2 > hi ? one : two;
}

vec3 curve(vec3 x)
{
	x = max(x, 0.0);
	return x * (x * 2.05 + 0.020) / (x * (x * 1.95 + 0.90) + 0.215);
}

void main()
{
	vec3 c = fromScreen(smoothed());
	vec3 glow = texture(glow1, texcoord).rgb * 0.35 + texture(glow2, texcoord).rgb * 0.35 + texture(glow3, texcoord).rgb * 0.30;
	c = mix(c, glow, 0.07) * hourEye();
	float night = smoothstep(-0.04, -0.20, prisma.sunDirection.y) * float(prisma.sunAvailable);
	c = mix(c, grey(c) * vec3(0.60, 0.88, 1.50), 0.45 * night * smoothstep(0.30, 0.02, grey(c)));
	vec2 v = texcoord * 2.0 - 1.0;
	c *= 1.0 - dot(v, v) * 0.10;
	float top = max(most(c), 1e-4);
	c = mix(curve(c), c / top * curve(vec3(top)).r, 0.55);
	float l = grey(c);
	c = mix(vec3(l), c, 0.93 * options.saturation);
	c *= mix(vec3(0.97, 1.0, 1.05), vec3(1.02, 1.0, 0.965), smoothstep(0.0, 0.35, l));
	c = toScreen(clamp(c, 0.0, 1.0));
	c += (fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715)))) - 0.5) / 255.0;
	fragColor = vec4(c, 1.0);
}
