#!/bin/bash

rm -f target/linux/mediatek/patches-6.6/9996-ext-hnat.patch
rm -f target/linux/mediatek/patches-6.6/9998-dsa.patch
rm -f target/linux/mediatek/patches-6.6/99999-hnat-extdevice-fix-fdberr.patch

# 补回 mtkhnat.ko 依赖的 ppd_dev 变量定义与导出
cat << 'EOF' > target/linux/mediatek/patches-6.6/9998-fix-ppd-dev.patch
--- a/drivers/net/ethernet/mediatek/mtk_eth_soc.c
+++ b/drivers/net/ethernet/mediatek/mtk_eth_soc.c
@@ -50,6 +50,9 @@
 static int mtk_msg_level = -1;
 module_param_named(msg_level, mtk_msg_level, int, 0);
 MODULE_PARM_DESC(msg_level, "Message level (-1=defaults,0=errors,...,16=all)");
+
+struct net_device *ppd_dev;
+EXPORT_SYMBOL(ppd_dev);
 
 static const struct mtk_reg_map mtk_reg_map = {
 	.tx_irq_mask		= 0x1a14,
EOF

# ================= 1. 添加第三方插件源 =================


# ================= 2. 注入 FUR-602 114M 大分区设备树 (DTS) =================
DTS_DIR="target/linux/mediatek/dts"
mkdir -p ${DTS_DIR}

cat << 'EOF' > ${DTS_DIR}/mt7981b-honor-fur-602-114m.dts
/dts-v1/;
#include "mt7981.dtsi"

/ {
	model = "Honor FUR-602 (114M)";
	compatible = "honor,fur-602-114m", "mediatek,mt7981";

	aliases {
		serial0 = &uart0;
		led-boot = &led_sys_green;
		led-failsafe = &led_sys_red;
		led-running = &led_sys_green;
		led-upgrade = &led_sys_red;
	};

	chosen {
		stdout-path = "serial0:115200n8";
		bootargs = "console=ttyS0,115200n1 loglevel=8 earlycon=uart8250,mmio32,0x11002000";
	};

	memory@40000000 {
		reg = <0 0x40000000 0 0x20000000>;
	};

	gpio-keys {
		compatible = "gpio-keys";

		reset {
			label = "reset";
			linux,code = <KEY_RESTART>;
			gpios = <&pio 1 GPIO_ACTIVE_LOW>;
		};

		wps {
			label = "wps";
			linux,code = <KEY_WPS_BUTTON>;
			gpios = <&pio 0 GPIO_ACTIVE_LOW>;
		};
	};

	gpio-leds {
		compatible = "gpio-leds";

		led_sys_green: sys_green {
			label = "green:status";
			gpios = <&pio 8 GPIO_ACTIVE_LOW>;
		};

		led_sys_red: sys_red {
			label = "red:status";
			gpios = <&pio 13 GPIO_ACTIVE_LOW>;
		};
	};
};

&uart0 {
	status = "okay";
};

&watchdog {
	status = "okay";
};

&eth {
	status = "okay";

	gmac0: mac@0 {
		compatible = "mediatek,eth-mac";
		reg = <0>;
		phy-mode = "2500base-x";

		fixed-link {
			speed = <2500>;
			full-duplex;
			pause;
		};
	};

	mdio: mdio-bus {
		#address-cells = <1>;
		#size-cells = <0>;
	};
};

&mdio {
	switch@1f {
		compatible = "mediatek,mt7531";
		reg = <31>;
		reset-gpios = <&pio 39 GPIO_ACTIVE_HIGH>;
		interrupt-controller;
		#interrupt-cells = <1>;
		interrupt-parent = <&pio>;
		interrupts = <38 IRQ_TYPE_LEVEL_HIGH>;

		ports {
			#address-cells = <1>;
			#size-cells = <0>;

			port@0 {
				reg = <0>;
				label = "wan";
			};

			port@1 {
				reg = <1>;
				label = "lan1";
			};

			port@2 {
				reg = <2>;
				label = "lan2";
			};

			port@3 {
				reg = <3>;
				label = "lan3";
			};

			port@6 {
				reg = <6>;
				label = "cpu";
				ethernet = <&gmac0>;
				phy-mode = "2500base-x";

				fixed-link {
					speed = <2500>;
					full-duplex;
					pause;
				};
			};
		};
	};
};

&spi0 {
	pinctrl-names = "default";
	pinctrl-0 = <&spi0_flash_pins>;
	status = "okay";

	spi_nand: flash@0 {
		compatible = "spi-nand";
		reg = <0>;
		spi-max-frequency = <52000000>;
		spi-tx-bus-width = <4>;
		spi-rx-bus-width = <4>;
		mediatek,nmbm;
		mediatek,bmt-max-ratio = <1>;
		mediatek,bmt-max-reserved-blocks = <64>;

		partitions {
			compatible = "fixed-partitions";
			#address-cells = <1>;
			#size-cells = <1>;

			partition@0 {
				label = "BL2";
				reg = <0x00000 0x0100000>;
				read-only;
			};

			partition@100000 {
				label = "u-boot-env";
				reg = <0x0100000 0x0080000>;
			};

			factory: partition@180000 {
				label = "Factory";
				reg = <0x180000 0x0200000>;
				read-only;
			};

			partition@380000 {
				label = "FIP";
				reg = <0x380000 0x0200000>;
			};

			partition@580000 {
				label = "ubi";
				reg = <0x580000 0x7200000>;
			};
		};
	};
};

&pio {
	spi0_flash_pins: spi0-pins {
		mux {
			function = "spi";
			groups = "spi0", "spi0_wp_hold";
		};

		conf-pu {
			pins = "SPI0_CS", "SPI0_HOLD", "SPI0_WP";
			drive-strength = <MTK_DRIVE_8mA>;
			bias-pull-up = <MTK_PUPD_SET_R1R0_11>;
		};

		conf-pd {
			pins = "SPI0_CLK", "SPI0_MOSI", "SPI0_MISO";
			drive-strength = <MTK_DRIVE_8mA>;
			bias-pull-down = <MTK_PUPD_SET_R1R0_11>;
		};
	};
};

&wifi {
	status = "okay";
	mediatek,mtd-eeprom = <&factory 0x0>;
};
EOF

# 自动修正 DTS 头文件引用（兼容 mt7981.dtsi 与 mt7981b.dtsi）
if [ -f "${DTS_DIR}/mt7981b.dtsi" ]; then
  sed -i 's/#include "mt7981.dtsi"/#include "mt7981b.dtsi"/g' ${DTS_DIR}/mt7981b-honor-fur-602-114m.dts
fi

# ================= 3. 注册机型到编译菜单 (filogic.mk) =================
MK_FILE="target/linux/mediatek/image/filogic.mk"
if ! grep -q "honor_fur-602-114m" "$MK_FILE"; then
cat << 'EOF' >> "$MK_FILE"

define Device/honor_fur-602-114m
  DEVICE_VENDOR := Honor
  DEVICE_MODEL := FUR-602 (114M)
  DEVICE_DTS := mt7981b-honor-fur-602-114m
  DEVICE_DTS_DIR := ../dts
  SUPPORTED_DEVICES := honor,fur-602-114m honor,fur-602
  UBINIZE_OPTS := -E 5
  BLOCKSIZE := 128k
  PAGESIZE := 2048
  IMAGE_SIZE := 116736k
  KERNEL_IN_UBI := 1
  IMAGES += factory.bin
  IMAGE/factory.bin := append-ubi | check-size $$$$(IMAGE_SIZE)
  IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata
  DEVICE_PACKAGES := kmod-mt_wifi luci-app-mtwifi kmod-mediatek_hnat mtk-smp
endef
TARGET_DEVICES += honor_fur-602-114m
EOF
fi

# ================= 4. 适配网络接口 =================
NET_FILE="target/linux/mediatek/filogic/base-files/etc/board.d/02_network"
if [ -f "$NET_FILE" ] && ! grep -q "honor,fur-602-114m" "$NET_FILE"; then
  sed -i 's/\*360,t7\*)/\*360,t7\*|\*honor,fur-602-114m\*)/g' "$NET_FILE"
fi
