`timescale 1ns / 1ps
//=============================================================================
// Company: 
// Engineer: 
// 
// Create Date: 17.04.2026 11:45:58
// Design Name: 
// Module Name: parking_system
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

module parking_system #(
    parameter SIM_MODE = 0   // this parameter controls clock cycle time, set to 1 in tb for simulation, 0 in design file for real time
)(
    // Physical clock and reset
    input  wire        clk,
    input  wire        rst_n,            // Active high reset

    // Gate sensors (physical buttons)
    input  wire        front_sensor,     // in front of gate
    input  wire        back_sensor,      // behind gate

    // Slot sensors 
    input  wire [7:0]  slot_sensors,     // HIGH=free, LOW=car present

    // Password inputs
    input  wire [1:0]  pass_1,
    input  wire [1:0]  pass_2,

    // LED outputs
    output wire [7:0]  led,

    // Vacancy outputs for VIO
    output wire [2:0]  output_fsm_state,
    output wire [3:0]  output_total_free,
    output wire [2:0]  output_row_a_free,
    output wire [2:0]  output_row_b_free,
    output wire [3:0]  output_nearest_free,
    output wire        output_lot_full
);

    //=========================================================================
    // SECTION 1 : CLOCK DIVIDER
    // Divides 125 MHz down to a slow blink (~2.5 Hz) for LED blinking.
    // SIM_MODE=0 (synthesis): BLINK_TOP = 25,000,000 
    // SIM_MODE=1 (simulation): BLINK_TOP = 5  
    //=========================================================================

    localparam BLINK_TOP = (SIM_MODE == 1) ? 25'd5 : 25'd25_000_000;

    reg [24:0] blink_cnt;
    reg        blink_tick;   // 1-cycle pulse each time counter goes back to 0
    reg        blink_state;  // setting the blinking led on or off

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            blink_cnt  <= 25'd0;
            blink_tick <= 1'b0;
        end else if (blink_cnt == BLINK_TOP - 1) begin
            blink_cnt  <= 25'd0;
            blink_tick <= 1'b1;
        end else begin
            blink_cnt  <= blink_cnt + 1'b1;
            blink_tick <= 1'b0;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)          blink_state <= 1'b0;
        else if (blink_tick) blink_state <= ~blink_state;   //settting led on or off for blinking
    end


    //=========================================================================
    // SECTION 2 : PASSWORD CHECK
    // Correct password: pass_1 = 2'b01, pass_2 = 2'b10  (1001)
    //=========================================================================

    localparam [1:0] CORRECT_P1 = 2'b01;
    localparam [1:0] CORRECT_P2 = 2'b10;

    wire correct_pass = (pass_1 == CORRECT_P1) && (pass_2 == CORRECT_P2); 
    //=========================================================================
    // SECTION 3 : GATE FSM (Moore machine)
    // Outputs depend only on present state.
    // States:
    //   IDLE       (0) waiting, no car
    //   WAIT_PASS  (1) car detected, waiting for password entry
    //   WRONG_PASS (2) bad password, red LED blinks
    //   RIGHT_PASS (3) correct password, gate open, green LED blinks
    //   STOP       (4) blockage (both sensors high simultaneously)
    //=========================================================================

    localparam [2:0]
        IDLE       = 3'b000,
        WAIT_PASS  = 3'b001,
        WRONG_PASS = 3'b010,
        RIGHT_PASS = 3'b011,
        STOP       = 3'b100;

    reg [2:0] PS, NS;  //present state ; next state

    //-------------------------------------------------------------------------
    // Password wait timer
    // Counts blink_ticks in WAIT_PASS to give driver time to enter password.
    // Gives driver time to enter password
    //-------------------------------------------------------------------------
    localparam PASS_WAIT_TICKS = 4'd5;
    reg [3:0] cnt_wait;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            cnt_wait <= 4'd0;
        else if (PS == WAIT_PASS && blink_tick)  //again, will be different for simlation and real board implementation
            cnt_wait <= cnt_wait + 1'b1;
        else if (PS != WAIT_PASS)
            cnt_wait <= 4'd0;
    end

    // State register
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) PS <= IDLE;
        else        PS <= NS;
    end

    // Next-state logic
    always @(*) begin
        case (PS)
            IDLE: begin
                // Wait for car at gate
                if (front_sensor) NS = WAIT_PASS;
                else              NS = IDLE;
            end
            WAIT_PASS: begin
                // Hold until timer expires, then evaluate password
                if (cnt_wait < PASS_WAIT_TICKS)
                    NS = WAIT_PASS;
                else if (correct_pass)
                    NS = RIGHT_PASS;
                else
                    NS = WRONG_PASS;
            end
            WRONG_PASS: begin
                // Stay here blinking until correct password entered
                if (correct_pass) NS = RIGHT_PASS;
                else              NS = WRONG_PASS;
            end
            RIGHT_PASS: begin
                // Gate opens, check for blockage
                if (front_sensor && back_sensor) NS = STOP;       // blockage
                else if (back_sensor)            NS = IDLE;        // car cleared
                else                             NS = RIGHT_PASS;   //wait for car to go in
            end
            STOP: begin
                // Blockage, we need correct password to resume
                if (correct_pass) NS = RIGHT_PASS;
                else              NS = STOP;
            end
            default: NS = IDLE;
        endcase
    end

    // Gate LED outputs
    reg green_led, red_led;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            green_led <= 1'b0;
            red_led   <= 1'b0;
        end else begin
            case (PS)
                IDLE:       begin green_led <= 1'b0;        red_led <= 1'b0;        end
                WAIT_PASS:  begin green_led <= 1'b0;        red_led <= 1'b1;        end // solid red
                WRONG_PASS: begin green_led <= 1'b0;        red_led <= blink_state; end // blinking red
                RIGHT_PASS: begin green_led <= blink_state; red_led <= 1'b0;        end // blinking green
                STOP:       begin green_led <= 1'b0;        red_led <= blink_state; end // blinking both lights
                default:    begin green_led <= 1'b0;        red_led <= 1'b0;        end
            endcase
        end
    end


    //=========================================================================
    // SECTION 4 : SLOT STATUS REGISTER
    // We use switches to indicate if a slot is free or not
    //   slot_status[i] = 1 => FREE
    //   slot_status[i] = 0 => OCCUPIED
    //=========================================================================

    reg [7:0] slot_status;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) slot_status <= 8'hFF;        // all free on reset
        else        slot_status <= slot_sensors;  // sample every clock
    end


    //=========================================================================
    // SECTION 5 : VACANCY SLOTS COMPUTATIONS 
    // Row layout:
    //   Row A : slots 0-3  (slot_status[3:0])
    //   Row B : slots 4-7  (slot_status[7:4])
    //=========================================================================

    // Total free across all 8 slots
    wire [3:0] total_free =
          slot_status[0] + slot_status[1] + slot_status[2] + slot_status[3]
        + slot_status[4] + slot_status[5] + slot_status[6] + slot_status[7];

    // Row A free count (slots 0-3)
    wire [2:0] row_a_free =
          slot_status[0] + slot_status[1]
        + slot_status[2] + slot_status[3];

    // Row B free count (slots 4-7)
    wire [2:0] row_b_free =
          slot_status[4] + slot_status[5]
        + slot_status[6] + slot_status[7];

    // Nearest free slot, scanning from slot 0 upward.
    // Returns 15 (4'hf) if no slots free
    reg [3:0] nearest_free;

    always @(*) begin
        casez (slot_status)      //apply don't care for nearest (priority encoder)
            8'b???????1: nearest_free = 4'd0;
            8'b??????10: nearest_free = 4'd1;
            8'b?????100: nearest_free = 4'd2;
            8'b????1000: nearest_free = 4'd3;
            8'b???10000: nearest_free = 4'd4;
            8'b??100000: nearest_free = 4'd5;
            8'b?1000000: nearest_free = 4'd6;
            8'b10000000: nearest_free = 4'd7;
            default:     nearest_free = 4'hF; // 15 = lot full
        endcase
    end

    // Lot full flag
    wire lot_full = (total_free == 4'd0);   //1 if all slots full


    //=========================================================================
    // SECTION 6 : OUTPUT ASSIGNMENTS  (All outputs at end for aesthetic reasons
    //=========================================================================

    // Physical LEDs
    // LD0-LD5: invert slot_status so LED ON = car present (makes more sense)
    // LD6: green gate, LD7: red gate
    // Slots 6 & 7 have no dedicated LEDs as there's not enough LEDs on board
    assign led[0] = ~slot_status[0];
    assign led[1] = ~slot_status[1];
    assign led[2] = ~slot_status[2];
    assign led[3] = ~slot_status[3];
    assign led[4] = ~slot_status[4];
    assign led[5] = ~slot_status[5];
    assign led[6] = green_led;
    assign led[7] = red_led;

    // Vanacy outputs shown only on VIO
    assign output_fsm_state    = PS;
    assign output_total_free   = total_free;
    assign output_row_a_free   = row_a_free;
    assign output_row_b_free   = row_b_free;
    assign output_nearest_free = nearest_free;
    assign output_lot_full     = lot_full;

endmodule
