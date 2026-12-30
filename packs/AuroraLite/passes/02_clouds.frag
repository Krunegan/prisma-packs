// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma target cloudMap
#prisma fallback
// 02_clouds.comp for graphics without compute shaders
#include "hour.glsl"
#include "air.glsl"
#include "clouds.glsl"
#include "clouds_made.glsl"

void main()
{
	ivec2 p = ivec2(gl_FragCoord.xy), pixel = ivec2(p.x, p.y % CLOUD_SIDE);
	bool begins = stateAt(BEGIN).r > 0.5;
	int sky = p.y / CLOUD_SIDE, now = (prisma.frameCounter % CLOUD_TURN) * 37 & 63;
	if (begins || (sky == prisma.frameCounter / CLOUD_TURN % 3 && (pixel & 7) == ivec2(now & 7, now >> 3)))
		fragColor = cloudsMade(atmosState(), pixel, sky, begins);
	else
		fragColor = texelFetch(cloudMap, p, 0);
}
