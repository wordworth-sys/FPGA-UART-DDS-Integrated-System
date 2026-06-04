/*module sys_ctrl(
    input            sys_clk,
    input            sys_rst_n,
    input      [2:0] key_pulse,
    output     [3:0] mode_sel,    // 模式选择 (0:回环, 1:正弦)
    output     [3:0] baud_sel,    // 波特率选择 (0:9600, 1:19200, 2:57600, 3:115200)
    output     [2:0] parity_sel,  // 校验位选择 (0:无校验, 1:奇校验, 2:偶校验)
  
    output     [3:0] led_out,     // LED控制信号
    output reg       config_change, // 仅用于复位翻译桥梁状态机，不复位物理串口
    output reg       fifo_aclr      // 切换模式时清空 FIFO
);
    reg [3:0] mode_reg;
    reg [3:0] baud_reg;
    reg [2:0] parity_reg;

    // 模式切换：上限改为 4'd1（只在 0 和 1 之间循环）
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            mode_reg  <= 4'd0;
            fifo_aclr <= 1'b0;
        end else if (key_pulse[0]) begin
            fifo_aclr <= 1'b1;           // 触发 FIFO 清空
            if (mode_reg == 4'd1)        // 如果已经是正弦波，按下就回到回环
                mode_reg <= 4'd0;
            else
                mode_reg <= mode_reg + 1'b1;
        end else begin
            fifo_aclr <= 1'b0;
        end
    end
  
    // 波特率与校验位切换逻辑
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            baud_reg      <= 4'd0;
            parity_reg    <= 3'd0; 
            config_change <= 1'b0;
        end else if (key_pulse[1]) begin
            config_change <= 1'b1;       // 仅通知桥梁模块归位，不干扰物理串口
            if (baud_reg == 4'd3)
                baud_reg <= 4'd0;
            else
                baud_reg <= baud_reg + 1'b1;
        end else if (key_pulse[2]) begin
            config_change <= 1'b1;
            if (parity_reg == 3'd2)
                parity_reg <= 3'd0;
            else
                parity_reg <= parity_reg + 1'b1;
        end else begin
            config_change <= 1'b0;
        end
    end
	 
    // LED 显示状态机
    localparam STATE_MODE   = 2'b00;
    localparam STATE_BAUD   = 2'b01;
    localparam STATE_PARITY = 2'b10;
    localparam CNT_2S_MAX   = 27'd100_000_000;

    reg [1:0]  display_state;
    reg [27:0] cnt_2s;

    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            display_state <= STATE_MODE;
            cnt_2s        <= 27'd0;
        end else begin
            case(display_state)
                STATE_MODE: begin
                    cnt_2s <= 27'd0;
                    if (key_pulse[1])       
                        display_state <= STATE_BAUD;
                    else if (key_pulse[2])  
                        display_state <= STATE_PARITY;
                end
                STATE_BAUD: begin
                    if (key_pulse[1]) begin
                        cnt_2s <= 27'd0;
                    end else if (key_pulse[2]) begin
                        display_state <= STATE_PARITY;
                        cnt_2s        <= 27'd0;
                    end else if (cnt_2s < CNT_2S_MAX) begin
                        cnt_2s <= cnt_2s + 1'b1;
                    end else begin
                        display_state <= STATE_MODE;
                    end
                end
                STATE_PARITY: begin
                    if (key_pulse[2]) begin
                        cnt_2s <= 27'd0;
                    end else if (key_pulse[1]) begin
                        display_state <= STATE_BAUD;
                        cnt_2s        <= 27'd0;
                    end else if (cnt_2s < CNT_2S_MAX) begin
                        cnt_2s <= cnt_2s + 1'b1;
                    end else begin
                        display_state <= STATE_MODE;
                    end
                end
                default: display_state <= STATE_MODE;
            endcase
        end
    end

    reg [3:0] led_out_r;
    always @(*) begin
        case (display_state)
            STATE_MODE: begin
                case (mode_reg)
                    4'd0:    led_out_r = 4'b0000;
                    4'd1:    led_out_r = 4'b0001;
                    default: led_out_r = 4'b0000;
                endcase
            end
            STATE_BAUD:   led_out_r = {2'b11, baud_reg[1:0]};
            STATE_PARITY: led_out_r = {parity_reg[1:0], 2'b11};
            default:      led_out_r = 4'b0000;
        endcase
    end

    assign mode_sel   = mode_reg;
    assign baud_sel   = baud_reg;
    assign parity_sel = parity_reg;
    assign led_out    = led_out_r;

endmodule*/
module sys_ctrl(
    input            sys_clk,
    input            sys_rst_n,
    input      [2:0] key_pulse,
    output     [3:0] mode_sel,    // 模式选择 (0:回环, 1:正弦)
    output     [3:0] baud_sel,    // 波特率选择 (0:9600, 1:19200, 2:57600, 3:115200)
    output     [2:0] parity_sel,  // 校验位选择 (0:无校验, 1:奇校验, 2:偶校验)
  
    output     [3:0] led_out,     // LED控制信号
    output reg       config_change, // 仅用于复位翻译桥梁状态机，不复位物理串口
    output reg       fifo_aclr      // 切换模式时清空 FIFO
);
    reg [3:0] mode_reg;
    reg [3:0] baud_reg;
    reg [2:0] parity_reg;

    // 模式切换：上限改为 4'd1（只在 0 和 1 之间循环）
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            mode_reg  <= 4'd0;
            fifo_aclr <= 1'b0;
        end else if (key_pulse[0]) begin
            fifo_aclr <= 1'b1;           // 触发 FIFO 清空
            if (mode_reg == 4'd1)        // 如果已经是正弦波，按下就回到回环
                mode_reg <= 4'd0;
            else
                mode_reg <= mode_reg + 1'b1;
        end else begin
            fifo_aclr <= 1'b0;
        end
    end
  
    // 波特率与校验位切换逻辑
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            baud_reg      <= 4'd0;
            parity_reg    <= 3'd0; 
            config_change <= 1'b0;
        end else if (key_pulse[1]) begin
            config_change <= 1'b1;       // 仅通知桥梁模块归位，不干扰物理串口
            if (baud_reg == 4'd3)
                baud_reg <= 4'd0;
            else
                baud_reg <= baud_reg + 1'b1;
        end else if (key_pulse[2]) begin
            config_change <= 1'b1;
            if (parity_reg == 3'd2)
                parity_reg <= 3'd0;
            else
                parity_reg <= parity_reg + 1'b1;
        end else begin
            config_change <= 1'b0;
        end
    end
	 
    // LED 显示状态机
    localparam STATE_MODE   = 2'b00;
    localparam STATE_BAUD   = 2'b01;
    localparam STATE_PARITY = 2'b10;
    localparam CNT_2S_MAX   = 27'd100_000_000;

    reg [1:0]  display_state;
    reg [27:0] cnt_2s;

    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            display_state <= STATE_MODE;
            cnt_2s        <= 27'd0;
        end else begin
            case(display_state)
                STATE_MODE: begin
                    cnt_2s <= 27'd0;
                    if (key_pulse[1])       
                        display_state <= STATE_BAUD;
                    else if (key_pulse[2])  
                        display_state <= STATE_PARITY;
                end
                STATE_BAUD: begin
                    if (key_pulse[1]) begin
                        cnt_2s <= 27'd0;
                    end else if (key_pulse[2]) begin
                        display_state <= STATE_PARITY;
                        cnt_2s        <= 27'd0;
                    end else if (cnt_2s < CNT_2S_MAX) begin
                        cnt_2s <= cnt_2s + 1'b1;
                    end else begin
                        display_state <= STATE_MODE;
                    end
                end
                STATE_PARITY: begin
                    if (key_pulse[2]) begin
                        cnt_2s <= 27'd0;
                    end else if (key_pulse[1]) begin
                        display_state <= STATE_BAUD;
                        cnt_2s        <= 27'd0;
                    end else if (cnt_2s < CNT_2S_MAX) begin
                        cnt_2s <= cnt_2s + 1'b1;
                    end else begin
                        display_state <= STATE_MODE;
                    end
                end
                default: display_state <= STATE_MODE;
            endcase
        end
    end

    reg [3:0] led_out_r;
    always @(*) begin
        case (display_state)
            // 模式选择：低电平点亮（0亮，1灭）
            STATE_MODE: begin
                case (mode_reg)
                    4'd0:    led_out_r = 4'b1111; // 全灭
                    4'd1:    led_out_r = 4'b1110; // 仅最低位(LED[0])亮
                    default: led_out_r = 4'b1111;
                endcase
            end
            
            // 波特率模式：高2位常亮作菜单指示（设为 2'b00 开启），低2位随波特率取反（正向亮灭）
            STATE_BAUD:   led_out_r = {2'b00, ~baud_reg[1:0]};
            
            // 奇偶校验模式：低2位常亮作菜单指示（设为 2'b00 开启），高2位随校验位取反（正向亮灭）
            STATE_PARITY: led_out_r = {~parity_reg[1:0], 2'b00};
            
            default:      led_out_r = 4'b1111; // 默认全灭
        endcase
    end

    // 维持原样输出，不作全局改变
    assign mode_sel   = mode_reg;
    assign baud_sel   = baud_reg;
    assign parity_sel = parity_reg;
    assign led_out    = led_out_r;

endmodule