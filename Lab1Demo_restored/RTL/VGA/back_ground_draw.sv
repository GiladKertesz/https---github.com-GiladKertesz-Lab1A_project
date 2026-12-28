//-- feb 2021 add all colors square 
// (c) Technion IIT, Department of Electrical Engineering 2025
//
// Static night sky: dim stars, a soft dark blue fade and black hills at the bottom.
// Colors are RRRGGGBB. The picture goes out on MIF_VGA, the LAST priority of objects_mux.

module	back_ground_draw	(	

					input	logic	clk,
					input	logic	resetN,
					input 	logic	[10:0]	pixelX,
					input 	logic	[10:0]	pixelY,
					input 	logic	[18:0]	address,   // not used, kept for the schematic symbol

					output	logic	[7:0]	BG_RGB,
					output	logic		boardersDrawReq, 
					output	logic	[7:0] MIF_VGA
);

// not used, kept because the schematic sets them
parameter  logic [10:0] COLOR_MATRIX_TOP_Y  = 100 ; 
parameter  logic [10:0] COLOR_MATRIX_LEFT_X = 100 ;

localparam int	xFrameSize	=	635;
localparam int	yFrameSize	=	475;
localparam int	bracketOffset =	32;

localparam logic [7:0] BLACK       = 8'h00;
localparam logic [7:0] NAVY        = 8'h01;
localparam logic [7:0] DIM_STAR    = 8'h49;

// ---------------- borders, used for collisions ----------------
always_ff@(posedge clk or negedge resetN)
begin
	if(!resetN)
		boardersDrawReq <= 1'b0;
	else
		boardersDrawReq <=
			((pixelX <= bracketOffset) && (pixelX >= (bracketOffset - bracketOffset/4))) ||
			((pixelY <= bracketOffset) && (pixelY >= (bracketOffset - bracketOffset/4))) ||
			((pixelX >= (xFrameSize-bracketOffset)) && (pixelX <= (xFrameSize-(bracketOffset - bracketOffset/4)))) ||
			((pixelY >= (yFrameSize-bracketOffset)) && (pixelY <= (yFrameSize-(bracketOffset - bracketOffset/4))));
end

assign BG_RGB = MIF_VGA;   // the borders show the sky, so they stay invisible

// ---------------- stage 1: one star per 32x32 cell, hill height ----------------
logic [10:0] x1, y1, starMul;
logic [9:0]  starPos;      // place of the star inside its cell
logic [10:0] ax, bx;
logic [6:0]  hill;

assign starMul = {pixelX[9:5], pixelY[8:5], 2'b01} * 11'd1171;   // scatters the stars
assign ax      = pixelX + 11'd90;
assign bx      = pixelX + 11'd37;

always_ff@(posedge clk) begin
	x1      <= pixelX;
	y1      <= pixelY;
	starPos <= starMul[10:1] ^ {pixelY[8:5], pixelX[9:5], 1'b0};
	hill    <= {1'b0, ax[7:2] ^ {6{ax[8]}}} + {3'b0, bx[5:2] ^ {4{bx[6]}}};  // two triangle waves
end

// ---------------- stage 2: pick the color ----------------
logic star, fade;
logic [3:0] dots;
assign star   = (x1 != 0) && (x1[4:0] == starPos[4:0]) && (y1[4:0] == starPos[9:5]);
// pixelX is held at 0 before each line starts, so x = 0 gets a neutral value (no blue sliver)
assign dots   = (x1 == 0) ? 4'd8 : {x1[0]^y1[0], y1[0], x1[1]^y1[1], y1[1]};
// black at the top turns to navy toward the bottom, on a fixed dot pattern
assign fade   = (y1 >= 11'd384) || ((y1 >= 11'd128) &&
                (4'((y1 - 11'd128) >> 4) > dots));

always_ff@(posedge clk or negedge resetN)
begin
	if(!resetN)
		MIF_VGA <= BLACK;
	else if (y1 + hill >= 11'd470)   MIF_VGA <= BLACK;   // hills
	else if (star)                   MIF_VGA <= DIM_STAR;
	else                             MIF_VGA <= fade ? NAVY : BLACK;
end

endmodule
