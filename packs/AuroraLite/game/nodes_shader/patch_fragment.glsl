// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// The nodes in the pack's light, while Luanti draws them: nothing is drawn twice
#include "common.glsl"
#include "link.glsl"
#include "shadow.glsl"
#include "light.glsl"
#if LITE_WATER
#include "air.glsl"
#include "cloudmap.glsl"
#include "water.glsl"
#endif

vec3 liteLight;
float liteHides;

void litePaint(vec4 texel, vec3 at, vec3 turned)
{
	vec3 place = prismaWorldFromLuanti(at) - prisma.cameraPosition;
	float far = max(length(place), 1e-3);
	vec3 normal = dot(turned, turned) > 0.01 ? normalize(turned) : vec3(0.0), own = textureLight(texel.rgb * ownColour);
	liteHides = banks.x; // what is opaque tells the last pass how open it is there
#if LITE_GLASS
	liteHides = texel.a;
#endif
#if LITE_WATER
	vec4 water = waterLight(own, place, normal, place / far, far);
	liteLight = water.rgb;
	liteHides = water.a;
#else
	liteLight = lightOn(own, place, normal, place / far, bool(LITE_THIN), bool(LITE_GLASS), bool(LITE_LAVA));
#endif
}

#prisma after "vec4 col = vec4(base.rgb * varColor.rgb, 1.0);"
	litePaint(base, worldPosition, vNormal);

#prisma after "col = vec4(col.rgb, base.a);"
	if (stateAt(BEGIN).a > 0.5)
		col = vec4(toPicture(liteLight), liteHides);
