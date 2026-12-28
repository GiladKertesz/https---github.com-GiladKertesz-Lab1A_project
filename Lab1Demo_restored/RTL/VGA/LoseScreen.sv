// (c) Technion IIT, Department of Electrical Engineering 2025
// Full-screen losing message: a pulsing red "GAME OVER" on black.
// Text is a 128x32 2-bit ROM (0 empty, 1 outline, 2 letter) drawn 4x = 512x128.
// Output latency = 2 clocks, like square_object + bitmap.

module LoseScreen #(
	parameter int TEXT_X = 64,
	parameter int TEXT_Y = 176
) (
	input  logic clk,
	input  logic resetN,
	input  logic startOfFrame,
	input  logic show,               // gameOver from PlayerLives
	input  logic [10:0] pixelX,
	input  logic [10:0] pixelY,

	output logic drawingRequest,
	output logic [7:0] RGBout
);

localparam logic [7:0] BACKGROUND = 8'h00;
localparam logic [7:0] OUTLINE    = 8'h40;
localparam logic [7:0] RED        = 8'hE0;
localparam logic [7:0] DARK_RED   = 8'hA0;

wire [10:0] relX = pixelX - TEXT_X;   // wraps around (and fails the test) left of the text
wire [10:0] relY = pixelY - TEXT_Y;
wire inText = (relX < 512) && (relY < 128);

logic [1:0] shade;

lpm_rom #(
	.LPM_WIDTH(2),
	.LPM_WIDTHAD(12),
	.LPM_NUMWORDS(4096),
	.LPM_FILE("RTL/game_over.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) text_rom (
	.address({relY[6:2], relX[8:2]}),
	.inclock(clk),
	.q(shade)
);

logic [5:0] frameCnt;
logic       inText_d;

always_ff @(posedge clk or negedge resetN)
	if (!resetN) begin
		frameCnt       <= '0;
		inText_d       <= 1'b0;
		drawingRequest <= 1'b0;
		RGBout         <= BACKGROUND;
	end
	else begin
		if (startOfFrame)
			frameCnt <= frameCnt + 1'b1;
		inText_d       <= inText;
		drawingRequest <= show;
		if (!inText_d || shade == 2'd0) RGBout <= BACKGROUND;
		else if (shade == 2'd1)         RGBout <= OUTLINE;
		else                            RGBout <= frameCnt[5] ? RED : DARK_RED;
	end

endmodule
