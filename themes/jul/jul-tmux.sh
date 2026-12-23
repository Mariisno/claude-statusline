#!/bin/bash
# Juletema for tmux: nissen kjører over en stjernehimmel med nedtellingen bak sleden, og fanene står rolig under.
#   jul-tmux.sh            på i øktene som er åpne i et vindu nå
#   jul-tmux.sh <økt …>    på i øktene du nevner
#   jul-tmux.sh --av       av overalt, tilbake til din egen linje
# Rører ikke ~/.tmux.conf. Går av seg selv 7. januar. Alt settes per økt, så --av fjerner bare det som ble satt her.
VALG="status status-interval status-style status-format message-style @jul @himmel"

av() {
  tmux list-sessions -F '#{@jul} #{session_name}' 2>/dev/null | sed -n 's/^1 //p' | while IFS= read -r s; do
    tmux list-windows -t "=$s:" -F '#{window_id}' | while IFS= read -r w; do tmux set -wu -t "$w" @claude_limits; done
    for o in $VALG; do tmux set -u -t "=$s:" "$o"; done
  done
}
[ "$1" = "--av" ] && { av; exit 0; }

# Etter 6. januar er jula over.
case "$(date +%m%d)" in 12*|010[1-6]) ;; *) echo "Jula er over. Temaet kommer tilbake 1. desember."; exit 0 ;; esac

HIMMEL="#1b2740" BAKKE="#263453" SNO="#dbe5f2" FANER="#c5d0e4" SVAK="#a9b6cf" STJERNE="#8fa3c7" VARM="#e9e2c8"
# Stjernene står stille. De ligger i et eget valg, så sleden kan dele himmelen i det som er foran og bak den.
mellom=(5 9 4 11 6 8 3 10) tegn=("✦" "·" "." "✧" "·" "*" ".") stjerner=""
for ((i = 0; i < 70; i++)); do printf -v luft '%*s' "${mellom[i * 3 % 8]}" ""; stjerner+="$luft${tegn[i * 5 % 7]}"; done
HILSEN='#{?#{m/r:^(12(0[1-9]|1[0-9]|2[0-2])),%m%d},#{e|-:24,%d} dager til julaften,#{?#{==:%m%d,1223},God lille julaften,#{?#{m/r:^122[4-6],%m%d},God jul,#{?#{m/r:^12(2|30),%m%d},God romjul,#{?#{==:%m%d,1231},Godt nyttår,Godt nytt år}}}}}'
# Sleden flytter seg én kolonne i sekundet mot venstre, og begynner på nytt fra høyre når den er framme.
BREDDE="#{e|+:16,#{w:$HILSEN}}"
PLASS="#{e|-:#{client_width},$BREDDE}"
FORAN="#{e|-:$PLASS,#{e|m:%s,$PLASS}}"
BAK="#{e|-:$PLASS,$FORAN}"
SLEDE="· · 🦌🦌🎅🎁  #[fg=$VARM]$HILSEN#[fg=$STJERNE]  "
KJOR="#{=/$FORAN/:@himmel}$SLEDE#{?$BAK,#{=/-$BAK/:#{=/#{client_width}/:@himmel}},}"
TOPP="#[bg=$HIMMEL fg=$STJERNE]#{?#{e|<:#{client_width},60},#[align=centre]$SLEDE,$KJOR}"
FANE="#[range=window|#{window_index}] #I #W #[norange]"
AKTIV="#[range=window|#{window_index} list=focus]#[fg=$HIMMEL bg=$SNO bold] #I #W #[norange list=on]#[fg=$FANER bg=$BAKKE nobold]"
# Kvotene fra statuslinja, bare når vinduet er delt (da viser ikke rutene dem selv).
KVOTE="#{?#{&&:#{e|>=:#{client_width},100},#{&&:#{!=:#{window_panes},1},#{==:#{window_zoomed_flag},0}}},#{@claude_limits},}"
LINJE="#[fg=$FANER bg=$BAKKE]#[list=on align=left]#[list=left-marker]<#[list=right-marker]>#[list=on]#{W:$FANE,$AKTIV}#[nolist align=right]$KVOTE#[fg=$SVAK bg=$BAKKE]%H:%M "

if [ $# -gt 0 ]; then okter=$(printf '%s\n' "$@"); else okter=$(tmux list-sessions -F '#{?session_attached,1,0} #{session_name}' | sed -n 's/^1 //p'); fi
[ -n "$okter" ] || { echo "Fant ingen åpen tmux-økt."; exit 1; }
printf '%s\n' "$okter" | while IFS= read -r s; do
  tmux has-session -t "=$s" 2>/dev/null || { echo "Fant ikke økta $s."; continue; }
  tmux set -t "=$s:" status-style "bg=$BAKKE,fg=$FANER"
  tmux set -t "=$s:" @himmel "$stjerner"
  tmux set -t "=$s:" 'status-format[0]' "$TOPP"
  tmux set -t "=$s:" 'status-format[1]' "$LINJE"
  tmux set -t "=$s:" message-style "bg=$SNO,fg=$HIMMEL,fill=$SNO"
  tmux set -t "=$s:" status-interval 1
  tmux set -t "=$s:" status 2
  tmux set -t "=$s:" @jul 1
done
aar=$(date +%Y); [ "$(date +%m)" = 12 ] && aar=$((aar + 1))
slutt=$(date -j -f '%Y-%m-%d %H:%M:%S' "$aar-01-07 00:00:00" +%s 2>/dev/null || date -d "$aar-01-07" +%s)
tmux run-shell -b -d $((slutt - $(date +%s))) "'$(cd "$(dirname "$0")" && pwd)/$(basename "$0")' --av"
