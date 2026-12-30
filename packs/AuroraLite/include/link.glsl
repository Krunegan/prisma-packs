// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// What the vertices tell the pixels, in both stages of Luanti's shaders
#define LITE_WATER (MATERIAL_TYPE == TILE_MATERIAL_LIQUID_TRANSPARENT || MATERIAL_TYPE == TILE_MATERIAL_WAVING_LIQUID_TRANSPARENT)
#define LITE_LAVA (MATERIAL_TYPE == TILE_MATERIAL_LIQUID_OPAQUE || MATERIAL_TYPE == TILE_MATERIAL_WAVING_LIQUID_OPAQUE)
#define LITE_THIN (MATERIAL_TYPE == TILE_MATERIAL_WAVING_LEAVES || MATERIAL_TYPE == TILE_MATERIAL_WAVING_PLANTS)
#define LITE_GLASS (MATERIAL_TYPE == TILE_MATERIAL_ALPHA)

CENTROID_ VARYING_ vec2 banks;     // Luanti's light of the sky and of lamps, 0..1
CENTROID_ VARYING_ vec3 ownColour; // the node's own (param2, biomes), without the light
