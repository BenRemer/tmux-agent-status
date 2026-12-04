#!/bin/sh
# Switch a client to the window with an unread bell that rang most recently
# (newest) or longest ago (oldest). Bound by agent-status.tmux to
# @agent-status-bell-jump-key.
# Usage: bell-jump.sh TMUX SOCKET CLIENT newest|oldest
set -eu

[ "$#" -eq 4 ] || { printf '%s\n' 'Usage: bell-jump.sh TMUX SOCKET CLIENT newest|oldest' >&2; exit 2; }
jump_bin=$1
jump_socket=$2
jump_client=$3
case "$4" in
    newest) jump_sort=rn ;;
    oldest) jump_sort=n ;;
    *) printf '%s\n' 'bell-jump.sh: order must be newest or oldest' >&2; exit 2 ;;
esac
jump_tmux() { "$jump_bin" -u -S "$jump_socket" "$@"; }

jump_current=$(jump_tmux display-message -p -c "$jump_client" '#{session_id} #{window_id}')
jump_session=${jump_current% *}
jump_window=${jump_current#* }

# Each link of a window has its own bell flag. The alert-bell hook numbers
# bells in the order they ring; a bell from before the plugin loaded counts
# as the oldest. Prefer a link in the client's own session.
jump_target=$(jump_tmux list-windows -a -F \
    "#{?#{E:@agent-status-window-bell},#{?@agent-status-internal-bell-order,#{@agent-status-internal-bell-order},0} #{?#{==:#{session_id},$jump_session},1,0} #{session_id}:#{window_id},}" |
    while read -r jump_order jump_here jump_link; do
        [ -n "$jump_link" ] || continue
        # The window the client is showing has nothing left to read.
        [ "${jump_link#*:}" != "$jump_window" ] || continue
        printf '%s %s %s\n' "$jump_order" "$jump_here" "$jump_link"
    done | sort "-k1,1$jump_sort" -k2,2rn | sed -n '1s/^[^ ]* [^ ]* //p')

if [ -z "$jump_target" ]; then
    jump_tmux display-message -c "$jump_client" 'No unread agent bells'
else
    # A target with ':' switches session and window together.
    jump_tmux switch-client -c "$jump_client" -t "$jump_target"
fi
