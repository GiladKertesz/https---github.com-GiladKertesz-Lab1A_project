module PlayerMovement (
  input  logic clk, resetN,
  input  logic startOfFrame,
  input  logic [9:0] keyIsPressed,     // from TOP_KBD
  input  logic fast,                   // cheat: double speed
  output logic signed [10:0] topLeftX, topLeftY
);
  localparam int SPEED = 4;                  // pixels per frame
  int step;
  assign step = fast ? 2*SPEED : SPEED;
  localparam int PLAYER_W = 32;
  localparam int MIN_X = 32, MAX_X = 607 - PLAYER_W; // inside the borders
  localparam int START_Y = 408;                  // bottom (y 439) stays above the border band at 443

  always_ff @(posedge clk or negedge resetN)
    if (!resetN) begin
      topLeftX <= 304; topLeftY <= START_Y;   // bottom center
    end else if (startOfFrame) begin
      if (keyIsPressed[4] && topLeftX - step >= MIN_X)
        topLeftX <= topLeftX - step;          // key 4: left
      else if (keyIsPressed[6] && topLeftX + step <= MAX_X)
        topLeftX <= topLeftX + step;          // key 6: right
    end
endmodule