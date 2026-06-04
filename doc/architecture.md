```mermaid
graph LR
    %% 外部物理接口
    KEY_IN["外部按键输入<br>key_in[2:0]"]
    LED_OUT["外部LED指示<br>led_out[3:0]"]
    UART_RXD["串口接收引脚<br>uart_rxd"]
    UART_TXD["串口发送引脚<br>uart_txd"]

    %% 顶层架构中的各个模块
    subgraph Top ["top (顶层模块)"]
        AJ["anjianxiaodou<br>(按键消抖模块)"]
        CTRL["sys_ctrl<br>(系统主控状态机)"]
        
        subgraph DDS_Block ["dds_generator (DDS信号发生器)"]
            DDS_ACC["Phase Acc<br>(相位累加与流控)"] --> ROM["rom_256x8<br>(正弦波ROM查表)"]
        end
        
        subgraph MUX_Block ["sys_mux (数据分流与缓存中转站)"]
            MUX_SEL["数据源二选一选择器<br>(Mux 切换)"] --> FIFO["scfifo_256x8<br>(同步FIFO缓冲)"]
            HANDSHAKE["严格握手控制逻辑<br>(带状态锁防丢包)"]
        end

        BRIDGE["vofa_justfloat_bridge<br>(JustFloat 协议序列化桥梁)"]
        
        subgraph UART_Block ["uart (物理串口驱动顶层)"]
            URX["uart_rx<br>(串口接收驱动)"]
            UTX["uart_tx<br>(串口发送驱动)"]
        end
    end

    %% 1. 控制路径连接 (Control Path)
    KEY_IN --> AJ
    AJ -->|"key_pulse[2:0]<br>消抖脉冲"| CTRL
    CTRL -->|"led_out[3:0]"| LED_OUT
    
    CTRL -->|"mode_sel<br>模式选择"| DDS_Block
    CTRL -->|"mode_sel"| MUX_SEL
    CTRL -->|"mode_sel"| BRIDGE
    
    CTRL -->|"baud_sel<br>波特率速度控制"| DDS_Block
    CTRL -->|"baud_sel"| UART_Block
    CTRL -->|"parity_sel<br>奇偶校验选择"| UART_Block
    
    CTRL -->|"fifo_aclr<br>异步清零"| FIFO
    CTRL -->|"config_change<br>配置改变脉冲"| BRIDGE
    
    %% 2. 数据路径与握手连接 (Data Path & Handshake)
    UART_RXD --> URX
    URX -->|"rx_data, rx_vld<br>(回环数据源)"| MUX_SEL
    
    ROM -->|"dds_wave_data, vld<br>(波形数据源)"| MUX_SEL
    
    FIFO -->|"tx_data<br>(mux_to_bridge_data)"| BRIDGE
    HANDSHAKE -->|"tx_vld<br>(mux_to_bridge_vld)"| BRIDGE
    BRIDGE -->|"bridge_ready (tx_ready)<br>读使能握手反馈"| HANDSHAKE
    
    BRIDGE -->|"uart_tx_data, uart_tx_vld<br>标准协议字节流"| UTX
    UTX -->|"uart_tx_ready<br>发送器空闲反馈"| BRIDGE
    UTX --> UART_TXD
```

