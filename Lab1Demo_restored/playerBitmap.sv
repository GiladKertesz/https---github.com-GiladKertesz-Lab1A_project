//
// coding convention dudy December 2018
// (c) Technion IIT, Department of Electrical Engineering 2025
// Player bitmap: 32x32 color sprite read from a MIF file (8-bit RRRGGGBB).
// Color 8'hFF is transparent.

module PlayerBitMap (
					input		logic	clk,
					input		logic	resetN,
					input 	logic	[10:0] offsetX, // offset from top left position
					input 	logic	[10:0] offsetY,
					input		logic	InsideRectangle, // input that the pixel is within the bracket

					output	logic				drawingRequest, // output that the pixel should be displayed
					output	logic	[7:0]		RGBout
);

localparam logic [7:0] TRANSPARENT_ENCODING = 8'hFF; // pixels with this color are not drawn

// generating the player bitmap from a MIF file
logic [9:0] address;
logic [7:0] color;
logic       insideRectangle_d; // InsideRectangle delayed by one clock

// 32x32 sprite: address = row*32 + column
assign address = {offsetY[4:0], offsetX[4:0]};   // == offsetY[4:0]*32 + offsetX[4:0]

lpm_rom #(
	.LPM_WIDTH(8),
	.LPM_WIDTHAD(10),
	.LPM_NUMWORDS(1024),
	.LPM_FILE("RTL/player.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.AUTO_CARRY_CHAINS      ("ON"),
	.AUTO_CASCADE_BUFFERS   ("ON"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) rom_inst (
	.address(address),
	.inclock(clk),
	.q(color)
);

// The ROM address is registered, so "color" belongs to the pixel of the PREVIOUS clock.
// InsideRectangle is delayed by one clock so it matches the same pixel as "color".
// drawingRequest/RGBout are then combinational, so the total latency is one clock,
// the same as NumbersBitMap (which registers drawingRequest instead).
always_ff @(posedge clk or negedge resetN)
begin
	if (!resetN)
		insideRectangle_d <= 1'b0;
	else
		insideRectangle_d <= InsideRectangle;
end

assign drawingRequest = insideRectangle_d && (color != TRANSPARENT_ENCODING);
assign RGBout         = color;

endmodule
