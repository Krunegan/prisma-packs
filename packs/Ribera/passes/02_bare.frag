// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma target bareMap
#include "colour.glsl"
#include "dome.glsl"
#include "air.glsl"
#include "night.glsl"
#include "dusk.glsl"
#include "bare.glsl"

void main()
{
	vec3 sun = prisma.sunDirection;
	fragColor = vec4(bareSky(domeWay(texcoord), sun, 0.011 + 0.012 * exp(-sun.y * sun.y * 14.0)), 1.0);
}
