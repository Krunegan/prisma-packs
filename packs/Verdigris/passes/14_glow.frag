// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	The scene's light sources (atmosphere.glsl's emissiveMask(): the faces of
	glowing nodes, lava) at quarter resolution; its mipmaps spread them, for
	coloured light, lamp halos and blurred reflections. rgb = light (linear),
	a = brightness times distance, so blurred levels still say how far the
	light is (glowAt()). It doesn't depend on the time of day.
*/
#prisma target glow
#include "atmosphere.glsl"

vec3 emission(vec2 uv, out float dist)
{
	float depth = texture(depthTex, uv).r;
	dist = 0.0;
	if (isSky(depth))
		return vec3(0.0);
	dist = length(viewPosition(uv, depth));
	float clarity = prismaLuantiFogClarity(dist);
	if (clarity < 0.01)
		return vec3(0.0);
	vec3 albedo = sceneAlbedo(withoutLuantiFog(texture(colorTex, uv).rgb, clarity), uv);
	float k = emissiveMask(uv, albedo);
	if (k <= 0.0)
		return vec3(0.0);
	float m = maxOf(albedo);
	float saturation = (m - min(albedo.r, min(albedo.g, albedo.b))) / max(m, 1e-3);
	return toLinear(albedo) * k * options.lamp_glow * (0.8 + 1.4 * saturation);
}

void main()
{
	vec2 px = prisma.texelSize;
	vec3 sum = vec3(0.0);
	float far = 0.0;
	for (int x = 0; x < 4; x++)
		for (int y = 0; y < 4; y++) {
			float dist;
			vec3 e = emission(texcoord + (vec2(float(x), float(y)) - 1.5) * px, dist);
			sum += e;
			far += luminance(e) * dist;
		}
	fragColor = vec4(sum / 16.0, far / 16.0);
}
