# Aurora

Aurora is an API 1 pack: bright, natural and vivid. A deep blue sky with white volumetric clouds, strong sunlight with soft shadows and light shafts through the leaves, foliage that glows against the sun, ambient occlusion, clear water that mirrors the world and sparkles in the sun, warm lanterns at night and a vivid ACES tone curve.

With Prisma 1.1 or later, light has a colour of its own near the camera: each lamp shines in the colour of its texture, stained glass dyes the sun, its beams and the lamps, and sunlit ground and walls light the shade around them. It is the option Coloured light, under Modules; with Prisma 1.0 Aurora looks as it did before.

With Prisma 1.2 or later, on Windows, metal, gems, ice and glass mirror what is around them, also what is behind the camera. It is the option Shiny materials, under Light; Potato leaves it out. There the clouds also show through stained glass (not in Potato), and what no light of Luanti reaches keeps its texture.

With Prisma 1.3 or later, water is clear: the bottom shows, bent by the waves and lit through the surface, and it turns blue with the depth (Deep colour, under Water). Still water mirrors all that is above it, also what the screen does not show, so reflections reach the edges and stay when looking down (not in Potato). What is behind glass has its own light and shadows. And the joints of bricks, boards and cobbles sink and their edges catch the light, worked out from the textures of any game (Relief, under Light). Players and creatures also cast shadows from torches and lamps, each lamp its own (Lamp shadows, under Modules), and how far away the lamps show their own colour can be chosen apart from the profile (Coloured light distance, under Modules).

Also with Prisma 1.3 or later, on Windows, the End of Mineclonia and VoxeLibre has a look of its own: a violet storm turns around the island of the dragon, and the light in its eye throws the shadows outwards over pale stone; the outer islands lie in a dark mist that lightning lights from within. The Nether and the realms of other mods stay as they were.

Requirements: Prisma 1.0 or later (1.1 and OpenGL 4.3 for the coloured light) and Luanti 5.17. Pick a profile (Potato, Low, Medium, High, Ultra) under Quality; the look options are separate.

The pack format and GLSL API are described in docs/shaderpacks.md, included in every Prisma release; Aurora's design, in docs/dev/AURORA.md of the prisma-shaders repository. Check the passes with prisma_check Aurora.
