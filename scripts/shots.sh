#!/usr/bin/env bash
# Build the addon page pictures from the screenshots of "/qfb shots" (QuickFoodBar/dev/Shots.lua):
# the world without the UI, then per style the list and its Buffs tab, each over black and over white.
# Writes to screens/:
#   <style>-list.png        the list only, cut out with real transparency
#   <style>-buffs-list.png  the same list on its Buffs tab
#   summary.png             the styles side by side on the world, the Buffs tab below each
# Over black a pixel is a*c; over white it is a*c + (1 - a). So a = 1 - (white - black), c = black / a.
# The client's PNG screenshots carry an alpha channel of their own, which is dropped.
#
# Usage: scripts/shots.sh      # after /qfb shots in game; uses its screenshots, the newest ones
#
# Settings (environment, or .env):
#   WOW_DIR      the World of Warcraft folder (required, see .env.example)
#   SCREEN_BG    background image; default: the run's own screenshot of the world
#   SHOT_DIM     how much darker the background gets, in percent; default 0
#   SHOT_RATIO   width:height of summary.png; default 16:9, which fits a gallery tile
#   SHOT_FONT    font file of the style names; default: a serif that Windows has
# Needs ImageMagick 7 (magick).
set -euo pipefail
. "$(dirname "$0")/env.sh"
require_wow
cd "$ROOT"
command -v magick >/dev/null || die "ImageMagick 7 not found (magick)."

STYLES=(blizzlike neutral hypermodern) # Skins.ORDER
LABELS=(Blizzlike Neutral Modern)
ROWS=("" -buffs)
PAD=12       # transparent margin around each cut-out
GAP=72       # between the columns of the summary
ROW_GAP=28   # between its rows
MARGIN=56    # around the lists
LABEL=30     # font size of the style names
LABEL_H=48
MAX_SPAN=120 # seconds one /qfb shots run may take

OUT="$PWD/screens"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# The run's screenshots, oldest first: the world, then black and white per style and row.
count=$((1 + ${#STYLES[@]} * ${#ROWS[@]} * 2))
mapfile -t files < <(ls -t "$FOREVER"/Screenshots/*.png 2>/dev/null | head -n "$count" | tac)
[[ ${#files[@]} -eq $count ]] || die "need $count PNG screenshots, found ${#files[@]}: type /qfb shots in game first."
span=$(($(stat -c %Y "${files[-1]}") - $(stat -c %Y "${files[0]}")))
((span <= MAX_SPAN)) || die "the newest $count screenshots are not one run (${span}s apart): type /qfb shots again."

# cut BLACK WHITE OUT: the list of the two screenshots, with its transparency.
cut() {
	local black="$1" white="$2" out="$3" box
	magick "$white" -alpha off \( "$black" -alpha off \) -compose Difference -composite -grayscale Average -negate "$WORK/alpha.png"
	# The box around everything that is not see-through, as WxH+X+Y. Only the middle of the screen
	# counts, where the list is: other addons draw above it near the edges.
	local sw sh
	sw=$(magick identify -format %w "$black") sh=$(magick identify -format %h "$black")
	local mx=$((sw / 4)) my=$((sh / 10))
	box="$(magick "$WORK/alpha.png" -crop "$((sw - 2 * mx))x$((sh - 2 * my))+$mx+$my" +repage -threshold 2% -format "%@" info:)"
	[[ "$box" =~ ^([0-9]+)x([0-9]+)\+([0-9]+)\+([0-9]+)$ ]] || die "no list in $black"
	local w=$((BASH_REMATCH[1] + 2 * PAD)) h=$((BASH_REMATCH[2] + 2 * PAD))
	local x=$((mx + BASH_REMATCH[3] - PAD)) y=$((my + BASH_REMATCH[4] - PAD))
	((BASH_REMATCH[3] > 0 && BASH_REMATCH[4] > 0 && w < sw - 2 * mx && h < sh - 2 * my)) ||
		die "the list does not stand alone in the middle of $black"
	magick "$black" -alpha off -crop "${w}x${h}+${x}+${y}" +repage \
		\( "$WORK/alpha.png" -crop "${w}x${h}+${x}+${y}" +repage \) \
		\( -clone 0 -clone 1 -compose DivideSrc -composite \) \
		-delete 0 +swap -alpha off -compose CopyOpacity -composite -depth 8 "$out"
}

i=1
for style in "${STYLES[@]}"; do
	for row in "${ROWS[@]}"; do
		cut "${files[i]}" "${files[i + 1]}" "$OUT/$style$row-list.png"
		i=$((i + 2))
	done
done

# The summary: a column per style, a row per tab; every cell as big as its biggest list.
size() { magick identify -format "$1" "$2"; }
widths=() heights=()
for style in "${STYLES[@]}"; do
	w=0
	for row in "${ROWS[@]}"; do
		n=$(size %w "$OUT/$style$row-list.png")
		((n > w)) && w=$n
	done
	widths+=("$w")
done
for row in "${ROWS[@]}"; do
	h=0
	for style in "${STYLES[@]}"; do
		n=$(size %h "$OUT/$style$row-list.png")
		((n > h)) && h=$n
	done
	heights+=("$h")
done
width=$((2 * MARGIN + GAP * (${#STYLES[@]} - 1)))
for w in "${widths[@]}"; do width=$((width + w)); done
height=$((2 * MARGIN + LABEL_H + ROW_GAP * (${#ROWS[@]} - 1)))
for h in "${heights[@]}"; do height=$((height + h)); done

# Grow the picture to the wanted shape; the lists stay in its middle, at their in-game size.
ratio="${SHOT_RATIO:-16:9}"
rw="${ratio%%:*}" rh="${ratio##*:}"
full_w=$width full_h=$height
((full_w * rh < full_h * rw)) && full_w=$(((full_h * rw + rh - 1) / rh))
((full_h * rw < full_w * rh)) && full_h=$(((full_w * rh + rw - 1) / rw))
left=$(((full_w - width) / 2)) top=$(((full_h - height) / 2))

background="${SCREEN_BG:-${files[0]}}"
font="${SHOT_FONT:-C:/Windows/Fonts/palab.ttf}"
[[ -f "$font" ]] || die "no font file $font: set SHOT_FONT."
# The middle of the background at 1:1; scaled up only when it is too small.
args=("$background" -alpha off -resize "${full_w}x${full_h}^<" -gravity center -extent "${full_w}x${full_h}"
	-fill black -colorize "${SHOT_DIM:-0}" -gravity NorthWest)
x=$((left + MARGIN))
for c in "${!STYLES[@]}"; do
	args+=(-font "$font" -pointsize "$LABEL" -gravity North -fill "rgb(255,209,0)" -stroke black -strokewidth 6
		-annotate "+$((x + widths[c] / 2 - full_w / 2))+$((top + MARGIN))" "${LABELS[c]}"
		-stroke none -annotate "+$((x + widths[c] / 2 - full_w / 2))+$((top + MARGIN))" "${LABELS[c]}" -gravity NorthWest)
	y=$((top + MARGIN + LABEL_H))
	for r in "${!ROWS[@]}"; do
		list="$OUT/${STYLES[c]}${ROWS[r]}-list.png"
		args+=("$list" -geometry "+$((x + (widths[c] - $(size %w "$list")) / 2))+$y" -compose Over -composite)
		y=$((y + heights[r] + ROW_GAP))
	done
	x=$((x + widths[c] + GAP))
done
magick "${args[@]}" -alpha off "$OUT/summary.png"
echo "summary $OUT/summary.png (${full_w}x${full_h}) on $background"
