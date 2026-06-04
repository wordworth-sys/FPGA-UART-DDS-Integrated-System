/*************************************
UART串口回环
description	：	UART串口接收模块
1、完成串口回环
2、波特率可选
3、校验位可选
***************************************/
/***********************端口定义**********************/
module uart_rx	#(parameter	CLOCK_FRQ	=	50_000_000,	//时钟频率
									
									DATA_LENTH	=	8			//数据长度
									
			
									)
			(
    input sys_clk, 
    input sys_rst_n, 
    input [3:0] baud_sel,      // 动态波特率选择
    input [2:0] parity_sel,    // 动态校验位选择
    input uart_rxd, 
    output reg [7:0] rx_dout, 
    output rx_dout_vld
);
	
/***********************参数定义**********************/
	
	
	
	parameter	IDLE		=	3'd0,			//空闲位		
					START		=	3'd1,			//起始位
					DATA		=	3'd2,			//数据位
					CHECK		=	3'd3,			//校验位
					STOP		=	3'd4;			//停止位
				
////////////动态参数波特率选择///////////////
reg	[13:0]	baud_max;			//50MHz下，9600波特率对应最大值为5208，14位足够
always @(*) begin
case(baud_sel)
4'd0:    baud_max = CLOCK_FRQ / 9600;   // 5208
4'd1:    baud_max = CLOCK_FRQ / 19200;  // 2604
4'd2:    baud_max = CLOCK_FRQ / 57600;  // 868
4'd3:    baud_max = CLOCK_FRQ / 115200; // 434
default: baud_max = CLOCK_FRQ / 115200;
endcase
end
	
wire checkbit_select; // 0:无需校验, 1:需要校验
wire check_type;      // 0:偶校验, 1:奇校验
assign checkbit_select = (parity_sel == 3'd1 || parity_sel == 3'd2);
assign check_type = (parity_sel == 3'd1);


/***********************内部信号定义**********************/
reg  [13:0] cnt_baud;	//波特率计数器		
wire        add_cnt_baud;
wire        end_cnt_baud;
	 
	reg	[2:0]		cnt_bit;				//比特计数器，计数数据位8位
	wire				add_cnt_bit;
	wire				end_cnt_bit;
	
	reg	[2:0]		state_c, state_n;	
	
//状态转移条件
	wire				idle2start;
	wire				start2data;
	wire				data2check;
	wire				data2stop;
	wire				check2stop;
	wire				stop2idle;
	
/***********************检测下降沿**********************/
//打拍，锁沿
	reg	uart_rxd1;
	reg	uart_rxd2;
	wire	uart_rxd_nedge;	//下降沿
	
	always @ (posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				begin
					uart_rxd1 <= 1;
					uart_rxd2 <= 1;
				end
			else
				begin
					uart_rxd1 <= uart_rxd;
					uart_rxd2 <= uart_rxd1;
				end
		end
	
	assign	uart_rxd_nedge	=	~uart_rxd1 & uart_rxd2;
	
/***********************状态机**********************/
//状态机第一段，时序逻辑描述状态转移
	always @(posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				state_c <= IDLE;
			else
				state_c <= state_n;
		end
		
//状态机第二段，组合逻辑描述状态转移逻辑
	always @ (*)
		begin
			case(state_c)
				IDLE	:	begin
								if(idle2start)
									state_n <= START;
								else
									state_n <= state_c;
							end
				
				START	:	begin
								if(start2data)
									state_n <= DATA;
								else
									state_n <= state_c;
							end
				
				DATA	:	begin
								if(data2check)
									state_n <= CHECK;
								else
									if(data2stop)
										state_n <= STOP;
									else
										state_n <= state_c;
							end
				
				CHECK	:	begin
								if(check2stop)
									state_n <= STOP;
								else
									state_n <= state_c;
							end
				
				STOP	:	begin
								if(stop2idle)
									state_n <= IDLE;
								else
									state_n <= state_c;
							end
				default	:	state_n <= IDLE;
			endcase
		end
/*            IDLE  : state_n = idle2start ? START : state_c;
            START : state_n = start2data ? DATA  : state_c;
            DATA  : begin
                        if(data2check)      state_n = CHECK;
                        else if(data2stop) state_n = STOP;
                        else                state_n = state_c;
                    end
            CHECK : state_n = check2stop ? STOP : state_c;
            STOP  : state_n = stop2idle  ? IDLE : state_c;*/
	
    assign idle2start = (state_c == IDLE)  && uart_rxd_nedge;
    assign start2data = (state_c == START) && end_cnt_baud;
    // 使用动态解析出的 checkbit_select 变量控制状态跳转
    assign data2check = (state_c == DATA)  && end_cnt_bit && checkbit_select;
    assign data2stop  = (state_c == DATA)  && end_cnt_bit && ~checkbit_select;
    assign check2stop = (state_c == CHECK) && end_cnt_baud;
    assign stop2idle  = (state_c == STOP)  && end_cnt_baud;	
	
/***********************计数器**********************/	
//cnt_baud
	always @ (posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				cnt_baud <= 0;
			else
				if(add_cnt_baud)
					if(end_cnt_baud)
						cnt_baud <= 0;
					else
						cnt_baud <= cnt_baud + 1;
				else
					cnt_baud <= cnt_baud;
		end
	
	assign	add_cnt_baud	=	state_c != IDLE;
	// 动态使用 baud_max 决定计数器终点
	assign	end_cnt_baud	=	add_cnt_baud && cnt_baud == ((state_c == STOP)?	((baud_max >> 2)+(baud_max >> 1)) :	(baud_max - 1));
	
//cnt_bit
	always @ (posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				cnt_bit <= 0;
			else if(add_cnt_bit)begin
					if(end_cnt_bit)
						cnt_bit <= 0;
					else	
						cnt_bit <= cnt_bit + 1;
						end
				else
					cnt_bit <= cnt_bit;
		end
	
	assign	add_cnt_bit	=	state_c == DATA && end_cnt_baud;
	assign	end_cnt_bit	=	add_cnt_bit && cnt_bit == DATA_LENTH - 1;
	
/***********************输出**********************/
//rx_dout
	always @ (posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				begin
					rx_dout <= 8'b0;
				end
			else if(state_c == DATA && cnt_baud == (baud_max>>1) )
				//	rx_dout <= {uart_rxd2, rx_dout[7:1]};
					rx_dout[cnt_bit] <= uart_rxd2;
				else
					rx_dout <= rx_dout;
		end
	
	assign	rx_dout_vld	=	stop2idle;
	
endmodule 