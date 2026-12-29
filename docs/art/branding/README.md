# Skycoat · Snow-covered S

The [source PNG](Skycoat.png) was created with the built-in Imagegen tool. Both add-on entries, the Skycoat settings header and the minimap button share [one 64 × 64 game texture](../../../Skycoat/Media/Skycoat.tga). The button uses the full texture under its circular mask to keep the snow cap visible.

## Export from the repository root

```sh
magick docs/art/branding/Skycoat.png -alpha on -filter Lanczos -resize 64x64 -depth 8 -orient TopLeft -type TrueColorAlpha -compress none Skycoat/Media/Skycoat.tga
node dev/pipeline/tga.mjs --write Skycoat/Media/Skycoat.tga
node dev/pipeline/tga.mjs --check Skycoat/Media/Skycoat.tga
```

## Original prompt

> Use case: logo-brand. Design a single square 1:1 original high-fantasy game UI inventory icon for Skycoat, optimized to read instantly when reduced to 20 pixels. Full-bleed deep midnight navy blue backdrop with a subtle luminous glacial blue center glow and dark corners. One magnificent very bold uppercase Latin letter "S", upright, front view, with a thick winding, smoothly curved stroke, two open generous negative spaces and sturdy chiseled wedge serifs. Rich warm golden metal, bright honey-gold faces, beautiful restrained bevels and glints, russet shadow edge and a strong dark separation from the background. The upper arc of the S is covered in a very unmistakable thick, soft blanket of fresh white snow, gently rounded and gently heaped up on top, hugging the curve with cool light-blue underside and one or two short small icicles. A smaller dab of snow on the left end of the lower curve. Keep the gold letter clearly readable and the big white cap visibly snowy. Heroic, clean, hand-painted premium fantasy game icon, bold simplified shapes. Center the complete silhouette including snow optically in the exact center of the square. Fill about 78% of the square's height, 62% width. It will be shown both square and cropped into a circle, so all of the S including all snow is safely within the central circle with a little breathing room. Just the snowy S on a quiet rich dark blue field. No border, no frame, no surrounding circle, no badge, no panels, no landscape, no other text, no marks or symbols beyond that single S, no particles or additional decorations.
