// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma chain glow3 glow2 glow1
// And back, each size over the next
#include "common.glsl"

void main()
{
	vec2 texel = 0.75 / vec2(textureSize(PRISMA_CHAIN_SOURCE, 0));
	vec3 wide = texture(PRISMA_CHAIN_SOURCE, texcoord + texel).rgb + texture(PRISMA_CHAIN_SOURCE, texcoord - texel).rgb
		+ texture(PRISMA_CHAIN_SOURCE, texcoord + vec2(texel.x, -texel.y)).rgb
		+ texture(PRISMA_CHAIN_SOURCE, texcoord + vec2(-texel.x, texel.y)).rgb;
	vec3 light = texture(PRISMA_CHAIN_TARGET, texcoord).rgb + wide * 0.25;
#if PRISMA_CHAIN_STEP == PRISMA_CHAIN_STEPS - 1
	light *= options.bloom / 3.0;
#endif
	fragColor = vec4(light, 1.0);
}
