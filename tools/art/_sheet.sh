#!/bin/sh
# usage: _sheet.sh <biome_id> <out_dir> : contact sheets for review
L=tools/art/_layers; B=$1; O=$2
magick $L/${B}_Walls.png $L/${B}_Helpers.png $L/${B}_Hazards.png $L/${B}_Creatures.png $L/${B}_FX.png -background none -flatten -crop 720x10000+0+644 +repage -trim +repage -background "#1a1f30" -alpha remove -filter point -resize 300% $O/${B}_sprites.png
magick $L/${B}_Backdrop.png -crop 720x260+0+0 +repage -fill "#3a2a60" -colorize 0 -background "#141a28" -alpha remove $O/${B}_bg.png
