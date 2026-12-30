# Aurora Lite

Aurora Lite brings Aurora's look to computers without a dedicated graphics card. It's a shader pack for Prisma (API 1) with the same deep blue sky, golden evenings, blue nights and white clouds, along with soft shadows, foliage that glows against the sun, and water that mirrors the landscape. Lamps shine in the colour of their texture, stained glass tints the sunlight, and the image keeps Aurora's vivid tone curve.

Several things make it faster than Aurora. The world is lit once, as Luanti draws it, rather than drawn again into a G-buffer and lit afterwards. Clouds are painted gradually onto a map of the sky, which the water also reflects. Luanti's own smooth lighting darkens the corners.

These Aurora features aren't included: reflective metal, gems and ice; relief on bricks and boards; player shadows from lamps; light bouncing off coloured walls; reflections of things that are off screen; sunbeams; rainbows; motion blur; and the End's violet storm.

Requirements: Prisma 1.1 or later and Luanti 5.17. Coloured light requires OpenGL 4.3. Choose a profile (Low, Medium or High) under Quality.

The pack format and GLSL API are documented in docs/shaderpacks.md, included with every Prisma release. To check that the passes compile, run prisma_check AuroraLite.
