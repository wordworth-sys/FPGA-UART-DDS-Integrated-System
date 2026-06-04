module anjianxiaodou(
    input        sys_clk,     // 50MHz 系统时钟 (周期为 20ns)
    input        sys_rst_n,   // 复位信号，低电平有效
    input  [2:0] key_in,      // 3位按键输入，未按下时为高电平(1)，按下时为低电平(0)
    output [2:0] key_pulse    // 输出单周期高电平脉冲，表示按键有效触发
);

    // 50MHz时钟下，20ms需要计数 50,000,000 * 0.02 = 1,000,000 次
    localparam CNT_20MS_MAX = 20'd1_000_000;

    // ============================================================
    // 第一步：同步并异步打拍，消除亚稳态，同时用来检测变化
    // ============================================================
    reg [2:0] key_r0;
    reg [2:0] key_r1;

    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            key_r0 <= 3'b111;
            key_r1 <= 3'b111;
        end else begin
            key_r0 <= key_in;  // 第一拍：锁存输入
            key_r1 <= key_r0;  // 第二拍：再打一拍，用于前后状态对比
        end
    end

    // ============================================================
    // 第二步：20ms 计数器逻辑（按键状态只要有抖动或改变，计数器就清零重数）
    // ============================================================
    reg [19:0] cnt_20ms;

    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            cnt_20ms <= 20'd0;
        end 
        // 如果当前拍(key_r0)和上一拍(key_r1)不一样，说明按键正在抖动或者刚被按下
        else if (key_r0 != key_r1) begin
            cnt_20ms <= 20'd0; // 只要有风吹草动，计数器立刻无条件清零
        end 
        // 如果按键状态很稳定，计数器就老老实实往上加，直到数满 20ms 停止
        else if (cnt_20ms < CNT_20MS_MAX) begin
            cnt_20ms <= cnt_20ms + 1'b1;
        end
    end

    // ============================================================
    // 第三步：锁存稳定后的状态，并提取按下沿（下降沿）
    // ============================================================
    reg [2:0] key_stable;
    reg [2:0] key_stable_r;

    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            key_stable   <= 3'b111;
            key_stable_r <= 3'b111;
        end else begin
            // 当计数器刚好数满 20ms 的那一刹那，说明按键已经稳定了
            if (cnt_20ms == CNT_20MS_MAX - 1'b1) begin
                key_stable <= key_r1; // 记录下这个绝对稳定的状态
            end
            
            key_stable_r <= key_stable; // 将稳定状态打一拍，用来捕捉变化
        end
    end

    // 下降沿检测：当“上一次稳定状态”是 1（没按下），而“当前稳定状态”变成 0（按下了）
    // 说明按键被真实按下并完成消抖，输出一个周期的高电平脉冲
    assign key_pulse = ~key_stable & key_stable_r;

endmodule