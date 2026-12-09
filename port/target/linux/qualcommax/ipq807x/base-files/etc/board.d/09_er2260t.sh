#!/bin/sh
#
# TP-Link TL-ER2260T: LAN = eth0..eth3 + eth5(SFP1), WAN = eth4(SFP2)
#
. /lib/functions/uci-defaults.sh

board_config_update

case "$(board_name)" in
tplink,tl-er2260t)
	ucidef_set_interfaces_lan_wan "eth0 eth1 eth2 eth3 eth5" "eth4"
	ucidef_set_led_netdev "wan" "WAN" "green:sfp2" "eth4"
	;; 
esac

board_config_flush

exit 0
