#!/bin/sh
#
# TP-Link TL-ER2260T
#
# lean 的 nss-dp 用 DTS 里的 label 给网卡命名（lan1..lan4 / 10g-1 / 10g-2），
# 但不同分支/驱动版本也可能给出 eth0..eth5。这里不写死名字，按实际枚举到的
# netdev 组装，保证至少能起来、能进 LuCI。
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
			lo|bond*|br-*|.*) continue ;;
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
