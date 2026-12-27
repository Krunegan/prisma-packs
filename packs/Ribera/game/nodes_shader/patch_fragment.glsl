// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma before "void main(void)"
#include "link.glsl"
#include "light.glsl"
#if RIBERA_WATER
#include "dome.glsl"
#endif

#if RIBERA_PLANT || RIBERA_LEAVES
#ifdef USE_ARRAY_TEXTURE
#define RIBERA_TEX(p) texture(baseTexture, vec3(p, float(varTexLayer)))
#else
#define RIBERA_TEX(p) texture2D(baseTexture, p)
#endif
// Far away a pixel holds many texels: the mean of some, so that it does not boil
vec4 riberaSoft(vec2 uv, vec4 base)
{
	vec2 dx = dFdx(uv), dy = dFdy(uv);
	float far = smoothstep(0.02, 0.06, max(length(dx), length(dy)));
	if (far <= 0.0)
		return base;
	vec4 m = (RIBERA_TEX(uv + dx * 0.3 + dy * 0.1) + RIBERA_TEX(uv - dx * 0.3 - dy * 0.1) + RIBERA_TEX(uv - dx * 0.1 + dy * 0.3) + RIBERA_TEX(uv + dx * 0.1 - dy * 0.3)) * 0.25;
	m.a = m.a * 1.15;
	return mix(base, m, far);
}
#endif

// Alpha tells the passes how much of the sky the place gets
vec4 riberaPaint(vec4 base)
{
	vec3 place = prismaWorldFromLuanti(worldPosition) - prisma.cameraPosition;
	vec3 view = place / max(length(place), 1e-3);
	vec3 n = dot(vNormal, vNormal) > 0.01 ? normalize(vNormal) : vec3(0.0, 1.0, 0.0);
	vec3 own = fromScreen(base.rgb * dye);
#if RIBERA_LAVA
	return vec4(toScene(own * 6.0 / max(hourScale(), 1e-3)), banks.x);
#elif RIBERA_WATER
	float sky = banks.x * banks.x;
	vec3 body = vec3(0.112, 0.118, 0.056) * (hourAbove() * sky + hourSun() * sunny * max(prisma.lightDirection.y, 0.0) * 0.55 * smoothstep(0.1, 0.6, banks.x));
	body += vec3(0.05, 0.03, 0.012) * banks.y * banks.y / max(hourScale(), 1e-3);
	return vec4(toScene(body), mix(0.98, 0.88, abs(view.y)));
#else
	int thin = 0;
	float low = 0.0;
#if RIBERA_PLANT
	thin = varTexCoord.y > 1.005 ? 0 : 1; // the ground of a slope goes on below the plants
	low = clamp(varTexCoord.y * 2.0 - 1.0, 0.0, 1.0);
#elif RIBERA_LEAVES
	thin = 2;
#endif
	return vec4(toScene(lightOn(own, place, n, view, banks, sunny, thin, low)), banks.x);
#endif
}

#prisma after "vec4 base = texture2D(baseTexture, uv).rgba;"
#if RIBERA_PLANT || RIBERA_LEAVES
	base = riberaSoft(uv, base);
#endif

#prisma after "vec4 base = texture(baseTexture, vec3(uv, float(varTexLayer))).rgba;"
#if RIBERA_PLANT || RIBERA_LEAVES
	base = riberaSoft(uv, base);
#endif

#prisma after "col = vec4(col.rgb, base.a);"
	col = riberaPaint(base);
