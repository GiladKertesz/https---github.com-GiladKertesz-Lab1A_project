// (c) Technion IIT, Department of Electrical Engineering 2025
// Score: adds points for every hit on an alien (more for its later forms) and draws the number
// with the 16x32 digits of numbers.mif. The score is kept in BCD, so drawing needs no division.
// Output latency = 2 clocks, like square_object + bitmap.

module Score #(
	parameter int DIGITS       = 5,
	parameter int TOP_X        = 520,
	parameter int TOP_Y        = 0,
	parameter int FIRST_POINTS  = 10,
	parameter int SECOND_POINTS = 20,
	parameter int THIRD_POINTS  = 30,
	parameter logic [7:0] COLOR = 8'hFC
) (
	input  logic clk,
	input  logic resetN,
	input  logic hitLanded,          // from AlienAliveMap
	input  logic [1:0] hitStage,     // form of the alien that was hit
	input  logic [10:0] pixelX,
	input  logic [10:0] pixelY,

	output logic drawingRequest,
	output logic [7:0] RGBout
);

function automatic int decimalDigit(int value, int i);
	for (int k = 0; k < i; k++)
		value = value / 10;
	return value % 10;
endfunction

logic [3:0] score [DIGITS];      // score[0] = ones
logic [4:0] sum   [DIGITS];
logic [DIGITS:0] carry;

// score + points of the alien that was hit, one decimal digit at a time
always_comb begin
	carry[0] = 1'b0;
	for (int i = 0; i < DIGITS; i++) begin
		sum[i]     = score[i] + carry[i] + (hitStage == 2'd0 ? decimalDigit(FIRST_POINTS, i)  :
		                                    hitStage == 2'd1 ? decimalDigit(SECOND_POINTS, i) :
		                                                       decimalDigit(THIRD_POINTS, i));
		carry[i+1] = (sum[i] > 9);
	end
end

always_ff @(posedge clk or negedge resetN)
	if (!resetN)
		for (int i = 0; i < DIGITS; i++)
			score[i] <= 4'd0;
	else if (hitLanded)
		for (int i = 0; i < DIGITS; i++)
			score[i] <= carry[i+1] ? sum[i] - 5'd10 : sum[i];

// which digit is under the current pixel (each one is 16 wide)
wire [10:0] relX = pixelX - TOP_X;
wire [10:0] relY = pixelY - TOP_Y;
wire [6:0]  slot = relX[10:4];
wire inScore = (slot < DIGITS) && (relY < 32);
wire [3:0] digit = score[DIGITS-1-slot];

logic pixelOn;

lpm_rom #(
	.LPM_WIDTH(1),
	.LPM_WIDTHAD(13),
	.LPM_NUMWORDS(8192),
	.LPM_FILE("RTL/numbers.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) digits_rom (
	.address({digit, relY[4:0], relX[3:0]}),   // digit*512 + row*16 + column
	.inclock(clk),
	.q(pixelOn)
);

logic inScore_d;

always_ff @(posedge clk or negedge resetN)
	if (!resetN) begin
		inScore_d      <= 1'b0;
		drawingRequest <= 1'b0;
	end
	else begin
		inScore_d      <= inScore;
		drawingRequest <= inScore_d && pixelOn;
	end

assign RGBout = COLOR;

endmodule
