#!/bin/sh
# herdr tab_bar_right status: CPU% (delta-based), RAM% and free disk with color indicators.
#
# Prints ONE line; herdr renders the last line of stdout and STRIPS
# ESC-prefixed control sequences -- so ANSI color codes do NOT survive.
# Color comes from emoji glyphs, which carry their own color.
# Set PLAIN=1 to fall back to monochrome block glyphs.
set -u

STATE="${TMPDIR:-/tmp}/.herdr_cpu_prev.$(id -u)"

# /proc/stat "cpu" line: $2=user $3=nice $4=system $5=idle $6=iowait ...
set -- $(awk '/^cpu /{t=0; for (i=2; i<=NF; i++) t+=$i; print t, $5; exit}' /proc/stat)
tot=${1:-0}
idle=${2:-0}

cpu=0
if [ -r "$STATE" ]; then
    set -- $(cat "$STATE" 2>/dev/null)
    pt=${1:-0}
    pi=${2:-0}
    dt=$((tot - pt))
    di=$((idle - pi))
    if [ "$dt" -gt 0 ]; then
        cpu=$(((dt - di) * 100 / dt))
        [ "$cpu" -lt 0 ] && cpu=0
        [ "$cpu" -gt 100 ] && cpu=100
    fi
fi
printf '%s %s\n' "$tot" "$idle" >"$STATE" 2>/dev/null || true

mem=$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{if (t>0) printf "%d", (t-a)*100/t; else printf "0"}' /proc/meminfo)

# Threshold indicator: <60 ok, 60-84 warn, >=85 hot
dot() {
    if [ "${PLAIN:-0}" = 1 ]; then
        if   [ "$1" -ge 85 ]; then printf '█'
        elif [ "$1" -ge 60 ]; then printf '▓'
        else                       printf '░'
        fi
    else
        if   [ "$1" -ge 85 ]; then printf '🔴'
        elif [ "$1" -ge 60 ]; then printf '🟡'
        else                       printf '🟢'
        fi
    fi
}

# Disk: free space on the filesystem holding $HOME; the dot follows its use%.
set -- $(df -Pk "$HOME" 2>/dev/null | awk 'NR==2{u=$5; sub("%","",u); print u, $4}')
disk_use=${1:-0}
disk_free=$(awk -v k="${2:-0}" 'BEGIN{g=k/1048576; if (g>=1024) printf "%.1fT", g/1024; else printf "%dG", g}')

printf '%s CPU %3d%%  %s RAM %3d%%  %s DISK %3d%% (%s free)\n' \
    "$(dot "$cpu")" "$cpu" "$(dot "$mem")" "$mem" "$(dot "$disk_use")" "$disk_use" "$disk_free"
