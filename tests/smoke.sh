#!/bin/bash
# Smoke test: feeds statusline.sh the JSON Claude Code sends and checks that it
# prints both lines without errors. HOME points at a temp folder, so the usage
# snapshot never lands in the real ~/Library/Caches. Run: bash tests/smoke.sh
set -u
unset TMUX TMUX_PANE  # the test may itself run in a tmux pane
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
failed=0

run() { # run <name> <json> <text the output must contain> [text it must NOT contain]
  local out err
  out=$(printf '%s' "$2" | HOME="$tmp" bash "$root/statusline.sh" 2>"$tmp/err"); err=$(cat "$tmp/err")
  if [ -n "$err" ]; then echo "✗ $1: stderr: $err"; failed=1
  elif [[ "$out" != *"$3"* ]]; then echo "✗ $1: missing «$3» in: $out"; failed=1
  elif [ -n "${4:-}" ] && [[ "$out" == *"$4"* ]]; then echo "✗ $1: should not show «$4» in: $out"; failed=1
  else echo "✓ $1"; fi
}

now=$(date +%s)
full='{"model":{"display_name":"Opus"},"workspace":{"current_dir":"'"$root"'"},"effort":{"level":"high"},
  "context_window":{"used_percentage":40},
  "rate_limits":{"five_hour":{"used_percentage":25,"resets_at":'$((now + 3600))'},
                 "seven_day":{"used_percentage":60,"resets_at":'$((now + 86400))'}}}'
run 'full input' "$full" 'Opus'
run 'empty input' '{}' 'Claude'
run 'low effort' '{"model":{"display_name":"Opus"},"effort":{"level":"medium"}}' 'medium'
run 'decimal percentages' '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":12.5},
  "rate_limits":{"five_hour":{"used_percentage":33.3}}}' 'Opus'
run 'rounds to whole percent' '{"model":{"display_name":"Opus"},"rate_limits":{"five_hour":{"used_percentage":66.6}}}' '67%'
run 'decimal reset times' '{"model":{"display_name":"Opus"},"rate_limits":{"five_hour":{"used_percentage":10,"resets_at":'$((now + 3600)).5'},
  "seven_day":{"used_percentage":20,"resets_at":'$((now + 86400)).5'}}}' '7d'
# My signature is on by default, and one variable turns it off. No account tags, ever.
opus='{"model":{"display_name":"Opus"}}'
run 'signature: name' "$opus" ', Mari'
run 'signature: Sussi' "$opus" '🐈'
STATUSLINE_PERSONAL=0 run 'signature off: no name' "$opus" 'Opus' 'Mari'
STATUSLINE_PERSONAL=0 run 'signature off: no Sussi' "$opus" 'Opus' '🐈'
STATUSLINE_NAME=Ola run 'own name' "$opus" ', Ola' 'Mari'
STATUSLINE_NAME= run 'no name' "$opus" 'Opus' 'Mari'
CLAUDE_CONFIG_DIR="$tmp/.claude-second" run 'no account tag' "$opus" 'Opus' 'SECOND'
# Narrow windows get a short version, and an unknown width gets the full one.
COLUMNS=88 run 'narrow: no greeting text' "$full" 'Opus' ', Mari'
COLUMNS=88 run 'narrow: context keeps its dots' "$full" '●●●●'
COLUMNS=88 run 'narrow: limits are numbers only' "$full" '60%' '●●●●●●○'
COLUMNS=176 run 'wide: full line' "$full" ', Mari'
COLUMNS= run 'unknown width: full line' "$full" ', Mari'
# Side by side in tmux: a fake tmux answers whether the pane is at the left edge.
mkdir -p "$tmp/tm"; printf '#!/bin/bash\n[ "$1" = set-option ] && { echo "${@: -1}" >> "$HOME/bar"; exit; }\necho "$AT_LEFT|${BAR:-}|"\n' > "$tmp/tm/tmux"; chmod +x "$tmp/tm/tmux"
pane() { PATH="$tmp/tm:$PATH" TMUX_PANE=%1 AT_LEFT="$1" COLUMNS="$2" run "${@:3}"; }
pane 1 88 'left pane: shows the shared limits' "$full" '60%'
pane 0 88 'right pane: no shared limits' "$full" '40%' '60%'
pane 0 88 'right pane: no cat' "$full" 'Opus' '🐈'
pane 0 88 'right pane: a limit from 80 % still shows' "${full/:60/:85}" '85%'
BAR=1 pane 1 88 'bar: one line, limits moved down' "$full" '40%' $'\n'
plain=$(sed 's/#\[[^]]*\]//g' "$tmp/bar")
[[ "$plain" == '5h ●●●○○○○○○○ 25% · '*'7d ●●●●●●○○○○ 60% · '* ]] && echo '✓ bar: got the limits' || { echo "✗ bar: got «$(cat "$tmp/bar")»"; failed=1; }
BAR=1 pane 0 88 'bar: right pane is one line too' "$full" '40%' '60%'
short='{"model":{"display_name":"Opus"},"workspace":{"current_dir":"/my-project"},"context_window":{"used_percentage":40}}'
BAR=1 pane 1 88 'bar: the left pane says hello' "$short" ', Mari' '🐈'
BAR=1 pane 0 88 'bar: the right pane has the cat' "$short" '🐈' ', Mari'
BAR=1 pane 0 45 'bar: no cat when there is no room' "$short" '40%' '🐈'
BAR=1 STATUSLINE_PERSONAL=0 pane 0 88 'bar: no cat without the signature' "$full" '40%' '🐈'
pane 0 176 'wide pane: full line' "$full" ', Mari'
# The Christmas theme: opt-in, only in season, and off while ~/.claude/jul-av exists.
mkdir -p "$tmp/bin" "$tmp/.claude"
printf '#!/bin/bash\n[ "$1" = "+%%m%%d" ] && { echo "$FAKE_DAY"; exit; }\nexec %s "$@"\n' "$(command -v date)" > "$tmp/bin/date"; chmod +x "$tmp/bin/date"
jul() { PATH="$tmp/bin:$PATH" FAKE_DAY="$1" STATUSLINE_THEME="$2" run "${@:3}"; }
jul 1222 jul 'jul: tree in the greeting' "$opus" ', Mari 🎄'
jul 0106 jul 'jul: last day' "$opus" '🎁'
jul 0107 jul 'jul: over on 7 January' "$opus" 'Opus' '🎄'
jul 1222 '' 'jul: off unless you ask for it' "$opus" 'Opus' '🎄'
STATUSLINE_PERSONAL=0 jul 1222 jul 'jul: no Sussi without the signature' "$opus" '🎁' '🐈'
touch "$tmp/.claude/jul-av"; jul 1222 jul 'jul: off with the jul-av file' "$opus" 'Opus' '🎄'; rm "$tmp/.claude/jul-av"
for flag in --version --help; do
  out=$(bash "$root/statusline.sh" "$flag" </dev/null 2>&1)
  if [[ "$out" == *"by Mari Svennevik Notland"* ]]; then echo "✓ $flag"; else echo "✗ $flag: $out"; failed=1; fi
done
# A decimal comma locale must not break the rounding (printf %.0f does under nb_NO).
if locale -a 2>/dev/null | grep -qiE "^nb_NO\.utf-?8$"; then
  LC_ALL=nb_NO.UTF-8 run 'Norwegian locale' '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":12.5}}' '13%'
else echo "- Norwegian locale: skipped, nb_NO.UTF-8 is not installed"; fi

exit $failed
