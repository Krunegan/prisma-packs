// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma chain colorTex glow1 glow2 glow3
#include "colour.glsl"

void main()
{
	vec2 s = 1.0 / targetSize * 0.5;
	vec3 c = vec3(0.0);
	for (int y = -1; y <= 1; y++)
		for (int x = -1; x <= 1; x++)
			c += texture(PRISMA_CHAIN_SOURCE, texcoord + vec2(x, y) * s * 1.3).rgb * (2.0 - abs(float(x))) * (2.0 - abs(float(y))) / 16.0;
#if PRISMA_CHAIN_STEP == 0
	c = min(fromScreen(c), vec3(12.0));
#endif
	fragColor = vec4(c, 1.0);
}
