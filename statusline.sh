#!/bin/bash
# claude-statusline by Mari Svennevik Notland 🌸 · https://github.com/Mariisno/claude-statusline · MIT License
# Line 1: greeting · project · git branch · model + effort · Sussi the cat
# Line 2: meters for context, the 5-hour limit and the weekly limit
# Claude Code runs this and shows whatever it prints at the bottom of the window.
# Nothing leaves your machine: it reads the JSON on stdin, prints two lines and keeps one
# small local usage snapshot (see below).
#
# Make it yours (environment variables, e.g. in the statusLine command):
#   STATUSLINE_NAME=Ola      the name in the greeting (empty: no name). Default: Mari
#   STATUSLINE_PERSONAL=0    turns off my signature: no name unless you set one, and no Sussi
#   STATUSLINE_THEME=jul     Christmas theme from 1 December to 6 January, the usual line otherwise

VERSION="1.2.0"
case "${1:-}" in
  --version|-v) echo "claude-statusline $VERSION by Mari Svennevik Notland"; exit 0 ;;
  --help|-h)
    cat <<'EOF'
claude-statusline: a cozy two-line status line for Claude Code
by Mari Svennevik Notland 🌸 · https://github.com/Mariisno/claude-statusline

Claude Code pipes its session JSON to stdin, and the script prints two lines.

  STATUSLINE_NAME=Ola      the name in the greeting (empty: no name). Default: Mari
  STATUSLINE_PERSONAL=0    turns off my signature: no name unless you set one, and no Sussi
  STATUSLINE_THEME=jul     Christmas theme from 1 December to 6 January, the usual line otherwise

  --help     this text
  --version  the version
EOF
    exit 0 ;;
esac

# My signature: my name in the greeting and Sussi, the cat my design system is named after.
personal="${STATUSLINE_PERSONAL:-1}"
if [ -n "${STATUSLINE_NAME+set}" ]; then name="$STATUSLINE_NAME"
elif [ "$personal" = "0" ]; then name=""
else name="Mari"; fi
hi="${name:+, $name}"

input=$(cat)

# Persist a usage snapshot for the claude-usage widget (additivt, skadefritt).
CU_DIR="$HOME/Library/Caches/claude-usage"; mkdir -p "$CU_DIR"
printf '%s' "$input" | jq -c '{rate_limits, context_window, capturedAt: now}' \
  > "$CU_DIR/snapshot.json.tmp" 2>/dev/null && mv "$CU_DIR/snapshot.json.tmp" "$CU_DIR/snapshot.json"

model=$(echo "$input" | jq -r '.model.display_name // "Claude"')
dir=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // empty')
project=$(basename "${dir:-~}")

# Greeting that follows the clock
hour=$((10#$(date +%H)))
if   [ "$hour" -ge 6 ]  && [ "$hour" -lt 10 ]; then greeting="God morgen$hi ☀️"
elif [ "$hour" -ge 10 ] && [ "$hour" -lt 17 ]; then greeting="God dag$hi 🌤️"
elif [ "$hour" -ge 17 ] && [ "$hour" -lt 23 ]; then greeting="God kveld$hi 🌙"
else greeting="God natt$hi ✨"
fi

# 🎄 The Christmas theme. It is off while ~/.claude/jul-av exists: that file is the switch /jul uses (themes/jul).
jul=""
if [ "${STATUSLINE_THEME:-}" = "jul" ] && [ ! -f "$HOME/.claude/jul-av" ]; then
  case "$(date +%m%d)" in 12*|010[1-6]) jul=1; greeting="${greeting% *} 🎄" ;; esac
fi

# Narrow window, such as two sessions side by side: only what differs between them, so it stays calm.
# Claude Code passes the width in COLUMNS. Without it, the full line is shown.
narrow=""
case "${COLUMNS:-}" in ''|*[!0-9]*) ;; *) [ "$COLUMNS" -lt 120 ] && { narrow=1; hello="$greeting"; greeting="${greeting##* }"; } ;; esac
# Side by side in tmux, what the panes share is shown once. With the Christmas bar on (themes/jul, @jul), the limits
# move down to that bar and each pane gets one line. Without it, the left pane shows them and the others only their own.
second=""; bar=""
if [ -n "$narrow" ] && [ -n "${TMUX_PANE:-}" ]; then
  IFS='|' read -r at_left bar bar_limits < <(tmux display-message -p -t "$TMUX_PANE" '#{pane_at_left}|#{@jul}|#{@claude_limits}' 2>/dev/null)
  [ "$at_left" = 0 ] && second=1
fi
if [ -n "$second$bar" ]; then greeting=""; fi
short() { if [ -n "$bar" ] && [ "${#1}" -gt 16 ]; then printf '%s…' "${1:0:15}"; else printf '%s' "$1"; fi; }
project=$(short "$project")

