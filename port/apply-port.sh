#!/bin/sh
#
# Apply the TP-Link TL-ER2260T device port into an OpenWrt/lean qualcommax tree.
#
# Usage: ./apply-port.sh <openwrt-source-tree>
#
set -e

TREE="${1:-.}"
PORT_DIR="$(cd "$(dirname "$0")" && pwd)"

if [ ! -d "$TREE/target/linux/qualcommax" ]; then
	echo "[port] ERROR: $TREE has no target/linux/qualcommax" >&2
	exit 1
fi

echo "[port] applying into $TREE"

# 1. board DTS -> kernel dts dir (OpenWrt overlays target files/ into the kernel tree)
DTS_SRC="$PORT_DIR/target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq8070-tl-er2260t.dts"
DTS_DST="$TREE/target/linux/qualcommax/files/arch/arm64/boot/dts/qcom"
mkdir -p "$DTS_DST"
cp "$DTS_SRC" "$DTS_DST/"
echo "[port] dts -> $DTS_DST/ipq8070-tl-er2260t.dts"

# 1b. also drop a copy into dts/ if the tree keeps board DTS there
DTS_DIR_SRC="$TREE/target/linux/qualcommax/dts"
if [ -d "$DTS_DIR_SRC" ]; then
	cp "$DTS_SRC" "$DTS_DIR_SRC/"
	echo "[port] dts -> $DTS_DIR_SRC/ipq8070-tl-er2260t.dts"
fi

# 2. board.d helper (runs after 02_network, so it does not patch that file)
BD_SRC="$PORT_DIR/target/linux/qualcommax/ipq807x/base-files/etc/board.d/09_er2260t.sh"
BD_DST="$TREE/target/linux/qualcommax/ipq807x/base-files/etc/board.d"
if [ -d "$BD_DST" ]; then
	cp "$BD_SRC" "$BD_DST/"
	chmod 755 "$BD_DST/09_er2260t.sh"
	echo "[port] board.d -> $BD_DST/09_er2260t.sh"
else
	echo "[port] WARN: $BD_DST not found, network defaults will be wrong"
fi

# 3. device profile in image/ipq807x.mk (idempotent)
MK="$TREE/target/linux/qualcommax/image/ipq807x.mk"
if [ ! -f "$MK" ]; then
	echo "[port] ERROR: $MK not found" >&2
	exit 1
fi
if grep -q 'Device/tplink_tl-er2260t' "$MK"; then
	echo "[port] device profile already present"
else
	printf '\n' >> "$MK"
	cat "$PORT_DIR/device-block.mk" >> "$MK"
	echo "[port] device profile appended to ipq807x.mk"
fi

# 3.5 kernel pstore/ramoops: capture the panic that kills the first ~50 boots
KC="$TREE/target/linux/qualcommax/config-6.12"
if [ -f "$KC" ]; then
	if ! grep -q '^CONFIG_PSTORE=y' "$KC"; then
		cat >> "$KC" <<'PSTORE_EOF'
CONFIG_PSTORE=y
CONFIG_PSTORE_RAM=y
CONFIG_PSTORE_CONSOLE=y
CONFIG_PSTORE_PMSG=y
PSTORE_EOF
	fi
	echo "[port] pstore/ramoops enabled in config-6.12"
else
	echo "[port] WARN: $KC not found, pstore NOT enabled" >&2
fi

# 3.6 qca-nss-dp EDMA 硬化补丁
#     (a) txcmpl->buffer_addr 未做上界检查就索引 tx_skb_store[128]（OOB 读）
#     (b) rx 的 store_index 虽有上界检查，但取出的 skb 指针未验合法性
#     (c) rx 描述符 buffer_addr 为 0 时直接 phys_to_virt(0)
#     实测崩溃：7.08s，edma_napi+0x29c，ldr x3,[x2,#0x110]，x2=报文内容
NP="$TREE/package/qca/qca-nss-dp"
if [ -d "$NP/patches" ]; then
	cp "$PORT_DIR/patches/0920-edma-hardening.patch" "$NP/patches/" || exit 1
	echo "[port] edma hardening patch installed"
else
	echo "[port] WARN: $NP/patches not found" >&2
fi
# 4. sanity check
grep -q 'TARGET_DEVICES += tplink_tl-er2260t' "$MK" || { echo "[port] ERROR: device not registered" >&2; exit 1; }
echo "[port] OK"

# 5. pin kernel to 6.12 LTS (lean KERNEL_TESTING): the NSS userland packages
#    (qca-mcs / qca-nss-clients qdisc / qca-nss-crypto) still use pre-6.14 timer
#    APIs (from_timer / del_timer / try_to_del_timer_sync) that 6.18 has removed.
QM="$TREE/target/linux/qualcommax/Makefile"
if [ ! -f "$QM" ]; then
	echo "[port] ERROR: $QM not found" >&2
	exit 1
fi
KV="${KVER:-6.12}"
echo "[port] requested kernel version: $KV"
sed -i "s/^KERNEL_PATCHVER:=.*/KERNEL_PATCHVER:=$KV/" "$QM"
grep -q "^KERNEL_PATCHVER:=$KV" "$QM" || { echo "[port] ERROR: kernel pin failed ($KV)" >&2; exit 1; }
echo "[port] kernel pinned to $KV"
grep -n '^KERNEL_PATCHVER' "$QM" || true
