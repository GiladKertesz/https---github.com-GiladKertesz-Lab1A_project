// (c) Technion IIT, Department of Electrical Engineering 2025
// Shields: NUM bunkers between the aliens and the player, one every 128 pixels.
// Each one takes 3 monster hits: it cracks, then crumbles (darker, with pixels removed by a
// fixed noise pattern), and the third hit destroys it. A light sweep runs across intact shields.
// Output latency = 2 clocks, like square_object + bitmap.

module Shields #(
	parameter int NUM    = 4,
	parameter int LEFT_X = 104,      // left edge of the first shield
	parameter int TOP_Y  = 352
) (
	input  logic clk,
	input  logic resetN,
	input  logic startOfFrame,
	input  logic hit,                // shieldHit from BulletPool
	input  logic [10:0] hitX,
	input  logic [10:0] hitY,
	input  logic [10:0] pixelX,
	input  logic [10:0] pixelY,

	output logic drawingRequest,
	output logic [7:0] RGBout
);

localparam int COLS = 12, ROWS = 8;     // shape in blocks of 4x4 pixels: 48x32
localparam logic [0:ROWS-1][0:COLS-1] SHAPE = {
	12'b001111111100,
	12'b011111111110,
	12'b111111111111,
	12'b111111111111,
	12'b111111111111,
	12'b111111111111,
	12'b111100001111,
	12'b111000000111 };

localparam logic [7:0] TOP_COLOR     = 8'h7F;
localparam logic [7:0] BODY_COLOR    = 8'h1F;
localparam logic [7:0] CRACKED_COLOR = 8'h16;
localparam logic [7:0] BROKEN_COLOR  = 8'h0A;
localparam logic [7:0] SWEEP_COLOR   = 8'hBF;

logic [1:0] health [NUM];   // 3 = intact, 0 = gone

// shield that was hit
wire [10:0] hitRelX = hitX - LEFT_X;
wire [3:0]  hs = hitRelX[10:7];
wire hitOnShield = hit && (hs < NUM) && (health[hs] != 0);

always_ff @(posedge clk or negedge resetN)
	if (!resetN) begin
		for (int s = 0; s < NUM; s++)
			health[s] <= 2'd3;
	end
	else if (hitOnShield)
		health[hs] <= health[hs] - 2'd1;

// block under the current pixel
wire [10:0] relX = pixelX - LEFT_X;
wire [10:0] relY = pixelY - TOP_Y;
wire [3:0]  s = relX[10:7];
wire [4:0]  c = relX[6:2];
wire [2:0]  r = relY[4:2];
wire inShield = (s < NUM) && (c < COLS) && (relY < 32) && SHAPE[r][c];
wire [1:0] h = inShield ? health[s] : 2'd0;

wire [7:0] noise = (pixelX[7:0] * 8'd37) ^ (pixelY[7:0] * 8'd101) ^ {pixelY[3:0], pixelX[3:0]};

logic [6:0] frameCnt;
wire  [6:0] diag  = relX[6:0] + relY[6:0] - frameCnt;
wire        sweep = (diag < 7'd4);

logic       visible;
logic [7:0] color;

always_comb
	case (h)
		2'd3:    begin visible = 1'b1;              color = sweep ? SWEEP_COLOR : (r == 3'd0) ? TOP_COLOR : BODY_COLOR; end
		2'd2:    begin visible = (noise[7:6] != 0); color = CRACKED_COLOR; end
		2'd1:    begin visible = noise[7];          color = BROKEN_COLOR;  end
		default: begin visible = 1'b0;              color = BODY_COLOR;    end
	endcase

logic       visible_d;
logic [7:0] color_d;

always_ff @(posedge clk or negedge resetN)
	if (!resetN) begin
		frameCnt       <= '0;
		visible_d      <= 1'b0;
		color_d        <= BODY_COLOR;
		drawingRequest <= 1'b0;
		RGBout         <= BODY_COLOR;
	end
	else begin
		if (startOfFrame)
			frameCnt <= frameCnt + 1'b1;
		visible_d      <= visible;
		color_d        <= color;
		drawingRequest <= visible_d;
		RGBout         <= color_d;
	end

endmodule
