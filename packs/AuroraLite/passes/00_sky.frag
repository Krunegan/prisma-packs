// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma sky
#include "common.glsl"
#include "cloudmap.glsl"
#include "air.glsl"

vec3 plane(vec3 dir, vec3 body, float size)
{
	vec3 right = normalize(cross(vec3(0.0, 1.0, 1e-3), body));
	return vec3(vec2(dot(dir, right), dot(dir, cross(body, right))) / size, dot(dir, body));
}

float stars(vec3 dir)
{
	vec3 p = dir * 300.0, cell = floor(p), h = fract(cell * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yxz + 33.33);
	h = fract((h.xxy + h.yxx) * h.zyx);
	if (h.x < 0.996)
		return 0.0;
	float blink = 0.7 + 0.3 * sin(prisma.frameTimeCounter * (1.5 + 3.0 * h.y) + h.z * 40.0);
	return smoothstep(0.55, 0.0, length(p - cell - 0.25 - 0.5 * h)) * (0.3 + 1.7 * h.z * h.z) * blink;
}

void main()
{
	vec4 begin = stateAt(BEGIN);
	vec3 dir = eyeDirection(texcoord);
	if (eyeInLiquid()) {
		fragColor = vec4(toPicture(airTo(dir * 200.0, 1.0).rgb), 1.0);
		return;
	}
	if (!prisma.sunAvailable || begin.g < 0.5) {
		fragColor = vec4(toPicture(textureLight(texture(colorTex, texcoord).rgb)), 1.0);
		return;
	}
	vec3 light = skyBehind(dir);
	if (dir.y > 0.0) {
		vec4 disc = stateAt(DISC);
		float night = stateAt(AUREOLE).a, c = dot(dir, prisma.sunDirection);
		light += disc.rgb * (smoothstep(0.99925, 0.99970, c) + 0.10 * exp((c - 0.9996) / 0.0009) + 0.012 * exp((c - 0.9996) / 0.006));
		vec3 m = plane(dir, prisma.moonDirection, 0.028);
		float r = length(m.xy);
		if (m.z > 0.0 && r < 1.05) {
			float seas = 0.72 + 0.19 * vnoise2(m.xy * 2.2 + 7.0) + 0.09 * vnoise2(m.xy * 4.6 + 3.0);
			light += vec3(0.76, 0.80, 0.90) * (1.3 * seas * (sqrt(max(1.0 - r * r, 0.0)) * 0.4 + 0.6) * smoothstep(1.0, 0.96, r) *
				smoothstep(-0.05, 0.05, prisma.moonDirection.y) * mix(1.0, 0.15, disc.a));
		}
		if (night > 0.01)
			light += vec3(0.85, 0.88, 1.0) * (stars(dir) * 0.07 * night * smoothstep(0.0, 0.25, dir.y) * (1.0 - disc.a));
		vec4 clouds = cloudsTowards(dir);
		light = light * (1.0 - clouds.a) + clouds.rgb;
	}
	fragColor = vec4(toPicture(light), 1.0);
}