# Effort level (how deeply Claude thinks), shown next to the model name
effort=$(echo "$input" | jq -r '.effort.level // empty')
# Effort below high is shown in peach, so an accidental downgrade is visible
effort_tag=""
if [ -n "$effort" ]; then
  case "$effort" in high|xhigh|max) effort_tag=" · $effort" ;;
                   *) effort_tag=" · \033[38;5;223m$effort\033[38;5;245m" ;; esac
fi

# Percentages can arrive as decimals (33.3), and $((…)) only takes whole numbers.
# Rounds in plain bash, because printf %.0f fails under a locale with a decimal comma.
num() { # num 33.3 → 33 · 66.6 → 67
  local v=${1:-0} i f
  i=${v%%.*}; f=${v#"$i"}; f=${f#.}
  [ "${f:0:1}" -ge 5 ] 2>/dev/null && i=$((${i:-0} + 1))
  printf "%s" "${i:-0}"
}

# Usage numbers (shown as meters on line 2):
usage=""
limit_used=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
if [ -n "$limit_used" ]; then
  left=$((100 - $(num "$limit_used")))
  batt="🔋"; [ "$left" -lt 30 ] && batt="🪫"
  usage="$batt ${left}%"
fi
ctx_used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
[ -n "$ctx_used" ] && usage="$usage  🧠 ${ctx_used}%"

# 🐈 Sussi trots across the line, one step per second.
# The status line redraws while Claude works, so she appears to run. At night she sleeps.
track_len=6
cat_track=""
if [ -n "$jul" ]; then  # the reindeer and the nisse run ahead, and Sussi follows
  track_len=8
  pos=$(( track_len - 1 - ($(date +%s) % track_len) ))
  for ((i = 0; i < track_len; i++)); do
    case $((i - pos)) in
      0) cat_track+="🦌" ;;
      1) cat_track+="🎅" ;;
      3) if [ "$personal" = "0" ]; then cat_track+="· "; else cat_track+="🐈"; fi ;;
      *) cat_track+="· " ;;
    esac
  done
  cat_track="🎁 ${cat_track} 🎁"
elif [ "$personal" = "0" ]; then :
elif [ "$hour" -ge 23 ] || [ "$hour" -lt 6 ]; then cat_track="🐈💤"
else
  pos=$(( track_len - 1 - ($(date +%s) % track_len) ))  # runs right-to-left, then loops
  for ((i = 0; i < track_len; i++)); do
    if   [ "$i" -eq "$pos" ];        then cat_track+="🐈"
    elif [ "$i" -eq $((pos + 2)) ];  then cat_track+="🐾"
    else cat_track+="  "
    fi
  done
fi

full_track="$cat_track"
if [ -n "$second$bar" ]; then cat_track=""
elif [ -n "$narrow" ] && [ -n "$cat_track" ]; then
  if [ -n "$jul" ]; then cat_track="🦌🎅"; else case "$cat_track" in *💤) ;; *) cat_track="🐈" ;; esac; fi
fi

# Git branch, with * when there are unsaved (uncommitted) changes
branch=""
if [ -n "$dir" ] && git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  branch=$(git -C "$dir" branch --show-current 2>/dev/null)
  [ -z "$branch" ] && branch=$(git -C "$dir" rev-parse --short HEAD 2>/dev/null)
  [ -n "$(git -C "$dir" status --porcelain 2>/dev/null | head -1)" ] && branch="$branch*"
  branch="  \033[38;5;183m$(short "$branch")\033[0m"
fi

# Pastel palette (256-colour, made for dark themes)
PINK=218; BLUE=117; LAVENDER=183; MINT=151; PEACH=223; CORAL=209; DIM=245; FAINT=242

