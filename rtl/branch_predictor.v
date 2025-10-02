module branch_predictor (
    input clk,
    input reset,

    // === FETCH STAGE ===
    input [31:0] fetch_pc,
    output reg predict_taken,

    // === BRANCH RESOLUTION STAGE ===
    input update_enable,
    input [31:0] branch_pc,
    input branch_taken
);

    parameter BHT_ENTRIES = 256;
    parameter BHT_INDEX_BITS = 8;

    // 2-bit saturating counters
    reg [1:0] bht [0:BHT_ENTRIES-1];

    wire [BHT_INDEX_BITS-1:0] fetch_index;
    wire [BHT_INDEX_BITS-1:0] update_index;

    assign fetch_index  = fetch_pc[BHT_INDEX_BITS+1:2];
    assign update_index = branch_pc[BHT_INDEX_BITS+1:2];

    // Prediction logic
    always @(*) begin
        predict_taken = bht[fetch_index][1]; // MSB = prediction
    end

    // Update logic
    integer i;
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            for (i = 0; i < BHT_ENTRIES; i = i + 1) begin
                bht[i] <= 2'b01; // Weakly not taken
            end
        end else if (update_enable) begin
            if (branch_taken) begin
                if (bht[update_index] != 2'b11)
                    bht[update_index] <= bht[update_index] + 1;
            end else begin
                if (bht[update_index] != 2'b00)
                    bht[update_index] <= bht[update_index] - 1;
            end
        end
    end

endmodule