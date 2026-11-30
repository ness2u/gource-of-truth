#!/bin/bash
# The engine inside the container: harvest every repo's history into one log, make it
# project-aware (enrich.awk), render it with gource, and encode it with ffmpeg.
set -o pipefail

DATE_STR=$(date +%Y-%m-%d)
OUTPUT_DIR="/output"
mkdir -p "$OUTPUT_DIR"
OUTPUT_FILE="$OUTPUT_DIR/${DATE_STR}.mp4"
POSTER_FILE="$OUTPUT_DIR/${DATE_STR}.png"
WORK=/tmp/got
mkdir -p "$WORK"

source "$(dirname "$0")/common.sh"
ENRICH="$(dirname "$0")/enrich.awk"

# ---- settings (env overrides got.conf, got.conf overrides these defaults)
STYLE=${STYLE:-projects}                 # projects | classic (the pre-2026-11 look)
START_DATE=${START_DATE:-}               # YYYY-MM-DD; empty = one year back
RESOLUTION=${RESOLUTION:-1920x1080}
FPS=${FPS:-60}
SECONDS_PER_DAY=${SECONDS_PER_DAY:-2}
COLLAPSE_DEPTH=${COLLAPSE_DEPTH:-2}
USER_MODE=${USER_MODE:-project}
LEDGER_NAME=${LEDGER_NAME-ledger}
LEGEND_ROWS=${LEGEND_ROWS:-18}
HOLD_SECONDS=${HOLD_SECONDS:-6}
TITLE=${TITLE:-"gource of truth  ·  ~/git"}
X264_PRESET=${X264_PRESET:-medium}

if [ -z "$START_DATE" ]; then
    START_DATE=$(date -d "@$(( $(date +%s) - 365 * 86400 ))" +%Y-%m-%d)
fi
SINCE=$(date -d "$START_DATE" +%s)
WIDTH=${RESOLUTION%x*}; HEIGHT=${RESOLUTION#*x}

echo "Starting the Gource of Truth harvest..."
echo "Scan root: $SCAN_ROOT   window: $START_DATE..$DATE_STR   style: $STYLE"

# ---- 1. harvest: one custom log per repo, each path prefixed with the repo's place in the tree
git config --global --add safe.directory '*'
: > "$WORK/unsorted.txt"
REPO_RELS=""
while read -r repo_path; do
    relative_path="${repo_path#$SCAN_ROOT}"
    relative_path="${relative_path#/}"
    # The scan root is itself a repo (the ledger): give it a named branch rather than
    # scattering its files over the root node.
    [ -z "$relative_path" ] && relative_path="$LEDGER_NAME"
    REPO_RELS="$REPO_RELS $relative_path"
    echo "Processing: ${relative_path:-/}"
    prefix="/${relative_path:+$relative_path/}"
    gource --output-custom-log - "$repo_path" 2>/dev/null \
        | awk -F'|' -v OFS='|' -v p="$prefix" '{ sub(/^\//, "", $4); $4 = p $4; print }' \
        >> "$WORK/unsorted.txt"
done < <(get_repos)

sort -n -s -t'|' -k1,1 "$WORK/unsorted.txt" > "$WORK/combined.txt"
echo "Harvested $(wc -l < "$WORK/combined.txt") events."

# ---- 2. render options
LOG="$WORK/combined.txt"
VF=""
if [ "$STYLE" = "classic" ]; then
    GOURCE_OPTS=(--start-date "$START_DATE" --auto-skip-seconds 1 --seconds-per-day "$SECONDS_PER_DAY"
        --file-idle-time 0 --filename-time 2 --dir-name-depth 4 --user-scale 1.5)
else
    # Project-aware log: colour per project (docs paler than code), the project as the
    # worker, build noise dropped, deep paths collapsed; plus captions and a legend.
    NOISE="$NOISE_REGEX" awk \
        -v SINCE="$SINCE" -v SUBROOTS="$SUBPROJECT_ROOTS" -v REPOS="$REPO_RELS" \
        -v USER_MODE="$USER_MODE" -v AUTHOR_NAME="${AUTHOR_NAME:-}" -v COLOUR=project \
        -v DEPTH="$COLLAPSE_DEPTH" -v CAPTIONS="$WORK/captions.txt" -v LEGEND="$WORK/legend.txt" \
        -f "$ENRICH" "$LOG" "$LOG" > "$WORK/enriched.txt"
    LOG="$WORK/enriched.txt"
    echo "Enriched: $(wc -l < "$LOG") events, $(cut -d'|' -f4 "$LOG" | sort -u | wc -l) files."

    # sizes scale with the output height (tuned at 1080p)
    s() { echo $(( $1 * HEIGHT / 1080 )); }
    GOURCE_OPTS=(--seconds-per-day "$SECONDS_PER_DAY" --auto-skip-seconds 1
        --file-idle-time 0
        --hide filenames,mouse,progress
        --highlight-dirs --dir-name-depth 1 --dir-font-size "$(s 18)"
        --highlight-users --user-scale 1.6 --user-font-size "$(s 14)"
        --bloom-multiplier 0.6 --bloom-intensity 0.5
        --caption-file "$WORK/captions.txt" --caption-size "$(s 26)"
        --caption-duration 6 --caption-colour DDDDDD
        --title "$TITLE")

    # legend: a swatch and name per top project, burned in by ffmpeg
    font=/usr/share/gource/fonts/FreeSans.ttf
    fs=$(s 22); lh=$(s 31); x=$(s 30); y0=$(s 90); sw=$(( fs * 7 / 10 ))
    while IFS='|' read -r rank key colour count; do
        [ "$rank" -gt "$LEGEND_ROWS" ] && break
        y=$(( y0 + (rank - 1) * lh ))
        VF+="drawbox=x=$x:y=$(( y + fs / 5 )):w=$sw:h=$sw:color=0x${colour}:t=fill,"
        VF+="drawtext=fontfile=$font:text='${key//[\':]/}':x=$(( x + sw + fs / 2 )):y=$y:fontsize=$fs:fontcolor=0xDDDDDD:shadowcolor=black@0.6:shadowx=1:shadowy=1,"
    done < "$WORK/legend.txt"
fi
# hold the final frame so the finished tree can be read
VF+="tpad=stop_mode=clone:stop_duration=$HOLD_SECONDS"

# ---- 3. render + encode
echo "Rendering ${RESOLUTION}@${FPS} at ${SECONDS_PER_DAY}s/day (this takes a while)..."
xvfb-run -s "-screen 0 ${RESOLUTION}x24" \
    gource "$LOG" -"$RESOLUTION" --stop-at-end "${GOURCE_OPTS[@]}" \
    --output-framerate "$FPS" --output-ppm-stream - \
    | ffmpeg -y -loglevel warning -stats -r "$FPS" -f image2pipe -vcodec ppm -i - \
        -vf "$VF" -vcodec libx264 -preset "$X264_PRESET" -pix_fmt yuv420p -crf 18 "$OUTPUT_FILE"

# a poster of the finished tree (from the held last frame)
ffmpeg -y -loglevel error -sseof -1 -i "$OUTPUT_FILE" -frames:v 1 -update 1 "$POSTER_FILE"

echo "Video complete: $OUTPUT_FILE (poster: $POSTER_FILE)"
