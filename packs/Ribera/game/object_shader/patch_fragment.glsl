// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma before "void main(void)"
#include "link.glsl"
#include "light.glsl"

vec3 riberaThing(vec3 base)
{
	vec3 place = prismaWorldFromLuanti(worldPosition) - prisma.cameraPosition;
	vec3 n = dot(vNormal, vNormal) > 0.01 ? normalize(vNormal) : vec3(0.0, 1.0, 0.0);
	float far = length(place);
	if (abs(far - length(eyeVec) * 0.1) > 0.05) // the hand has a place of its own
		place = vec3(0.0);
	return toScene(lightOn(fromScreen(base * dye), place, n, place / max(far, 1e-3), banks, sunny, 0, 0.0));
}

#prisma after "col = vec4(col.rgb, base.a);"
	col = vec4(riberaThing(base.rgb), base.a >= 0.99 ? banks.x : base.a);
