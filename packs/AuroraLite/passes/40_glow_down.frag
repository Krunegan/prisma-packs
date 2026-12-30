// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma chain seen glow1 glow2 glow3
void main()
{
	vec2 texel = 1.0 / vec2(textureSize(PRISMA_CHAIN_SOURCE, 0));
	vec3 light = vec3(0.0);
	for (int k = 0; k < 4; k++)
		light += texture(PRISMA_CHAIN_SOURCE, texcoord + (vec2(k & 1, k >> 1) * 2.0 - 1.0) * texel).rgb;
	fragColor = vec4(light * 0.25, 1.0);
}
