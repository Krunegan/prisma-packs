# Verdigris

Verdigris is an API 1 pack: an endless night. Whatever the time in the game, the world is shown at night under a low overcast that glows green, as if lit by a city below it. Warm street lamps light hot pools with a wide bloom and halos in a green haze; the streets are wet, with mirror puddles that reflect the lights; deep contrast and the sky's colour in the shadows.

It has the same effects as Vesper: volumetric clouds lit from below by the glow of a distant city; volumetric fog with moon shafts and lamp halos; soft moon shadows (PCSS) with contact and cloud shadows; ambient occlusion; dynamic weather with rain, puddles that ripple, lightning and sounds (rain, wind, near and far thunder); water with waves, refraction, screen-space reflections (with the land off screen) and the moon's glint; underwater fog, light shafts and caustics; eye adaptation, bloom, AgX, lens fringing, grain, motion blur and cinema bars.

The moon is the body Prisma's shadows come from, so it crosses the sky with the game's time; the light and the sky stay those of the night.

How the night stays: Luanti draws each pixel as its texture times a light that follows the time of day. Prisma's G-buffer keeps the light banks, which do not change with the time, so the pack divides Luanti's light away and lights the bare surfaces with its own night.

Sounds: rain.ogg, thunder_near.ogg and thunder_far.ogg are Vesper's recordings by Flay Krunegan (CC-BY-4.0); wind_storm.ogg is CC0 (see sounds/LICENSE.txt).

Requirements: Prisma 1.0 or later and Luanti 5.17. The sky is always verdigris green; its brightness, the clouds, the lamps, the wet streets, the haze and the look are options.

The pack format and GLSL API are described in docs/shaderpacks.md, included in every Prisma release. Check the passes with prisma_check Verdigris.
