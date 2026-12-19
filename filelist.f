# RTL modules: compile dependencies before the integrated top
rtl/aes128.sv
rtl/ghash.sv
rtl/aes_gcm_128_ext.sv
rtl/crc16.sv
rtl/uart_fsm.sv
rtl/secure_uart_top.sv
# Verification interface and independent reference math
dv/secure_uart_if.sv
dv/secure_uart_math_pkg.sv
dv/secure_uart_transaction.sv
dv/secure_uart_generator.sv
dv/secure_uart_reference_model.sv
dv/secure_uart_driver.sv
dv/secure_uart_monitor.sv
dv/secure_uart_channel.sv
dv/secure_uart_scoreboard.sv
dv/secure_uart_env.sv
dv/secure_uart_test.sv
dv/tb_top.sv
