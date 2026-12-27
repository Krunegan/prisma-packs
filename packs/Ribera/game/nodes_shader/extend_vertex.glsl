// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#include "tell.glsl"

void prisma_vertex()
{
	vec3 world = prismaWorldFromLuanti(worldPosition);
#if RIBERA_PLANT || RIBERA_LEAVES
	float t = prisma.frameTimeCounter;
#if RIBERA_PLANT
	float gust = drift2(world.xz * 0.006 + t * vec2(0.022, 0.013)).x;
#else
	const float gust = 0.5;
#endif
	vec3 sway = vec3(sin(t * 1.7 + world.x * 0.55 + world.z * 0.3) + 0.5 * sin(t * 4.3 + world.z * 2.1), 0.0,
		sin(t * 1.4 + world.z * 0.5) + 0.5 * sin(t * 3.7 + world.x * 1.9)) * (0.25 + 1.6 * gust * gust) * options.wind;
#if RIBERA_PLANT
	// The farther, the fewer cards: one hides the others there
	float far = distance(world.xz, prisma.cameraPosition.xz);
	float pick = fract(float(gl_VertexID / 4) * 0.7548777);
	bool land = varTexCoord.y > 1.005;
	if (!land && pick > mix(1.0, 0.34, smoothstep(12.0, 60.0, far)))
		gl_Position = vec4(0.0, 0.0, 2.0, 1.0);
	sway *= 0.07 * clamp(2.0 - 2.0 * varTexCoord.y, 0.0, 1.0);
#else
	sway *= 0.022;
	sway.y = sway.x * 0.4;
#endif
	worldPosition += sway * 10.0;
	if (gl_Position.w != 1.0 || gl_Position.z != 2.0)
		gl_Position += mWorldViewProj * vec4(sway * 10.0, 0.0);
#endif
	tellPixels(inVertexColor, sideShade(inVertexNormal), world);
#if RIBERA_PLANT || RIBERA_LEAVES
	// No two meadows, nor two trees, of quite the same green
	float zone = drift2(world.xz * 0.009).y;
	dye *= mix(vec3(0.84, 0.98, 0.84), vec3(1.11, 1.02, 0.88), smoothstep(0.34, 0.66, zone));
#endif
}
