define Device/tplink_tl-er2260t
	$(call Device/FitImage)
	$(call Device/UbiFit)
	DEVICE_VENDOR := TPLINK
	DEVICE_MODEL := TL-ER2260T
	DEVICE_DTS := ipq8070-tl-er2260t
	DEVICE_DTS_CONFIG := config@hk07
	SUPPORTED_DEVICES += tplink,tl-er2260t
	SOC := ipq8070
	BLOCKSIZE := 128k
	PAGESIZE := 2048
	BOARD_NAME := tplink,tl-er2260t
	DEVICE_PACKAGES += -kmod-ath11k-ahb -wpad-openssl kmod-i2c-gpio kmod-sfp
endef
TARGET_DEVICES += tplink_tl-er2260t
