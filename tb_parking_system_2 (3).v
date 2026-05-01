`timescale 1ns / 1ps
//=============================================================================
// Company: 
// Engineer: 
// 
// Create Date: 17.04.2026 12:42:31
// Design Name: 
// Module Name: tb_parkiing_system
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//=============================================================================

module tb_parking_system;

    reg        clk;
    reg        rst_n;
    reg        front_sensor;
    reg        back_sensor;
    reg [7:0]  slot_sensors;
    reg [1:0]  pass_1;
    reg [1:0]  pass_2;

    wire [7:0] led;
    wire [2:0] output_fsm_state;
    wire [3:0] output_total_free;
    wire [2:0] output_row_a_free;
    wire [2:0] output_row_b_free;
    wire [3:0] output_nearest_free;
    wire       output_lot_full;
    
    
    parking_system #(
        .SIM_MODE(1)          // FAST SIMULATION 
    ) dut (
        .clk            (clk),
        .rst_n          (rst_n),
        .front_sensor   (front_sensor),
        .back_sensor    (back_sensor),
        .slot_sensors   (slot_sensors),
        .pass_1         (pass_1),
        .pass_2         (pass_2),
        .led            (led),
        .output_fsm_state    (output_fsm_state),
        .output_total_free   (output_total_free),
        .output_row_a_free   (output_row_a_free),
        .output_row_b_free   (output_row_b_free),
        .output_nearest_free (output_nearest_free),
        .output_lot_full     (output_lot_full)
    );

    initial clk = 0;
    always #3 clk = ~clk;


    // Wait N clock cycles
    task wait_cycles;
        input integer n;
        integer i;
        begin
            for (i = 0; i < n; i = i + 1)
                @(posedge clk);
        end
    endtask

    // Wait for password timer to expire
    // SIM_MODE=1: BLINK_TOP=5, PASS_WAIT_TICKS=5  =>  5x5=25 cycles minimum
    task wait_for_pass_timer;
        begin
            wait_cycles(25);
        end
    endtask

    // Print all VIO-equivalent outputs to Tcl console
    task print_status;
        begin
            $display("--- Status @ %0t ns ---", $time);
            $display("  FSM state    : %0d  (0=IDLE 1=WAIT 2=WRONG 3=RIGHT 4=STOP)", output_fsm_state);
            $display("  Total free   : %0d / 8", output_total_free);
            $display("  Row A free   : %0d / 4  (slots 0-3)", output_row_a_free);
            $display("  Row B free   : %0d / 4  (slots 4-7)", output_row_b_free);
            $display("  Nearest free : %0d  (15 = lot full)", output_nearest_free);
            $display("  Lot full     : %0b", output_lot_full);
            $display("  LEDs [7:0]   : %08b  (7=red 6=green 5-0=slots)", led);
            $display("");
        end
    endtask
    
    // divide testebench into phases to check if all phases are running properly 
    initial begin
        
        //---------------------------------------------------------------------
        // PHASE 0 : Reset
        //---------------------------------------------------------------------
        $display("=== PHASE 0: Reset ===");
        rst_n        = 1'b0;
        front_sensor = 1'b0;
        back_sensor  = 1'b0;
        slot_sensors = 8'hFF;  
        pass_1       = 2'b00;
        pass_2       = 2'b00;

        wait_cycles(5);
        rst_n = 1'b1;           // release reset
        wait_cycles(2);
        print_status;

        if (output_fsm_state !== 3'd0)
            $display("FAIL: expected IDLE (0) after reset, got %0d", output_fsm_state);
        else
            $display("PASS: IDLE state after reset");
        $display("");

        //---------------------------------------------------------------------
        // PHASE 1 : Correct password => gate opens
        //---------------------------------------------------------------------
        $display("=== PHASE 1: Correct password entry ===");

        front_sensor = 1'b1;    // car at gate
        wait_cycles(2);
        print_status;           // WAIT_PASS (1)

        pass_1 = 2'b01;         
        pass_2 = 2'b10;

        wait_for_pass_timer;    // wait for timer to tick 5 times and FSM to evaluate
        wait_cycles(3);
        print_status;           // RIGHT_PASS (3)

        if (output_fsm_state !== 3'd3)
            $display("FAIL: expected RIGHT_PASS (3), got %0d", output_fsm_state);
        else
            $display("PASS: RIGHT_PASS after correct password");

        // Car clears gate => back sensor triggers
        front_sensor = 1'b0;
        wait_cycles(2);
        back_sensor  = 1'b1;
        wait_cycles(3);
        back_sensor  = 1'b0;
        wait_cycles(3);
        print_status;           // IDLE (0)

        if (output_fsm_state !== 3'd0)
            $display("FAIL: expected IDLE after car cleared, got %0d", output_fsm_state);
        else
            $display("PASS: returned to IDLE after car cleared gate");
        $display("");

        //---------------------------------------------------------------------
        // PHASE 2 : Wrong password => blinking red => correct entry recovers
        //---------------------------------------------------------------------
        $display("=== PHASE 2: Wrong password then correction ===");

        pass_1 = 2'b11;         // wrong password
        pass_2 = 2'b11;

        front_sensor = 1'b1;
        wait_cycles(2);
        wait_for_pass_timer;
        wait_cycles(3);
        print_status;           // WRONG_PASS (2)

        if (output_fsm_state !== 3'd2)
            $display("FAIL: expected WRONG_PASS (2), got %0d", output_fsm_state);
        else
            $display("PASS: WRONG_PASS on bad password");

        // Enter correct password => FSM recovers next cycle
        pass_1 = 2'b01;
        pass_2 = 2'b10;
        wait_cycles(3);
        print_status;           // RIGHT_PASS (3)

        if (output_fsm_state !== 3'd3)
            $display("FAIL: expected RIGHT_PASS (3) after correction, got %0d", output_fsm_state);
        else
            $display("PASS: recovered to RIGHT_PASS after correcting password");

        // Clear gate
        front_sensor = 1'b0;
        back_sensor  = 1'b1;
        wait_cycles(3);
        back_sensor  = 1'b0;
        wait_cycles(3);
        $display("");

        //---------------------------------------------------------------------
        // PHASE 3 : Slot occupancy => cars parking
        //---------------------------------------------------------------------
        $display("=== PHASE 3: Slot occupancy changes ===");

        slot_sensors = 8'hFF;   // all free
        wait_cycles(3);
        print_status;
        if (output_total_free !== 4'd8) $display("FAIL: expected 8 free"); else $display("PASS: all 8 slots free");

        slot_sensors = 8'b11111110; // slot 0 occupied
        wait_cycles(3);
        print_status;
        if (output_total_free !== 4'd7)  $display("FAIL: expected total_free=7"); else $display("PASS: total_free=7");
        if (output_nearest_free !== 4'd1) $display("FAIL: expected nearest=1");   else $display("PASS: nearest_free=1");

        slot_sensors = 8'b11110000; // slots 0-3 occupied, Row A full
        wait_cycles(3);
        print_status;
        if (output_row_a_free !== 3'd0)  $display("FAIL: expected row_a_free=0"); else $display("PASS: row_a_free=0");
        if (output_nearest_free !== 4'd4) $display("FAIL: expected nearest=4");   else $display("PASS: nearest_free=4 (first Row B slot)");
        $display("");

        //---------------------------------------------------------------------
        // PHASE 4 : Lot full
        //---------------------------------------------------------------------
        $display("=== PHASE 4: Lot full ===");

        slot_sensors = 8'h00;   // all switches down = all occupied
        wait_cycles(3);
        print_status;

        if (!output_lot_full)
            $display("FAIL: expected lot_full=1");
        else
            $display("PASS: lot_full asserted");

        if (output_nearest_free !== 4'hF)
            $display("FAIL: expected nearest_free=15 (sentinel)");
        else
            $display("PASS: nearest_free=15 (lot full sentinel)");

        if (output_total_free !== 4'd0)
            $display("FAIL: expected total_free=0");
        else
            $display("PASS: total_free=0");
        $display("");
        

        //---------------------------------------------------------------------
        // PHASE 5 : STOP state => blockage at gate
        //---------------------------------------------------------------------
        $display("=== PHASE 5: STOP state (blockage) ===");

        slot_sensors = 8'hFF;   // reset slots
        pass_1 = 2'b01;
        pass_2 = 2'b10;
        front_sensor = 1'b1;
        wait_cycles(3);
        wait_for_pass_timer;
        wait_cycles(3);         // now in RIGHT_PASS

        // Both sensors high at same time = blockage
        back_sensor = 1'b1;     
        wait_cycles(6);
        print_status;           // STOP (4)

        if (output_fsm_state !== 3'd4)
            $display("FAIL: expected STOP (4), got %0d", output_fsm_state);
        else
            $display("PASS: STOP state on simultaneous sensor trigger");

        // Clear back sensor => should stay in STOP (needs password to resume)
        back_sensor = 1'b0;
        wait_cycles(3);
        print_status;

        if (output_fsm_state !== 3'd3)
            $display("FAIL: state after clearing back sensor = %0d (3=RIGHT_PASS expected)", output_fsm_state);
        else
            $display("PASS: returned to RIGHT_PASS after blockage cleared");

        $display("");
        $display("=== All phases complete ===");
        $finish;
    end

    //=========================================================================
    // Timeout watchdog
    // With SIM_MODE=1 the whole testbench finishes in ~10 us.
    // This watchdog fires at 1 ms — only triggers if something is stuck.
    //=========================================================================
    initial begin
        #2_000_000;   // 1 ms
        $display("TIMEOUT: simulation did not complete in 2 ms");
        $finish;
    end

endmodule
