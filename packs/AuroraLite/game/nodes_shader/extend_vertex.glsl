// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#include "vertex.glsl"

void prisma_vertex()
{
	tellPixels(inVertexColor, inVertexNormal.y < -0.5 ? 0.447213 : sideShade(inVertexNormal));
}
