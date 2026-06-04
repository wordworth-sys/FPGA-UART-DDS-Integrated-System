/*************************************
UART串口回环
description	：	UART串口发送模块
1、完成串口回环
2、波特率可选
3、校验位可选
***************************************/
/***********************端口定义**********************/
module uart_tx	#(parameter	CLOCK_FRQ	=	50_000_000,	//时钟频率
									
									DATA_LENTH	=	8		//数据长度
									
									)
					(
    input sys_clk, 
    input sys_rst_n, 
    input [3:0] baud_sel,      // 动态波特率选择
    input [2:0] parity_sel,    // 动态校验位选择
    input [7:0] tx_din,
    input tx_din_vld,
    output reg uart_txd,
    output reg ready
);
	
/***********************参数定义**********************/

	
	parameter	IDLE		=	3'd0,			//空闲位		
					START		=	3'd1,			//起始位
					DATA		=	3'd2,			//数据位
					CHECK		=	3'd3,			//校验位
					STOP		=	3'd4;			//停止位
					
 /*********************** 动态参数 **********************/
    reg [13:0] baud_max;
    always @(*) begin
        case(baud_sel)
            4'd0:    baud_max = CLOCK_FRQ / 9600;   // 5208
            4'd1:    baud_max = CLOCK_FRQ / 19200;  // 2604
            4'd2:    baud_max = CLOCK_FRQ / 57600;  // 868
            4'd3:    baud_max = CLOCK_FRQ / 115200; // 434
            default: baud_max = CLOCK_FRQ / 115200;
        endcase
    end

    wire checkbit_select; 
    wire check_type;      
    assign checkbit_select = (parity_sel == 3'd1 || parity_sel == 3'd2);
    assign check_type = (parity_sel == 3'd1);

				
/***********************内部信号定义**********************/
	
	reg	[13:0]	cnt_baud;			//波特率计数器
	wire				add_cnt_baud;
	wire				end_cnt_baud;
	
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
	
	reg	[7:0]		tx_din_r;

/***********************寄存**********************/
	always @ (posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				begin
					tx_din_r <= 8'b0;
				end
			else
				if(tx_din_vld)
					tx_din_r <= tx_din;
		end
		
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
	
	 assign idle2start = (state_c == IDLE)  && tx_din_vld;
    assign start2data = (state_c == START) && end_cnt_baud;
    assign data2check = (state_c == DATA)  && end_cnt_bit && checkbit_select;
    assign data2stop  = (state_c == DATA)  && end_cnt_bit && ~checkbit_select;
    assign check2stop = (state_c == CHECK) && end_cnt_baud;
    assign stop2idle  = (state_c == STOP)  && end_cnt_baud;	

/***********************计数器**********************/	
//cnt_baud
	always @ (posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				cnt_baud <= 0;
			else if(add_cnt_baud)begin
					if(end_cnt_baud)
						cnt_baud <= 0;
					else
						cnt_baud <= cnt_baud + 1;
						end
				else
					cnt_baud <= cnt_baud;
		end
	
	assign	add_cnt_baud	=	state_c != IDLE;
	// 修改前：((state_c == STOP) ? ((baud_max >> 2)+(baud_max >> 1)) : (baud_max - 1))
// 修改后：发送端的停止位应当计满整个 baud_max
assign end_cnt_baud = add_cnt_baud && (cnt_baud == (baud_max - 1));
	//assign end_cnt_baud = add_cnt_baud && cnt_baud == ((state_c == STOP) ? ((baud_max >> 2)+(baud_max >> 1)) : (baud_max - 1));
	
//cnt_bit
	always @ (posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				cnt_bit <= 0;
			else
				if(add_cnt_bit)
					if(end_cnt_bit)
						cnt_bit <= 0;
					else	
						cnt_bit <= cnt_bit + 1;
				else
					cnt_bit <= cnt_bit;
		end
	
	assign	add_cnt_bit	=	state_c == DATA && end_cnt_baud;
	assign	end_cnt_bit	=	add_cnt_bit && cnt_bit == DATA_LENTH - 1;
	
//输出,状态机第三段，时序逻辑描述输出
//uart_txd
	always @ (posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				begin
					uart_txd <= 1'b1;
				end
			else
				case(state_c)
					IDLE	:	uart_txd <= 1'b1;
					START	:	uart_txd <= 1'b0;
					DATA	:	uart_txd	<=	tx_din_r[cnt_bit];	//并转串,LSB
					CHECK   : uart_txd <= check_type ? (^tx_din_r + 1'b1) : (^tx_din_r);
					STOP	:	uart_txd <= 1'b1;
					default	:	uart_txd <= 1'b1;
				endcase
		end
		
//ready
	always @ (posedge sys_clk or negedge sys_rst_n)begin
			if(!sys_rst_n)
				begin
					ready <= 0;
				end
			else
				ready <= state_n == IDLE;
		end
	
endmodule 