# Pink greeting · blue project · lavender branch · dim model + effort · Sussi
# With the bar on, the two panes share the fun: the left one says hello, the right one has the cat (and the reindeer).
# Only when there is room, so the numbers are never cut off.
run=""
if [ -n "$bar" ]; then
  room=$((COLUMNS - 6 - ${#project} - ${#model}))
  [ -n "$effort" ] && room=$((room - 3 - ${#effort}))
  [ -n "$branch" ] && room=$((room + 21 - ${#branch}))  # 21 characters of colour codes take no room
  [ -n "$ctx_used" ] && room=$((room - 21))
  if [ -z "$second" ]; then
    if [ "$room" -ge $((${#hello} + 3)) ]; then greeting="$hello"; elif [ "$room" -ge 4 ]; then greeting="${hello##* }"; fi
  elif [ "$room" -ge 25 ] || [ -z "$full_track" ]; then run="$full_track"
  elif [ "$room" -ge 6 ]; then if [ -n "$jul" ]; then run="🦌🎅"; else run="🐈"; fi; fi
fi
end="\n"; [ -n "$bar" ] && end="  "  # one line when the bar has the rest
[ -n "$greeting" ] && printf "\033[38;5;${PINK}m%s\033[0m  " "$greeting"
printf "\033[38;5;${BLUE}m%s\033[0m%b  \033[38;5;${DIM}m%s%b\033[0m%s%b" \
  "$project" "$branch" "$model" "$effort_tag" "${cat_track:+  $cat_track}" "$end"

# ── Line 2: soft dot meters ───────────────────────────────────────────────────
#   ctx  how full this conversation is
#   5h   the 5-hour limit, and time until it resets
#   7d   the weekly limit, and the day and time it resets
# Mint under 50 %, peach from 50 %, coral from 80 % (coral stays clear of the pink greeting).
tone() { if [ "$1" -ge 80 ]; then echo $CORAL; elif [ "$1" -ge 50 ]; then echo $PEACH; else echo $MINT; fi; }
dots() { # dots <percent>  →  ●●●○○○○○○○
  local p=$1 w=10 fill c; c=$(tone "$p")
  fill=$(( (p * w + 50) / 100 )); [ "$fill" -gt "$w" ] && fill=$w
  printf "\033[38;5;%sm" "$c";      for ((i = 0; i < fill; i++)); do printf "●"; done
  printf "\033[38;5;%sm" "$FAINT";  for ((i = fill; i < w; i++)); do printf "○"; done
  printf "\033[0m"
}
meter() { # meter <label> <percent> [extra]
  local c; c=$(tone "$2")
  if [ -n "$narrow" ] && [ "$1" != ctx ]; then  # the limits are the same in every window: just the number
    printf "\033[38;5;%sm%s\033[0m \033[38;5;%sm%s%%\033[0m" "$DIM" "$1" "$c" "$2"; return
  fi
  printf "\033[38;5;%sm%s\033[0m %s \033[38;5;%sm%s%%\033[0m" "$DIM" "$1" "$(dots "$2")" "$c" "$2"
  [ -n "${3:-}" ] && printf " \033[38;5;%sm· %s\033[0m" "$LAVENDER" "$3"
}
until_reset() { # until_reset <epoch>  →  "1h 23m"
  local s=$(( ${1%%.*} - $(date +%s) )); [ "$s" -lt 0 ] && s=0
  printf "%dh %02dm" $((s / 3600)) $((s % 3600 / 60))
}
reset_day() { # reset_day <epoch>  →  "fre 16:57" (macOS date -r, GNU date -d fallback)
  local days=(man tir ons tor fre lør søn) d t
  local e=${1%%.*}
  d=$(date -r "$e" +%u 2>/dev/null || date -d "@$e" +%u)
  t=$(date -r "$e" +%H:%M 2>/dev/null || date -d "@$e" +%H:%M)
  printf "%s %s" "${days[$((d - 1))]}" "$t"
}

bar_meter() { # bar_meter <label> <percent> [extra]  →  the same meter in tmux colours
  local fill=$(( ($2 + 5) / 10 )) on="" off="" i c; c=$(tone "$2")
  [ "$fill" -gt 10 ] && fill=10
  for ((i = 0; i < 10; i++)); do if [ "$i" -lt "$fill" ]; then on+="●"; else off+="○"; fi; done
  printf '#[fg=colour248]%s #[fg=colour%s]%s#[fg=colour%s]%s #[fg=colour%s]%s%%' "$1" "$c" "$on" "$DIM" "$off" "$c" "$2"
  [ -n "${3:-}" ] && printf ' #[fg=colour%s]· %s' "$LAVENDER" "$3"
}

parts=()
[ -n "$ctx_used" ] && parts+=("$(meter ctx "$(num "$ctx_used")")")
h5=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
if [ -n "$h5" ] && [ -z "$bar" ] && { [ -z "$second" ] || [ "$(num "$h5")" -ge 80 ]; }; then  # near the limit it shows everywhere
  r=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
  parts+=("$(meter 5h "$(num "$h5")" "${r:+$(until_reset "$r")}")")
fi
d7=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
if [ -n "$d7" ] && [ -z "$bar" ] && { [ -z "$second" ] || [ "$(num "$d7")" -ge 80 ]; }; then
  r=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')
  parts+=("$(meter 7d "$(num "$d7")" "${r:+$(reset_day "$r")}")")
fi
if [ -n "$bar" ] && [ -z "$second" ] && [ -n "$h5$d7" ]; then  # the left pane hands the limits to the bar
  ny=""
  if [ -n "$h5" ]; then
    r=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
    ny+="$(bar_meter 5h "$(num "$h5")" "${r:+$(until_reset "$r")}")   "
  fi
  if [ -n "$d7" ]; then
    r=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')
    ny+="$(bar_meter 7d "$(num "$d7")" "${r:+$(reset_day "$r")}")   "
  fi
  [ "$ny" = "$bar_limits" ] || tmux set-option -w -t "$TMUX_PANE" @claude_limits "$ny" 2>/dev/null
fi
if [ ${#parts[@]} -gt 0 ]; then
  out="${parts[0]}"; for m in "${parts[@]:1}"; do out="$out   $m"; done
  printf "%s" "$out"
fi
[ -n "$run" ] && printf "  %s" "$run"
exit 0
