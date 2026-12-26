# Aurora

Aurora is an API 1 pack: bright, natural and vivid. A deep blue sky with white volumetric clouds, strong sunlight with soft shadows and light shafts through the leaves, foliage that glows against the sun, ambient occlusion, clear water that mirrors the world and sparkles in the sun, warm lanterns at night and a vivid ACES tone curve.

With Prisma 1.1 or later, light has a colour of its own near the camera: each lamp shines in the colour of its texture, stained glass dyes the sun, its beams and the lamps, and sunlit ground and walls light the shade around them. It is the option Coloured light, under Modules; with Prisma 1.0 Aurora looks as it did before.

With Prisma 1.2 or later, on Windows, metal, gems, ice and glass mirror what is around them, also what is behind the camera. It is the option Shiny materials, under Light; Potato leaves it out. There the clouds also show through stained glass (not in Potato), and what no light of Luanti reaches keeps its texture.

Requirements: Prisma 1.0 or later (1.1 and OpenGL 4.3 for the coloured light) and Luanti 5.17. Pick a profile (Potato, Low, Medium, High, Ultra) under Quality; the look options are separate.

The pack format and GLSL API are described in docs/shaderpacks.md, included in every Prisma release; Aurora's design, in docs/dev/AURORA.md of the prisma-shaders repository. Check the passes with prisma_check Aurora.
