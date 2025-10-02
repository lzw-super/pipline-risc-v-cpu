module btb (
    input clk,
    input reset,

    // === FETCH STAGE ===
    input [31:0] fetch_pc,
    output reg btb_hit,
    output reg [31:0] predicted_target,

    // === BRANCH RESOLUTION STAGE ===
    input update_enable,
    input [31:0] branch_pc,
    input [31:0] actual_target,
    input branch_taken
);

    parameter BTB_ENTRIES = 256;
    parameter BTB_INDEX_BITS = 8;
    parameter TAG_BITS = 12;

    // BTB entry fields
    reg valid [0:BTB_ENTRIES-1];
    reg [TAG_BITS-1:0] tag_array [0:BTB_ENTRIES-1];
    reg [31:0] target_array [0:BTB_ENTRIES-1];

    wire [BTB_INDEX_BITS-1:0] fetch_index;
    wire [TAG_BITS-1:0] fetch_tag;
    wire [BTB_INDEX_BITS-1:0] update_index;
    wire [TAG_BITS-1:0] update_tag;

    assign fetch_index  = fetch_pc[BTB_INDEX_BITS+1:2];
    assign fetch_tag    = fetch_pc[BTB_INDEX_BITS+TAG_BITS+1:BTB_INDEX_BITS+2];
    assign update_index = branch_pc[BTB_INDEX_BITS+1:2];
    assign update_tag   = branch_pc[BTB_INDEX_BITS+TAG_BITS+1:BTB_INDEX_BITS+2];

    // Lookup logic
    always @(*) begin
        if (valid[fetch_index] && tag_array[fetch_index] == fetch_tag) begin
            btb_hit = 1'b1;
            predicted_target = target_array[fetch_index];
        end else begin
            btb_hit = 1'b0;
            predicted_target = 32'h00000000;
        end
    end

    // Update logic
    integer i;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            for (i = 0; i < BTB_ENTRIES; i = i + 1) begin
                valid[i] <= 1'b0;
                tag_array[i] <= 0;
                target_array[i] <= 32'h00000000;
            end
        end else if (update_enable && branch_taken) begin
            valid[update_index] <= 1'b1;
            tag_array[update_index] <= update_tag;
            target_array[update_index] <= actual_target;
        end
    end

endmodule