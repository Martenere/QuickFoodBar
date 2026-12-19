#!/usr/bin/env bash
# Screenshot the list with wow-ui-sim (https://github.com/Osso/wow-ui-sim), out of game.
# Writes to screens/:
#   <style>-full.png   the whole simulated screen (only with FULL=1)
#   <style>-list.png   the list only, cut out with real transparency, the first row lit
#   summary.png        Blizzlike, Neutral and Hypermodern side by side on a game background
# The list shows the debug effect samples, because the sim has no bags.
#
# Usage: scripts/screens.sh                    # the three styles in the summary
#        scripts/screens.sh all                # also the Blizzlike variants
#        scripts/screens.sh neutral blizzlike:dialog   # only these (style[:variant])
#
# Settings (environment, or .env):
#   WOW_DIR    the World of Warcraft folder (required, see .env.example)
#   SCREEN_BG  background image; default: your newest WoW Forever screenshot (Print Screen in game),
#              else a loading screen from your WoW install.
#   FULL=1     also save <style>-full.png, the whole simulated screen (one more sim run per style).
#
# Item icons: the sim knows almost no items, so the icon file IDs of the sample items come from the
# public Item table on wago.tools (downloaded once to the cache), and the textures from your install.
#
# The sim runs one at a time on purpose: parallel containers share the cache, all run as process 1,
# and block each other on its temporary files.
#
# The container runs as your user with no capabilities, no network, a read-only root, and the
# addon and WoW install mounted read-only. The first run must download Blizzard's Retail UI code
# once (the image is a Retail build; the WoW Forever install has no Retail UI):
#   SIM_NET=bridge scripts/screens.sh
set -euo pipefail
. "$(dirname "$0")/env.sh"
require_wow
cd "$ROOT"

export IMAGE="${SIM_IMAGE:-ghcr.io/osso/wow-ui-sim}"
export WOW="$WOW_DIR"
export CACHE="${SIM_CACHE:-$HOME/.cache/qfb-wow-ui-sim}"
OUT="$PWD/screens"
export WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$CACHE" "$OUT" "$WORK/lua" "$WORK/raw"

