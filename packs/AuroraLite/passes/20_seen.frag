// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma target seen
// The picture at half size, linear, and how far things are: for the water of the
// next frame and the glow
#include "common.glsl"

void main()
{
	float depth = texture(depthTex, texcoord).r, d = toNdcDepth(depth);
	mat4 back = prisma.projectionMatrixInverse;
	float far = (back[2].z * d + back[3].z) / (back[2].w * d + back[3].w);
	fragColor = vec4(min(toLight(texture(colorTex, texcoord).rgb), 60.0), isSky(depth) ? 60000.0 : far);
}
