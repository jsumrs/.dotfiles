#!/usr/bin/env bash
# Display settings TUI for the DISP button in Waybar.
# Runs inside kitty (app_id "displays", floated by sway/config.d/50-rules-displays.conf).
# Uses wlr-randr to read and change outputs, and whiptail for the menus. Whiptail uses
# the same newt library as nmtui, so the NEWT_COLORS below match the NET popup.
# Changes last until logout; see the "Make permanent" item for a sway `output` line.

export NEWT_COLORS='root=lightgray,black roottext=lightgray,black helpline=white,cyan window=lightgray,black border=cyan,black shadow=black,black title=brightcyan,black label=lightgray,black textbox=lightgray,black acttextbox=white,cyan listbox=lightgray,black actlistbox=lightgray,black sellistbox=white,cyan actsellistbox=black,lightgray button=white,cyan actbutton=black,lightgray compactbutton=lightgray,black checkbox=lightgray,black actcheckbox=black,cyan entry=black,lightgray disentry=gray,black emptyscale=,gray fullscale=,cyan'

TITLE='Display Settings'

for cmd in wlr-randr jq whiptail; do
    if ! command -v "$cmd" >/dev/null; then
        echo "$cmd is not installed."
        read -rp 'Press Enter to close.'
        exit 1
    fi
done

json() { wlr-randr --json; }

# whiptail draws on the terminal and prints the choice on stderr
menu() { whiptail --title "$TITLE" --notags "$@" 3>&1 1>&2 2>&3; }

msg() { whiptail --title "$TITLE" --msgbox "$1" 0 0; }

# Apply a wlr-randr change and show any error
apply() {
    local err
    if ! err=$(wlr-randr --output "$@" 2>&1); then
        msg "wlr-randr failed:\n\n$err"
    fi
}

# Logical size (after scale and rotation) of an output: prints "W H"
logical_size() {
    json | jq -r --arg o "$1" '
        .[] | select(.name == $o) as $x
        | ($x.modes[] | select(.current)) as $m
        | (if ($x.transform | test("90|270")) then [$m.height, $m.width] else [$m.width, $m.height] end)
        | map(. / $x.scale | floor) | "\(.[0]) \(.[1])"'
}

choose_mode() {
    local o=$1 items=() choice
    while IFS=$'\t' read -r tag label; do items+=("$tag" "$label"); done < <(json | jq -r --arg o "$o" '
        .[] | select(.name == $o) | .modes[]
        | "\(.width)x\(.height)@\(.refresh)\t\(.width)x\(.height) @ \(.refresh | . * 100 | round / 100) Hz\(if .preferred then "  (preferred)" else "" end)\(if .current then "  *" else "" end)"')
    choice=$(menu --menu "Resolution for $o" 0 0 0 "${items[@]}") || return
    apply "$o" --mode "${choice%@*}@${choice#*@}Hz"
}

choose_scale() {
    local o=$1 choice
    choice=$(menu --menu "Scale for $o" 0 0 0 \
        1 '1.0' 1.25 '1.25' 1.5 '1.5' 1.75 '1.75' 2 '2.0' custom 'Custom...') || return
    if [ "$choice" = custom ]; then
        choice=$(whiptail --title "$TITLE" --inputbox 'Scale (e.g. 1.6)' 0 0 3>&1 1>&2 2>&3) || return
    fi
    apply "$o" --scale "$choice"
}

choose_rotation() {
    local o=$1 choice
    choice=$(menu --menu "Rotation for $o" 0 0 0 \
        normal 'Normal' 90 '90 degrees' 180 '180 degrees' 270 '270 degrees' \
        flipped 'Flipped' flipped-90 'Flipped 90' flipped-180 'Flipped 180' flipped-270 'Flipped 270') || return
    apply "$o" --transform "$choice"
}

choose_position() {
    local o=$1 items=() ref side rx ry rw rh w h x y
    while read -r name; do
        [ "$name" != "$o" ] && items+=("$name" "$name")
    done < <(json | jq -r '.[] | select(.enabled) | .name')
    if [ ${#items[@]} -eq 0 ]; then
        msg 'No other enabled display to place this one next to.'
        return
    fi
    ref=$(menu --menu "Place $o relative to" 0 0 0 "${items[@]}") || return
    side=$(menu --menu "Place $o ... $ref" 0 0 0 \
        right 'Right of' left 'Left of' above 'Above' below 'Below' same 'Same position (mirror)') || return

    read -r rx ry < <(json | jq -r --arg o "$ref" '.[] | select(.name == $o) | "\(.position.x) \(.position.y)"')
    read -r rw rh < <(logical_size "$ref")
    read -r w h < <(logical_size "$o")
    case $side in
        right) x=$((rx + rw)); y=$ry ;;
        left)  x=$((rx - w));  y=$ry ;;
        above) x=$rx; y=$((ry - h)) ;;
        below) x=$rx; y=$((ry + rh)) ;;
        same)  x=$rx; y=$ry ;;
    esac
    apply "$o" --pos "$x,$y"
}

show_sway_line() {
    local line
    line=$(json | jq -r --arg o "$1" '
        .[] | select(.name == $o)
        | if .enabled then
            (.modes[] | select(.current)) as $m
            | "output \(.name) mode \($m.width)x\($m.height)@\($m.refresh)Hz pos \(.position.x) \(.position.y) scale \(.scale * 100 | round / 100) transform \(.transform)"
          else "output \(.name) disable" end')
    msg "To keep this after logout, add this line to ~/.config/sway/config:\n\n$line"
}

output_menu() {
    local o=$1 enabled choice toggle
    while true; do
        enabled=$(json | jq -r --arg o "$o" '.[] | select(.name == $o) | .enabled')
        [ "$enabled" = true ] && toggle='Turn off' || toggle='Turn on'
        choice=$(menu --cancel-button Back --menu "$o" 0 0 0 \
            toggle "$toggle" mode 'Resolution / refresh' scale 'Scale' \
            position 'Position' rotate 'Rotation' sway 'Make permanent...') || return
        case $choice in
            toggle)
                if [ "$enabled" = true ]; then
                    if [ "$(json | jq '[.[] | select(.enabled)] | length')" -le 1 ]; then
                        msg 'This is the only display that is on. Turn another one on first.'
                    else
                        apply "$o" --off
                    fi
                else
                    apply "$o" --on
                fi ;;
            mode)     choose_mode "$o" ;;
            scale)    choose_scale "$o" ;;
            position) choose_position "$o" ;;
            rotate)   choose_rotation "$o" ;;
            sway)     show_sway_line "$o" ;;
        esac
    done
}

while true; do
    items=()
    while IFS=$'\t' read -r name label; do items+=("$name" "$label"); done < <(json | jq -r '
        .[] | "\(.name)\t\(.name)  \(if .enabled then
            ((.modes[] | select(.current)) as $m | "\($m.width)x\($m.height) @ \($m.refresh | round)Hz  at \(.position.x),\(.position.y)  x\(.scale * 100 | round / 100)")
          else "OFF" end)  \(.make) \(.model)"')
    choice=$(menu --cancel-button Close --menu 'Choose a display' 0 0 0 "${items[@]}") || exit 0
    output_menu "$choice"
done
