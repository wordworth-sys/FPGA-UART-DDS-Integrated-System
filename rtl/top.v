module top (
    input            sys_clk,      
    input            sys_rst_n,    
    input      [2:0] key_in,      
    input            uart_rxd,    
    output           uart_txd,    
    output     [3:0] led_out      
);

    wire [2:0] key_pulse;
    wire [3:0] mode_sel;
    wire [3:0] baud_sel;
    wire [2:0] parity_sel; 
    
    wire [7:0] dds_wave_data;
    wire       dds_wave_vld;
    wire [7:0] rx_data;
    wire       rx_vld;
    
    wire [7:0] mux_to_bridge_data;
    wire       mux_to_bridge_vld;
    wire       bridge_ready;
    
    wire [7:0] bridge_tx_data;
    wire       bridge_tx_vld;
    wire       uart_tx_ready;
    
    wire       config_change; 
    wire       fifo_aclr;     

    // 1. 按键消抖
    anjianxiaodou inst_anjianxiaodou (
        .sys_clk(sys_clk), .sys_rst_n(sys_rst_n), .key_in(key_in), .key_pulse(key_pulse)
    );

    // 2. 系统主控
    sys_ctrl inst_sys_ctrl (
        .sys_clk(sys_clk), 
		  .sys_rst_n(sys_rst_n), 
		  .key_pulse(key_pulse),
        .mode_sel(mode_sel), 
		  .baud_sel(baud_sel), 
		  .parity_sel(parity_sel), 
		  .led_out(led_out),
        .config_change(config_change),
        .fifo_aclr(fifo_aclr)
    );

    // 3. DDS发生器
    dds_generator inst_dds_generator (
        .sys_clk(sys_clk), 
        .sys_rst_n(sys_rst_n), 
        .mode_sel(mode_sel),
        .baud_sel(baud_sel), 
        .wave_out(dds_wave_data),
        .wave_vld(dds_wave_vld)
    );

    // 4. 波形流控中转站
    sys_mux inst_sys_mux (
        .sys_clk       ( sys_clk           ),
        .sys_rst_n     ( sys_rst_n         ),
        .mode_sel      ( mode_sel          ),
        .fifo_aclr     ( fifo_aclr         ),
        .dds_wave_data ( dds_wave_data     ),
        .dds_wave_vld  ( dds_wave_vld      ),
        .rx_data       ( rx_data           ), 
        .rx_vld        ( rx_vld            ), 
        .tx_ready      ( bridge_ready      ), 
        .tx_data       ( mux_to_bridge_data), 
        .tx_vld        ( mux_to_bridge_vld )  
    );

    // 5. JustFloat 协议翻译桥梁
    vofa_justfloat_bridge inst_vofa_bridge (
        .sys_clk       ( sys_clk           ),
        .sys_rst_n     ( sys_rst_n         ),
        .config_change ( config_change     ), // 换配置时强制打破状态机挂死
        .mode_sel      ( mode_sel          ), 
        .mux_tx_data   ( mux_to_bridge_data), 
        .mux_tx_vld    ( mux_to_bridge_vld ), 
        .bridge_ready  ( bridge_ready      ),
        .uart_tx_data  ( bridge_tx_data    ), 
        .uart_tx_vld   ( bridge_tx_vld     ), 
        .uart_tx_ready ( uart_tx_ready     )  
    );

    // 6. UART 串口物理驱动 (⭐核心修改：sys_rst_n 恢复纯净，彻底切断物理硬复位引发的突变误触发)
    uart inst_uart (
        .sys_clk       ( sys_clk       ),
        .sys_rst_n     ( sys_rst_n     ), // 移除 !config_change 造成的物理断电抖动
        .baud_sel      ( baud_sel      ),
        .parity_sel    ( parity_sel    ),
        .uart_rxd      ( uart_rxd      ),
        .uart_txd      ( uart_txd      ),
        .rx_data       ( rx_data       ),
        .rx_vld        ( rx_vld        ),
        .tx_data       ( bridge_tx_data), 
        .tx_vld        ( bridge_tx_vld ), 
        .tx_ready      ( uart_tx_ready )  
    );

endmodule