shots=("$@")
[[ ${#shots[@]} -eq 0 ]] && shots=(blizzlike neutral hypermodern)
[[ "${shots[*]}" == all ]] && shots=(blizzlike neutral hypermodern blizzlike:dialog blizzlike:tooltip blizzlike:actionbar)

docker_run() {
	docker run --rm --user "$(id -u):$(id -g)" --cap-drop ALL --security-opt no-new-privileges \
		--network "${SIM_NET:-none}" --read-only --tmpfs /tmp:exec --tmpfs /home/sim \
		--pids-limit 512 --memory 6g \
		-e HOME=/home/sim -e XDG_RUNTIME_DIR=/tmp -e XDG_CACHE_HOME=/home/sim/.cache -v "$CACHE:/home/sim/.cache" \
		-v "$WOW:/wow:ro" -e WOW_INSTALL_PATH=/wow -e WOW_PRODUCT=wowf \
		-e WOW_SIM_LOAD_OUT_OF_DATE_ADDONS=1 \
		-v "$PWD/QuickFoodBar:/app/Interface/AddOns/QuickFoodBar:ro" -v "$WORK/raw:/out" -v "$WORK/lua:/lua:ro" \
		"$IMAGE" "$@"
}

# One screenshot: sim LUA_FILE OUT_FILE [--filter FRAME]
sim() {
	local lua="$1" out="$2"
	shift 2
	docker_run --no-saved-vars --allow-ui-version-mismatch --addons-path /app/Interface/AddOns \
		--delay 3000 --exec-lua "@/lua/$lua" screenshot --png -o "/out/$out" "$@" 2>&1 |
		grep -E "exec-lua\]|Lua error" >&2 || true
}

# Icon file IDs of the sample items, as a Lua table body: [itemID] = fileID,
icons_lua() {
	local table="$CACHE/wowf-Item.csv"
	if [[ ! -s "$table" ]]; then
		curl -fsS -A "qfb-screens" -o "$table.part" "https://wago.tools/db2/Item/csv?product=wowf"
		mv "$table.part" "$table"
	fi
	grep -oP "itemID = \K\d+" QuickFoodBar/core/effect/EffectSamples.lua | sort -u |
		awk -F, 'NR == FNR { want[$1] = 1; next } FNR == 1 { for (i = 1; i <= NF; i++) if ($i == "IconFileDataID") col = i; next }
			($1 in want) { printf "[%s] = %s, ", $1, $col }' - "$table"
}

# Lua that opens the list in a style with the first row lit.
# $1 style, $2 variant, $3 backdrop grey (0 or 1) behind the list, or "" for none.
open_lua() {
	cat <<EOF
local ICONS = { $ICONS }
local itemIcon = C_Item.GetItemIconByID
C_Item.GetItemIconByID = function(id) return ICONS[id] or itemIcon(id) end
local db = QuickFoodBarDB
db.style, db.blizzlikeVariant = "$1", "$2"
db.debugEffectTexts, db.welcomeDismissed, db.openAt = true, true, "fixed"
for _, name in ipairs({ "QuickFoodBarWelcome", "StaticPopup1", "StaticPopup2" }) do
	if _G[name] then _G[name]:Hide() end
end
SlashCmdList.QUICKFOODBAR("toggle")
-- Finish the open animation: move the clock past its end and run one update.
local list, realGetTime = QuickFoodBarList, GetTime
GetTime = function() return realGetTime() + 60 end
list:GetScript("OnUpdate")(list, 0)
GetTime = realGetTime
-- Light the first row, as the mouse does.
for _, child in ipairs({ list:GetChildren() }) do
	local name = child:GetName()
	if name and name:match("Row1$") and child:IsShown() then child:GetScript("OnEnter")(child) end
end
local grey = tonumber("$3")
if grey then
	local backdrop = list:CreateTexture(nil, "BACKGROUND", nil, -8)
	backdrop:SetAllPoints(UIParent)
	backdrop:SetColorTexture(grey, grey, grey, 1)
end
EOF
}

background="${SCREEN_BG:-}"
if [[ -z "$background" ]]; then
	background="$(ls -t "$WOW"/_forever_/Screenshots/*.{jpg,png,tga} 2>/dev/null | head -n 1 || true)"
fi
if [[ -z "$background" ]]; then
	docker_run cache-texture --allow-ui-version-mismatch Interface/Glues/LoadingScreens/LoadScreenEasternKingdom >/dev/null 2>&1 || true
	background="$(find "$CACHE/wow-ui-sim/casc-extract/interface" -iname "loadscreeneasternkingdom.blp" | head -n 1)"
fi

ICONS="$(icons_lua)"
names=()
jobs=()
for shot in "${shots[@]}"; do
	style="${shot%%:*}"
	variant="current"
	[[ "$shot" == *:* ]] && variant="${shot#*:}"
	name="$style"
	[[ "$variant" != current ]] && name="$style-$variant"
	names+=("$name")
	open_lua "$style" "$variant" "" >"$WORK/lua/$name.lua"
	open_lua "$style" "$variant" 0 >"$WORK/lua/$name-black.lua"
	open_lua "$style" "$variant" 1 >"$WORK/lua/$name-white.lua"
	[[ -n "${FULL:-}" ]] && jobs+=("$name.lua $name-full.png")
	jobs+=("$name-black.lua $name-black.png --filter QuickFoodBarList"
		"$name-white.lua $name-white.png --filter QuickFoodBarList")
done
for job in "${jobs[@]}"; do
	read -r -a args <<<"$job"
	sim "${args[@]}"
done
if [[ -n "${FULL:-}" ]]; then for name in "${names[@]}"; do cp "$WORK/raw/$name-full.png" "$OUT/"; done; fi

font="$(find "$CACHE/wow-ui-sim/fonts" -iname "FRIZQT__.TTF" | head -n 1)"
python3 -I scripts/screens_compose.py "$WORK/raw" "$OUT" "$background" "$font" "${names[@]}"
