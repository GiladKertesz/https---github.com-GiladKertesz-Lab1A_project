// (c) Technion IIT, Department of Electrical Engineering 2025
// Draws the alien matrix: every 32x32 cell shows the form its alien is in now
// (stage from AlienAliveMap: 0 = monster1, 1 = monster2, 2 = monster3).

module	HartsMatrixBitMap	(
					input	logic	clk,
					input	logic	resetN,
					input	logic	[10:0] offsetX,      // offset from the matrix top left
					input	logic	[10:0] offsetY,
					input	logic	InsideRectangle,     // pixel is on a living alien
					input	logic	[1:0] stage,

					output	logic	drawingRequest,
					output	logic	[7:0] RGBout
);

localparam logic [7:0] TRANSPARENT_ENCODING = 8'hFF;

wire [9:0] address = {offsetY[4:0], offsetX[4:0]};   // row*32 + column inside the cell
logic [7:0] color1, color2, color3;

lpm_rom #(
	.LPM_WIDTH(8),
	.LPM_WIDTHAD(10),
	.LPM_NUMWORDS(1024),
	.LPM_FILE("RTL/monster1.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) rom1 (.address(address), .inclock(clk), .q(color1));

lpm_rom #(
	.LPM_WIDTH(8),
	.LPM_WIDTHAD(10),
	.LPM_NUMWORDS(1024),
	.LPM_FILE("RTL/monster2.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) rom2 (.address(address), .inclock(clk), .q(color2));

lpm_rom #(
	.LPM_WIDTH(8),
	.LPM_WIDTHAD(10),
	.LPM_NUMWORDS(1024),
	.LPM_FILE("RTL/monster3.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) rom3 (.address(address), .inclock(clk), .q(color3));

always_ff @(posedge clk or negedge resetN)
	if (!resetN)
		RGBout <= TRANSPARENT_ENCODING;
	else if (!InsideRectangle)
		RGBout <= TRANSPARENT_ENCODING;
	else
		case (stage)
			2'd0:    RGBout <= color1;
			2'd1:    RGBout <= color2;
			default: RGBout <= color3;
		endcase

assign drawingRequest = (RGBout != TRANSPARENT_ENCODING);

endmodule
