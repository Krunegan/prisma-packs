# Aurora

Aurora is a bright, natural and vivid shader pack for Prisma (API 1). It has a deep blue sky with white volumetric clouds, strong sunlight with soft shadows and sunbeams through the leaves, foliage that glows against the sun, and clear water that mirrors the world and sparkles in the light. At night, lanterns give a warm glow. Ambient occlusion and a vivid ACES tone curve complete the look.

Aurora runs on Prisma 1.0, and newer versions unlock more of it.

Prisma 1.1 or later adds coloured light near the camera. Each lamp shines in the colour of its texture, stained glass tints sunlight, sunbeams and lamplight, and sunlit ground and walls brighten the shade around them. The setting is Coloured light, under Modules.

Prisma 1.2 or later, on Windows, adds reflective materials. Metal, gems, ice and glass reflect their surroundings, even what's behind the camera. The setting is Shiny materials, under Light. Clouds are also visible through stained glass, and textures stay visible in places that Luanti leaves completely dark. The Potato profile leaves out the reflections and the clouds behind glass.

Prisma 1.3 or later adds:

* Clear water. You can see the bottom, distorted by the waves and lit through the surface, and the water turns bluer as it gets deeper (Deep colour, under Water).
* Full water reflections. Still water mirrors everything above it, including what's off screen, so reflections reach the edges and don't disappear when you look down. Not available on Potato.
* Proper lighting behind glass, with its own light and shadows.
* Relief. The joints in bricks, boards and cobblestone are recessed and their edges catch the light. It's generated from the textures, so it works with any game (Relief, under Light).
* Lamp shadows. Players and creatures cast shadows from torches and lamps, with a separate shadow for each light (Lamp shadows, under Modules).
* A separate setting for how far away lamps show their own colour (Coloured light distance, under Modules).
* A new look for the End in Mineclonia and VoxeLibre, on Windows. A violet storm swirls around the dragon's island, and the light at its eye casts shadows outwards across the pale stone. The outer islands are shrouded in dark mist, lit from within by lightning. The Nether and other mods' dimensions look the same as before.

Requirements: Prisma 1.0 or later and Luanti 5.17. Coloured light requires Prisma 1.1 and OpenGL 4.3. Choose a profile (Potato, Low, Medium, High or Ultra) under Quality; the settings for the look are separate.

The pack format and GLSL API are documented in docs/shaderpacks.md, included with every Prisma release. To check that the passes compile, run prisma_check Aurora.
