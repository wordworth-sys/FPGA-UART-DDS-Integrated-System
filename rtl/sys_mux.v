module sys_mux (
    input             sys_clk,
    input             sys_rst_n,
    input      [3:0]  mode_sel,       
    input             fifo_aclr,      // 保持该接口不变
    
    // DDS 接口
    input      [7:0]  dds_wave_data,  
    input             dds_wave_vld,   
 
    // 串口接收端接口
    input      [7:0]  rx_data,
    input             rx_vld,

    // 连接到桥梁模块的接口
    input             tx_ready,      
    output     [7:0]  tx_data,   
    output            tx_vld         
);

    wire [7:0] fifo_din;
    wire       fifo_wren;
    wire [7:0] fifo_rdata;
    wire       fifo_empty;
    reg        fifo_rden;

    // 动态分流 FIFO 输入源
    assign fifo_din  = (mode_sel == 4'd0) ? rx_data : dds_wave_data;
    assign fifo_wren = (mode_sel == 4'd0) ? rx_vld  : dds_wave_vld;

    // 实例化 FIFO IP 核心
    /*fifo_core fifo_core_inst (
        .clock ( sys_clk    ),
        .data  ( fifo_din   ), 
        .rdreq ( fifo_rden  ),
        .wrreq ( fifo_wren  ),
        .empty ( fifo_empty ),
        .full  (),
        .q     ( fifo_rdata )
    );*/
    scfifo_256x8 fifo_core (
  .clk(sys_clk),      // input wire clk
  .srst(fifo_aclr),    // input wire srst
  .din(fifo_din),      // input wire [7 : 0] din
  .wr_en(fifo_wren),  // input wire wr_en
  .rd_en(fifo_rden),  // input wire rd_en
  .dout(fifo_rdata),    // output wire [7 : 0] dout
  .full(),    // output wire full
  .empty(fifo_empty)  // output wire empty
);

    // ==========================================
    // ⭐ 核心修复：带状态锁的严格握手逻辑，防止漏读丢包
    // ==========================================
    reg wait_bridge;
    
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            fifo_rden   <= 1'b0;
            wait_bridge <= 1'b0;
        end else begin
            // 当FIFO有数据、桥梁空闲，且没有被锁定时，发起一次读请求
            if (!fifo_empty && tx_ready && !wait_bridge) begin
                fifo_rden   <= 1'b1;
                wait_bridge <= 1'b1;  // 立刻锁死，防止连续多读
            end else begin
                fifo_rden   <= 1'b0;  // 读使能只维持 1 拍
                // 必须等到桥梁确实变忙了 (!tx_ready)，才解除锁定
                if (!tx_ready) begin
                    wait_bridge <= 1'b0;
                end
            end
        end
    end

    // 读使能信号打一拍以对齐 FIFO 的延迟输出
    reg fifo_rden_r;
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n)
            fifo_rden_r <= 1'b0;
        else
            fifo_rden_r <= fifo_rden;
    end

    assign tx_data = fifo_rdata;
    assign tx_vld  = fifo_rden_r;

endmodule