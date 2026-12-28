module MatrixMovement #(
  parameter int WIDTH = 384                                    // matrix width in pixels
) (
  input  logic clk, resetN,
  input  logic startOfFrame,
  output logic signed [10:0] topLeftX, topLeftY
);
  localparam int STEP_X = 8, STEP_Y = 16, FRAMES_PER_STEP = 30; // 2 steps/sec
  localparam int MIN_X = 40, MAX_X = 600 - WIDTH;              // inside the borders
  logic dirRight;
  int   cnt;

  always_ff @(posedge clk or negedge resetN)
    if (!resetN) begin
      topLeftX <= (640 - WIDTH) / 2; topLeftY <= 40; dirRight <= 1; cnt <= 0;
    end else if (startOfFrame) begin
      if (cnt < FRAMES_PER_STEP-1) cnt <= cnt + 1;
      else begin
        cnt <= 0;
        if (dirRight && topLeftX + STEP_X > MAX_X) begin
          dirRight <= 0; topLeftY <= topLeftY + STEP_Y;   // hit right edge: drop and reverse
        end else if (!dirRight && topLeftX - STEP_X < MIN_X) begin
          dirRight <= 1; topLeftY <= topLeftY + STEP_Y;   // hit left edge
        end else
          topLeftX <= dirRight ? topLeftX + STEP_X : topLeftX - STEP_X;
      end
    end
endmodule