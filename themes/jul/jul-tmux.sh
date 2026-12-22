#!/bin/bash
# Juletema for tmux: lysslynge over linja, nedtelling til julaften og dempede farger.
#   jul-tmux.sh            på i øktene som er åpne i et vindu nå
#   jul-tmux.sh <økt …>    på i øktene du nevner
#   jul-tmux.sh --av       av overalt, tilbake til din egen linje
# Rører ikke ~/.tmux.conf. Går av seg selv 7. januar. Alt settes per økt, så --av fjerner bare det som ble satt her.
VALG="status status-interval status-style status-format message-style @jul"

av() {
  tmux list-sessions -F '#{@jul} #{session_name}' 2>/dev/null | sed -n 's/^1 //p' | while IFS= read -r s; do
    tmux list-windows -t "=$s:" -F '#{window_id}' | while IFS= read -r w; do tmux set -wu -t "$w" @claude_limits; done
    for o in $VALG; do tmux set -u -t "=$s:" "$o"; done
  done
}
[ "$1" = "--av" ] && { av; exit 0; }

# Etter 6. januar er jula over.
case "$(date +%m%d)" in 12*|010[1-6]) ;; *) echo "Jula er over. Temaet kommer tilbake 1. desember."; exit 0 ;; esac

GRAN="#24352c" LYS="#dfe7df" SVAK="#9fb0a4" GULL="#d8bd7d"
LEDNING="#4f6256"
# Fire dempede lys. Annenhver pære er tent, og de bytter hvert femte sekund.
lenke() { # $1 = 0 eller 1: hvilke som er tent
  local farger=("#d8bd7d" "#c08079" "#8fb39a" "#9db7c9") ut="" i
  for ((i = 0; i < 80; i++)); do
    if [ $((i % 2)) = "$1" ]; then ut+="#[fg=$LEDNING]──#[fg=${farger[i % 4]}]●"; else ut+="#[fg=$LEDNING]──○"; fi
  done
  printf '%s' "$ut"
}
HILSEN='#{?#{m/r:^(12(0[1-9]|1[0-9]|2[0-2])),%m%d},#{e|-:24,%d} dager til julaften,#{?#{==:%m%d,1223},God lille julaften,#{?#{m/r:^122[4-6],%m%d},God jul,#{?#{m/r:^12(2|30),%m%d},God romjul,#{?#{==:%m%d,1231},Godt nyttår,Godt nytt år}}}}}'
# Nedtellingen henger midt i lysslynga, så linja under har plass til faner, kvoter og klokke.
SLYNGE="#[bg=$GRAN]#{?#{m/r:[02468]\$,%S},$(lenke 0),$(lenke 1)}#[align=absolute-centre fg=$GULL bg=$GRAN]   $HILSEN   "
FANE="#[range=window|#{window_index}] #I #W #[norange]"
AKTIV="#[range=window|#{window_index} list=focus]#[fg=$GRAN bg=$GULL bold] #I #W #[norange list=on]#[fg=$LYS bg=$GRAN nobold]"
# Kvotene fra statuslinja, bare når vinduet er delt (da viser ikke rutene dem selv).
KVOTE="#{?#{&&:#{!=:#{window_panes},1},#{==:#{window_zoomed_flag},0}},#{@claude_limits},}"
LINJE="#[align=left fg=$GULL bg=$GRAN bold] 🎄 #S #[nobold fg=$LYS]#[list=on align=left]#[list=left-marker]<#[list=right-marker]>#[list=on]#{W:$FANE,$AKTIV}#[nolist align=right]$KVOTE#[fg=$SVAK bg=$GRAN]%H:%M "

if [ $# -gt 0 ]; then okter=$(printf '%s\n' "$@"); else okter=$(tmux list-sessions -F '#{?session_attached,1,0} #{session_name}' | sed -n 's/^1 //p'); fi
[ -n "$okter" ] || { echo "Fant ingen åpen tmux-økt."; exit 1; }
printf '%s\n' "$okter" | while IFS= read -r s; do
  tmux has-session -t "=$s" 2>/dev/null || { echo "Fant ikke økta $s."; continue; }
  tmux set -t "=$s:" status-style "bg=$GRAN,fg=$LYS"
  tmux set -t "=$s:" 'status-format[0]' "$SLYNGE"
  tmux set -t "=$s:" 'status-format[1]' "$LINJE"
  tmux set -t "=$s:" message-style "bg=$GULL,fg=$GRAN,fill=$GULL"
  tmux set -t "=$s:" status-interval 5
  tmux set -t "=$s:" status 2
  tmux set -t "=$s:" @jul 1
done
aar=$(date +%Y); [ "$(date +%m)" = 12 ] && aar=$((aar + 1))
slutt=$(date -j -f '%Y-%m-%d %H:%M:%S' "$aar-01-07 00:00:00" +%s 2>/dev/null || date -d "$aar-01-07" +%s)
tmux run-shell -b -d $((slutt - $(date +%s))) "'$(cd "$(dirname "$0")" && pwd)/$(basename "$0")' --av"
