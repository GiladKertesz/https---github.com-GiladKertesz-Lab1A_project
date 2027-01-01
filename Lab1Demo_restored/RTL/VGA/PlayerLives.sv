// (c) Technion IIT, Department of Electrical Engineering 2025
// Player lives: counts down on every hit and draws a row of hearts at the top of the screen.
// A lost life stays on screen as a gray heart. Output latency = 2 clocks, like square_object + bitmap.

module PlayerLives #(
	parameter int MAX_LIVES = 3,
	parameter int TOP_X     = 32,
	parameter int TOP_Y     = 0,
	parameter int GAP       = 36     // distance between hearts
) (
	input  logic clk,
	input  logic resetN,
	input  logic playerHit,          // from BulletPool
	input  logic freeze,             // level won: stop losing lives
	input  logic [10:0] pixelX,
	input  logic [10:0] pixelY,
	input  logic forceLose,          // SW8: end the game now

	output logic gameOver,
	output logic drawingRequest,
	output logic [7:0] RGBout
);

localparam logic [7:0] TRANSPARENT_ENCODING = 8'hFF;
localparam logic [7:0] LOST_COLOR = 8'h49;

logic [$clog2(MAX_LIVES+1)-1:0] lives;

always_ff @(posedge clk or negedge resetN)
	if (!resetN)
		lives <= MAX_LIVES;
	else if (playerHit && !freeze && !gameOver)
		lives <= lives - 1'b1;

assign gameOver = (lives == 0) || forceLose;

// which heart is under the current pixel
wire [10:0] relY = pixelY - TOP_Y;
logic       inHeart, full;
logic [4:0] heartX;

always_comb begin
	inHeart = 1'b0; full = 1'b0; heartX = '0;
	for (int i = 0; i < MAX_LIVES; i++)
		if (relY < 32 && pixelX >= TOP_X + i*GAP && pixelX < TOP_X + i*GAP + 32) begin
			inHeart = 1'b1;
			full    = (i < lives);
			heartX  = 5'(pixelX - (TOP_X + i*GAP));
		end
end

logic [7:0] color;

lpm_rom #(
	.LPM_WIDTH(8),
	.LPM_WIDTHAD(10),
	.LPM_NUMWORDS(1024),
	.LPM_FILE("RTL/heart.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) heart_rom (
	.address({relY[4:0], heartX}),
	.inclock(clk),
	.q(color)
);

logic inHeart_d, full_d;

always_ff @(posedge clk or negedge resetN)
	if (!resetN) begin
		inHeart_d      <= 1'b0;
		full_d         <= 1'b0;
		drawingRequest <= 1'b0;
		RGBout         <= TRANSPARENT_ENCODING;
	end
	else begin
		inHeart_d      <= inHeart;
		full_d         <= full;
		drawingRequest <= inHeart_d && (color != TRANSPARENT_ENCODING);
		RGBout         <= full_d ? color : LOST_COLOR;
	end

endmodule
