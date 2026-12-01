set_property -dict { PACKAGE_PIN C4  IOSTANDARD LVCMOS33 } [get_ports { RxD }];   # UART_TXD_IN
set_property -dict { PACKAGE_PIN D4  IOSTANDARD LVCMOS33 } [get_ports { TxD }];   # UART_RXD_OUT
set_property -dict { PACKAGE_PIN H17 IOSTANDARD LVCMOS33 } [get_ports { LED0 }];  # LD0
set_property CFGBVS VCCO [current_design];
set_property CONFIG_VOLTAGE 3.3 [current_design];
