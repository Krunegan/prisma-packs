// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma sky
#include "colour.glsl"
#include "noise.glsl"
#include "hour.glsl"
#include "dome.glsl"
#include "night.glsl"
#include "stars.glsl"

vec4 domeFine(vec2 uv)
{
	vec2 s = vec2(textureSize(skyMap, 0)), p = uv * s - 0.5, f = fract(p), i = floor(p) + 0.5;
	vec2 a = f * (-0.5 + f * (1.0 - 0.5 * f)), b = 1.0 + f * f * (1.5 * f - 2.5), c = f * (0.5 + f * (2.0 - 1.5 * f)), d = f * f * (0.5 * f - 0.5);
	vec2 m = b + c, at = (i + c / m) / s, l = (i - 1.0) / s, r = (i + 2.0) / s;
	vec4 sum = textureLod(skyMap, at, 0.0) * m.x * m.y + textureLod(skyMap, vec2(l.x, at.y), 0.0) * a.x * m.y + textureLod(skyMap, vec2(r.x, at.y), 0.0) * d.x * m.y
		+ textureLod(skyMap, vec2(at.x, l.y), 0.0) * m.x * a.y + textureLod(skyMap, vec2(at.x, r.y), 0.0) * m.x * d.y;
	return max(sum / (m.x * m.y + (a.x + d.x) * m.y + (a.y + d.y) * m.x), 0.0);
}

void main()
{
	if (prisma.skyHidden) {
		fragColor = texture(colorTex, texcoord);
		return;
	}
	vec3 d = eyeDirection(texcoord), sun = prisma.sunDirection, moon = prisma.moonDirection;
	vec4 sky = domeFine(domeAt(domeLow(d, 0.0, 0.0)));
	vec3 light = sky.rgb;
	float open = pow(max(1.0 - sky.a, 0.0), 2.0) * smoothstep(-0.01, 0.01, d.y);
	light += hourSun() * step(0.0, dot(prisma.lightDirection, sun)) * smoothstep(0.99985, 0.99992, dot(d, sun)) * 40.0 * open;
	float night = nightNow(sun.y);
	if (night > 0.0 && d.y > -0.01) {
		vec4 disc = moonDisc(d, moon);
		light += starSky(d, sun) * 0.060 * night * open * (1.0 - disc.a) * smoothstep(0.0, 0.16, d.y);
		light = mix(light, disc.rgb * 0.048, disc.a * night * open);
	}
	fragColor = vec4(toScreen(light * hourScale()), 1.0);
}
