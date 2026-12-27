// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#include "tell.glsl"

void prisma_vertex()
{
	tellPixels(inVertexColor * materialColor, 1.0, prismaWorldFromLuanti(worldPosition));
}
