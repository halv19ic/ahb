onerror {resume}
quietly virtual function -install /testbench/dut/u_ahb_s/u_ahb_s/r_wen -env /testbench/dut/u_ahb_s/u_ahb_s/r_wen { ( ~(bool)(rstn ) )} dbgTemp0_2
quietly virtual function -install /testbench/dut/u_ahb_s/u_ahb_s/r_wen -env /testbench/dut/u_ahb_s/u_ahb_s/r_wen { ( ~(bool)(rstn ) )} dbgTemp1_2
quietly virtual function -install /testbench/dut/u_ahb_s/u_ahb_s/r_dp_vld -env /testbench/dut/u_ahb_s/u_ahb_s/r_dp_vld { ( ~(bool)(rstn ) )} dbgTemp0_2
quietly virtual function -install /testbench/dut/u_ahb_s/u_ahb_s/r_dp_vld -env /testbench/dut/u_ahb_s/u_ahb_s/r_dp_vld { ( ~(bool)(rstn ) )} dbgTemp1_2
quietly WaveActivateNextPane {} 0
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HADDR_o
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HBURST_o
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HPROT_o
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HRDATA_i
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HREADY_i
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HRESP_i
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HSIZE_o
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HSMARTLOCK_o
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HTRANS_o
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HWDATA_o
add wave -noupdate -expand -group {AHB Master Interface} -group {AHB Slave Interface} /testbench/dut/u_ahb_m/HWRITE_o
add wave -noupdate -expand -group {AHB Master Interface} -group {User Interface} /testbench/dut/u_ahb_m/cmd_busy_i
add wave -noupdate -expand -group {AHB Master Interface} -group {User Interface} /testbench/dut/u_ahb_m/cmd_id_i
add wave -noupdate -expand -group {AHB Master Interface} -group {User Interface} /testbench/dut/u_ahb_m/cmd_prot_i
add wave -noupdate -expand -group {AHB Master Interface} -group {User Interface} /testbench/dut/u_ahb_m/cmd_size_i
add wave -noupdate -expand -group {AHB Master Interface} -group {User Interface} /testbench/dut/u_ahb_m/cmd_vld_i
add wave -noupdate -expand -group {AHB Master Interface} -group {User Interface} /testbench/dut/u_ahb_m/cmd_wdata_i
add wave -noupdate -expand -group {AHB Master Interface} -group {User Interface} /testbench/dut/u_ahb_m/cmd_write_i
add wave -noupdate -expand -group {AHB Master Interface} -group {User Interface} /testbench/dut/u_ahb_m/cmd_ready_o
add wave -noupdate /testbench/dut/u_ahb_m/clk
add wave -noupdate /testbench/dut/u_ahb_m/cmd_vld_i
add wave -noupdate -group Handshake /testbench/dut/u_ahb_m/buf_vld_r
add wave -noupdate -group Handshake /testbench/dut/u_ahb_m/can_issue
add wave -noupdate -group Handshake /testbench/dut/u_ahb_m/get_cmd
add wave -noupdate -group Handshake /testbench/dut/u_ahb_m/store_vld
add wave -noupdate -group start_transfer /testbench/dut/u_ahb_m/issue_buf
add wave -noupdate -group start_transfer /testbench/dut/u_ahb_m/issue_dir
add wave -noupdate /testbench/dut/u_ahb_m/start_transfer
add wave -noupdate -group cmd_ready_o /testbench/dut/u_ahb_m/get_cmd
add wave -noupdate -group cmd_ready_o /testbench/dut/u_ahb_m/cmd_ready_d
add wave -noupdate -group cmd_ready_o /testbench/dut/u_ahb_m/cmd_ready_o
add wave -noupdate -group cmd_ready_o /testbench/dut/u_ahb_m/buf_vld_d
add wave -noupdate -group cmd_ready_o /testbench/dut/u_ahb_m/buf_vld_r
add wave -noupdate /testbench/dut/u_ahb_m/cmd_ready_o
add wave -noupdate -group FSM -expand -group {FSM logic} /testbench/dut/u_ahb_m/burst_to_busy
add wave -noupdate -group FSM -expand -group {FSM logic} /testbench/dut/u_ahb_m/burst_to_idle
add wave -noupdate -group FSM -expand -group {FSM logic} /testbench/dut/u_ahb_m/burst_to_single
add wave -noupdate -group FSM -expand -group {FSM logic} /testbench/dut/u_ahb_m/busy_to_burst
add wave -noupdate -group FSM -expand -group {FSM logic} /testbench/dut/u_ahb_m/busy_to_idle
add wave -noupdate -group FSM -expand -group {FSM logic} /testbench/dut/u_ahb_m/idle_to_burst
add wave -noupdate -group FSM -expand -group {FSM logic} /testbench/dut/u_ahb_m/idle_to_single
add wave -noupdate -group FSM -expand -group {FSM logic} /testbench/dut/u_ahb_m/single_to_burst
add wave -noupdate -group FSM -expand -group {FSM logic} /testbench/dut/u_ahb_m/single_to_idle
add wave -noupdate -group FSM /testbench/dut/u_ahb_m/nxt_state
add wave -noupdate -group FSM /testbench/dut/u_ahb_m/cur_state
add wave -noupdate /testbench/dut/u_ahb_m/current_state
add wave -noupdate /testbench/dut/u_ahb_m/HADDR_o
add wave -noupdate /testbench/dut/u_ahb_m/HREADY_i
add wave -noupdate /testbench/dut/u_ahb_m/HBURST_o
add wave -noupdate /testbench/dut/u_ahb_m/HTRANS_o
add wave -noupdate -group COUNTER /testbench/dut/u_ahb_m/bcnt_clr
add wave -noupdate -group COUNTER /testbench/dut/u_ahb_m/bcnt_d
add wave -noupdate -group COUNTER /testbench/dut/u_ahb_m/bcnt_en
add wave -noupdate -group COUNTER /testbench/dut/u_ahb_m/last_beat_d
add wave -noupdate /testbench/dut/u_ahb_m/bcnt_r
add wave -noupdate /testbench/dut/u_ahb_m/last_beat_r
add wave -noupdate -group Phase /testbench/dut/u_ahb_m/dp_vld_d
add wave -noupdate -group Phase /testbench/dut/u_ahb_m/nxt_trans_vld
add wave -noupdate -group Phase /testbench/dut/u_ahb_m/dp_vld_r
add wave -noupdate /testbench/dut/u_ahb_m/ap_done
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/haddr_i
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hburst_i
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hprot_i
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hrdata_o
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hready_i
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hreadyout_o
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hresp_o
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hsel_i
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hsize_i
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hsmartlock_i
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/htrans_i
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hwdata_i
add wave -noupdate -group {Slave Interface} /testbench/dut/u_ahb_s/hwrite_i
add wave -noupdate -expand -group {Register Interface} /testbench/dut/u_ahb_s/u_regfile/reg_addr_i
add wave -noupdate -expand -group {Register Interface} /testbench/dut/u_ahb_s/u_regfile/reg_rdata_o
add wave -noupdate -expand -group {Register Interface} /testbench/dut/u_ahb_s/u_regfile/reg_rdta_vld_o
add wave -noupdate -expand -group {Register Interface} /testbench/dut/u_ahb_s/u_regfile/reg_ren_i
add wave -noupdate -expand -group {Register Interface} /testbench/dut/u_ahb_s/u_regfile/reg_wdata_i
add wave -noupdate -expand -group {Register Interface} /testbench/dut/u_ahb_s/u_regfile/reg_wen_i
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {155000 ps} 0} {Trace {293035 ps} 0}
quietly wave cursor active 2
configure wave -namecolwidth 383
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 0
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ps
update
WaveRestoreZoom {0 ps} {580368 ps}
