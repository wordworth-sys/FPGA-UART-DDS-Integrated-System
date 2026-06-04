module vofa_justfloat_bridge (
    input            sys_clk,
    input            sys_rst_n,
    input            config_change,   // 换配置时强制打破状态机死锁
    
    // 来自 sys_mux
    input      [3:0] mode_sel,        // 判断是否需要包尾
    input      [7:0] mux_tx_data,
    input            mux_tx_vld,
    output           bridge_ready,
    
    // 连接到 uart_tx
    output reg [7:0] uart_tx_data,
    output reg       uart_tx_vld,
    input            uart_tx_ready
);

    // IEEE-754 浮点转换组合逻辑
    reg [31:0] float_data;
    always @(*) begin
        if (mux_tx_data == 8'd0) begin
            float_data = 32'h0000_0000;
        end else if (mux_tx_data[7]) begin
            float_data = {1'b0, 8'd134, mux_tx_data[6:0], 16'b0};
        end else if (mux_tx_data[6]) begin
            float_data = {1'b0, 8'd133, mux_tx_data[5:0], 17'b0};
        end else if (mux_tx_data[5]) begin
            float_data = {1'b0, 8'd132, mux_tx_data[4:0], 18'b0};
        end else if (mux_tx_data[4]) begin
            float_data = {1'b0, 8'd131, mux_tx_data[3:0], 19'b0};
        end else if (mux_tx_data[3]) begin
            float_data = {1'b0, 8'd130, mux_tx_data[2:0], 20'b0};
        end else if (mux_tx_data[2]) begin
            float_data = {1'b0, 8'd129, mux_tx_data[1:0], 21'b0};
        end else if (mux_tx_data[1]) begin
            float_data = {1'b0, 8'd128, mux_tx_data[0], 22'b0};
        end else begin
            float_data = {1'b0, 8'd127, 23'b0};
        end
    end

    // 状态机定义
    localparam IDLE       = 2'd0;
    localparam START_TX   = 2'd1;
    localparam WAIT_BUSY  = 2'd2;
    localparam WAIT_READY = 2'd3;

    reg [1:0] state;
    reg [7:0] send_buf [0:7]; 
    reg [3:0] byte_cnt;       
    
    // 动态决定有几个字节要发。回环(mode 0)只发1字节；波形(mode 1-3)发送8字节(4字节浮点+4字节帧尾)
    wire [3:0] max_bytes;
    assign max_bytes = (mode_sel == 4'd0) ? 4'd0 : 4'd7;

    assign bridge_ready = (state == IDLE);

    // 引入局部硬复位 (config_change)
    wire local_rst_n;
    assign local_rst_n = sys_rst_n && !config_change;

    always @(posedge sys_clk or negedge local_rst_n) begin
        if (!local_rst_n) begin
            state        <= IDLE;
            uart_tx_vld  <= 1'b0;
            uart_tx_data <= 8'd0;
            byte_cnt     <= 4'd0;
        end else begin
            case (state)
                IDLE: begin
                    uart_tx_vld <= 1'b0;
                    if (mux_tx_vld) begin
                        if (mode_sel == 4'd0) begin
                            // 回环模式：直接透传原生单字节数据
                            send_buf[0] <= mux_tx_data;
                        end else begin
                            // 波形数据模式：封装标准 JustFloat 8字节包
                            send_buf[0] <= float_data[7:0];
                            send_buf[1] <= float_data[15:8];
                            send_buf[2] <= float_data[23:16];
                            send_buf[3] <= float_data[31:24];
                            send_buf[4] <= 8'h00;
                            send_buf[5] <= 8'h00;
                            send_buf[6] <= 8'h80;
                            send_buf[7] <= 8'h7F;
                        end
                        byte_cnt    <= 4'd0;
                        state       <= START_TX;
                    end
                end

                START_TX: begin
                    if (uart_tx_ready) begin
                        uart_tx_data <= send_buf[byte_cnt];
                        uart_tx_vld  <= 1'b1;
                        state        <= WAIT_BUSY;
                    end
                end

                WAIT_BUSY: begin
                    uart_tx_vld <= 1'b0;
                    if (!uart_tx_ready) begin
                        state <= WAIT_READY;
                    end
                end

                WAIT_READY: begin
                    if (uart_tx_ready) begin
                        if (byte_cnt == max_bytes) begin 
                            state <= IDLE;
                        end else begin
                            byte_cnt <= byte_cnt + 1'b1;
                            state    <= START_TX; 
                        end
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule