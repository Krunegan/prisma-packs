// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	The upper sky with clouds and northern lights in a small stereographic map,
	for reflections. Cheaper than 10_clouds.frag, averaged over frames. No
	sun disc: the water adds its glint.
*/
#prisma target maps
#include "clouds.glsl"

void main()
{
	ivec2 texel = ivec2(gl_FragCoord.xy) - SKYMAP_AT;
	vec4 history = texelFetch(maps, ivec2(gl_FragCoord.xy), 0);
	if (!inside(texel, SKYMAP_TEXELS)) {
		fragColor = history;
		return;
	}
	Atmos a = atmosState();
	vec3 dir = skymapDir((vec2(texel) + 0.5) / vec2(SKYMAP_TEXELS));
	vec2 dither = vec2(texel) + 0.5;
	if (inEnd()) {
		vec4 storm = endAlong(dir, END_FAR, ignAnim(dither), 14);
		vec3 seen = endSky(dir) * storm.a + storm.rgb;
		fragColor = vec4(mix(seen, clampHistory(history, vec4(seen, 1.0)).rgb, history.a > 0.0 ? 0.85 : 0.0), 1.0);
		return;
	}
	vec4 c = options.clouds && !prisma.skyHidden ? marchClouds(a, dir, ignAnim(dither), CLOUD_STEPS / 3 + 4, 2) : vec4(0.0);
	vec3 sky = (skyDome(a, dir) + northernLights(a, dir, ignAnim(dither), AURORA_STEPS / 2)) *
		(1.0 - c.a) + c.rgb;
	float keep = history.a > 0.0 ? 0.8 : 0.0;
	fragColor = vec4(mix(sky, clampHistory(history, vec4(sky, 1.0)).rgb, keep), 1.0);
}
