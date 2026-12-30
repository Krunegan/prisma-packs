// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// Prisma's shadow map with few samples and no grain: the weights of a smooth
// curve over the nearest texels
float shadowIn(sampler2D map, vec3 at)
{
	vec2 g = at.xy * prisma.shadowMapSize;
	ivec2 c = ivec2(g);
	vec2 f = fract(g), h = f - 0.5;
	vec3 wx = vec3(0.5 * (1.0 - f.x) * (1.0 - f.x), 0.75 - h.x * h.x, 0.5 * f.x * f.x);
	vec3 wy = vec3(0.5 * (1.0 - f.y) * (1.0 - f.y), 0.75 - h.y * h.y, 0.5 * f.y * f.y);
	mat3 d = mat3(
		texelFetch(map, c + ivec2(-1, -1), 0).r, texelFetch(map, c + ivec2(0, -1), 0).r, texelFetch(map, c + ivec2(1, -1), 0).r,
		texelFetch(map, c + ivec2(-1, 0), 0).r, texelFetch(map, c, 0).r, texelFetch(map, c + ivec2(1, 0), 0).r,
		texelFetch(map, c + ivec2(-1, 1), 0).r, texelFetch(map, c + ivec2(0, 1), 0).r, texelFetch(map, c + ivec2(1, 1), 0).r);
	vec3 z = vec3(at.z);
	return dot(wy, vec3(dot(wx, step(z, d[0])), dot(wx, step(z, d[1])), dot(wx, step(z, d[2]))));
}

// How much of the sun gets to a place (player space). `bank`: Luanti's light of
// the sky, which knows where it is open farther than the map gets
float sunReaches(vec3 place, vec3 normal, float faces, float bank)
{
	float open = smoothstep(0.84, 0.97, bank);
	if (!options.shadows)
		return bank * bank;
	float reach = length(place.xz) / max(prisma.shadowDistance, 1.0);
	if (!prisma.shadowAvailable || reach >= 1.4)
		return open;
	float texel = 2.0 * prisma.shadowDistance / prisma.shadowMapSize.x;
	vec3 off = dot(normal, normal) > 0.01 ? normal * texel * (1.2 + 1.4 * (1.0 - faces)) : prisma.lightDirection * texel * 2.5;
	vec4 from = vec4(place + off, 1.0);
	float back = texel * 1.3 / prisma.shadowDepthRange;
	vec3 at = (prisma.shadowMatrix * from).xyz;
	vec2 rim = abs(at.xy * 2.0 - 1.0);
	float edge = max(rim.x, rim.y);
	if (edge > 0.99 || at.z >= 1.0)
		return open;
	at.z -= back;
	float light = shadowIn(shadowTex, at);
	// Only where the samples don't agree can the map from before say something else
	if (light > 0.002 && light < 0.998 && prisma.shadowBlend < 0.99) {
		at = (prisma.shadowMatrixPrev * from).xyz;
		at.z -= back;
		light = mix(shadowIn(shadowTexPrev, at), light, prisma.shadowBlend);
	}
	light = mix(light, 1.0, smoothstep(0.86, 0.99, edge));
	light = min(light, mix(1.0, open, smoothstep(0.80, 1.0, reach)));
	// No sun in caves through what has not been drawn yet
	return light * smoothstep(0.02, 0.22, bank);
}
