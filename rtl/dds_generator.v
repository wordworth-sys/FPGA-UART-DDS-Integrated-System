module dds_generator (
    input            sys_clk,     
    input            sys_rst_n,   
    input      [3:0] mode_sel,    // 模式选择 (0:回环, 1:正弦波)
    input      [3:0] baud_sel,    // 波特率动态控速
    output reg [7:0] wave_out,    // 输出波形数据
    output           wave_vld     // 波形有效指示
);
  
    // 1. 根据波特率动态调节采样率（流控，维持原样）
    reg [25:0] cnt_sample_max;
    always @(*) begin
        case(baud_sel)
            4'd0:    cnt_sample_max = 26'd1_200_000;
            4'd1:    cnt_sample_max = 26'd600_000;
            4'd2:    cnt_sample_max = 26'd200_000;
            4'd3:    cnt_sample_max = 26'd100_000;
            default: cnt_sample_max = 26'd100_000;
        endcase
    end

    reg [25:0] sample_cnt;
    wire       sample_pulse;
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n)
            sample_cnt <= 26'd0;
        else if (sample_cnt >= cnt_sample_max - 1'b1) 
            sample_cnt <= 26'd0;
        else
            sample_cnt <= sample_cnt + 1'b1;
    end

    assign sample_pulse = (sample_cnt >= cnt_sample_max - 1'b1);
    assign wave_vld     = sample_pulse;

    // 2. DDS 累加器逻辑（维持原样）
    reg [31:0] phase_acc;
    localparam F_WORD = 32'd42949673; // 5Hz 正弦波
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n)
            phase_acc <= 32'd0;
        else if (sample_pulse) 
            phase_acc <= phase_acc + F_WORD;
    end

    wire [7:0] rom_addr;
    assign rom_addr = phase_acc[31:24];

    // 3. 正弦波 ROM 核心实例化
    wire [7:0] sine_wave_data;
    /*rom_core rom_core_inst (
        .address ( rom_addr ),
        .clock   ( sys_clk  ),
        .q       ( sine_wave_data )
    );*/

   rom_256x8 rom_core (
  .clka(sys_clk),    // input wire clka
  .addra(rom_addr),  // input wire [7 : 0] addra
  .douta(sine_wave_data)  // output wire [7 : 0] douta
);

    
    // 如果 mode_sel 等于 1，说明切到了正弦波模式，直接输出 ROM 数据；
    // 如果是 0（回环模式），DDS不需要输出，输出给中转站的数据直接清0。
    always @(*) begin
        wave_out = (mode_sel == 4'd1) ? sine_wave_data : 8'd0;
    end

endmodule