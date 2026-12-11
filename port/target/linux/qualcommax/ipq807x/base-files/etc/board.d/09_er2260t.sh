#!/bin/sh
#
# TP-Link TL-ER2260T
#
. /lib/functions/uci-defaults.sh

board_config_update

case "$(board_name)" in
tplink,tl-er2260t)
	wan=""
	[ -e /sys/class/net/10g-1 ] && wan="10g-1"

	lan=""
	for d in /sys/class/net/*; do
		[ -e "$d" ] || continue
		n="${d##*/}"
		case "$n" in
			lan[0-9]*|10g-2) ;;
			*) continue ;;
		esac
		[ "$n" = "$wan" ] && continue
		lan="$lan $n"
	done
	lan="$(echo $lan)"

	if [ -n "$wan" ]; then
		ucidef_set_interfaces_lan_wan "$lan" "$wan"
	else
		ucidef_set_interface_lan "$lan"
	fi
	;;
esac

board_config_flush

exit 0
