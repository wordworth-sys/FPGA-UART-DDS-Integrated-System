/*************************************
UART串口回环
description	：	UART串口
1、完成串口回环
2、波特率可选
3、校验位可选
***************************************/

module uart(
    input sys_clk, 
    input sys_rst_n, 
    input [3:0] baud_sel,      // 来自系统控制模块的波特率选择
    input [2:0] parity_sel,    // 来自系统控制模块的校验位选择
    input uart_rxd, 
    output uart_txd,
	 
	  // 接收端用户接口 (输出给外部 sys_mux 中转站)
    output[7:0] rx_data,      // rx_rx 接收到的 8 位并行数据
    output rx_vld,       // 接收数据有效指示脉冲 (1个时钟周期高电平)

    // 发送端用户接口 (输入来自外部 sys_mux 中转站)
    input[7:0] tx_data,      // 准备通过 tx 发送的 8 位数据
    input tx_vld,// 启动发送的使能脉冲 (1个时钟周期高电平)
output tx_ready // 发送器空闲指示信号（高电平代表准备好发送下一个字节）
);

wire [7:0] rx_dout;
wire rx_dout_vld;

////////////////////////////////////////
	  uart_rx #(
        .CLOCK_FRQ(50_000_000), // 系统时钟 50MHz
        .DATA_LENTH(8)          // 数据长度固定为 8bit
    )   inst_uart_rx (
        .sys_clk(sys_clk), 
        .sys_rst_n(sys_rst_n), 
        .baud_sel(baud_sel),
        .parity_sel(parity_sel),
        .uart_rxd(uart_rxd), 
        .rx_dout(rx_data), //接收数据直接引出到本模块的输出端口
        .rx_dout_vld(rx_vld)//接收有效标志直接引出到本模块的输出端口
    );
	 
////////////////////////////////////////
	
	  uart_tx #(
        .CLOCK_FRQ(50_000_000), // 系统时钟 50MHz
        .DATA_LENTH(8)          // 数据长度固定为 8bit
    ) inst_uart_tx (
        .sys_clk(sys_clk), 
        .sys_rst_n(sys_rst_n), 
        .baud_sel(baud_sel),
        .parity_sel(parity_sel),
        .tx_din(tx_data), //发送数据sys＿ｍｕｘ中转
        .tx_din_vld(tx_vld), 
        .uart_txd(uart_txd), 
        .ready(tx_ready)
		  );

endmodule 