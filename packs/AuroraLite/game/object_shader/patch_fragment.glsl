// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// Players, creatures and things in the same light as the nodes
#include "common.glsl"
#include "link.glsl"
#include "shadow.glsl"
#include "light.glsl"

vec3 liteThing(vec3 texel, vec3 at, vec3 turned, float eye)
{
	vec3 place = prismaWorldFromLuanti(at) - prisma.cameraPosition;
	vec3 normal = dot(turned, turned) > 0.01 ? normalize(turned) : vec3(0.0), own = textureLight(texel * ownColour);
	float far = length(place);
	// What the player holds is drawn in a place of its own: lit where they are
	if (abs(far - eye) > 0.05)
		return lightOn(own, vec3(0.0), vec3(0.0), vec3(0.0), false, false, false);
	return lightOn(own, place, normal, place / max(far, 1e-3), false, false, false);
}

#prisma after "col = vec4(col.rgb, base.a);"
	if (stateAt(BEGIN).a > 0.5)
		col.rgb = toPicture(liteThing(base.rgb, worldPosition, vNormal, length(eyeVec) * 0.1));
