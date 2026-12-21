//
// coding convention dudy December 2018
// (c) Technion IIT, Department of Electrical Engineering 2025
//
// WinScreen: full-screen "GREAT SUCCESS!" winning screen.
//   * big rainbow "GREAT / SUCCESS!" text from a tiny 2-bit ROM (128x32, drawn x4 = 512x128)
//     with a wavy flag motion, color cycling and a white shine sweeping across it
//   * an original pilot giving a thumbs up (32x32 8-bit ROM, drawn x4 = 128x128) that hops
//   * scrolling, twinkling starfield and a ring of chasing marquee bulbs (pure logic, no ROM)
// ROM usage: win_text.mif (4096 x 2 bit) + win_pilot.mif (1024 x 8 bit) = 2 M10K blocks.
// SHOW_IMAGE = 1: instead of text + pilot, show win_image.mif (your own 128x128 black/white
//   picture, drawn x3 = 384x384 with a rainbow frame). Also 2 M10K blocks; the unused ROMs
//   are not built, so either mode costs 2 blocks.
// Colors are 8-bit RRRGGGBB. Output latency = 2 clocks (same as square_object + bitmap),
// so it lines up with the other objects in objects_mux. Give it the FIRST priority there.
// gen_win_screen.py makes both MIFs and a preview that simulates this exact logic.

module WinScreen #(
	parameter int TEXT_X      = 64,   // top-left of the 512x128 text
	parameter int TEXT_Y      = 220,
	parameter int CHAR_X      = 256,  // top-left of the 128x128 pilot (hops up to 15 px)
	parameter int CHAR_Y      = 72,
	parameter bit FULL_SCREEN = 1'b1, // 1: stars + sky cover the game. 0: game shows behind
	parameter bit SHOW_IMAGE  = 1'b0, // 1: show win_image.mif instead of the text and pilot
	parameter int IMG_X       = 128,  // top-left of the 384x384 picture (SHOW_IMAGE = 1)
	parameter int IMG_Y       = 48
) (
					input		logic	clk,
					input		logic	resetN,
					input		logic	startOfFrame,     // 1-clock pulse per frame
					input		logic	winDrawRequest,   // from game_controller: draw the win screen
					input 	logic	[10:0] pixelX,
					input 	logic	[10:0] pixelY,

					output	logic				drawingRequest,
					output	logic	[7:0]		RGBout
);

localparam logic [7:0] TRANSPARENT_ENCODING = 8'hFF;
localparam logic [7:0] OUTLINE   = 8'h41;  // dark purple outline / shadow of the text
localparam logic [7:0] WHITE     = 8'hFE;  // (FF is transparent, so never use it)
localparam logic [7:0] BULB_ON   = 8'hFC;
localparam logic [7:0] BULB_OFF  = 8'h88;

// ---------------- frame counter: drives every animation ----------------
logic [7:0] frameCnt;
always_ff @(posedge clk or negedge resetN)
	if (!resetN)            frameCnt <= 8'd0;
	else if (startOfFrame)  frameCnt <= frameCnt + 8'd1;

// ---------------- small lookup tables (logic, not ROM) ----------------
function automatic logic signed [11:0] waveLUT(input logic [3:0] i); // +-6 px "sine"
	case (i)
		4'd0: return 0;   4'd1: return 2;   4'd2: return 4;   4'd3: return 5;
		4'd4: return 6;   4'd5: return 5;   4'd6: return 4;   4'd7: return 2;
		4'd8: return 0;   4'd9: return -2;  4'd10: return -4; 4'd11: return -5;
		4'd12: return -6; 4'd13: return -5; 4'd14: return -4; default: return -2;
	endcase
endfunction

function automatic logic [7:0] rainbow(input logic [2:0] i);
	case (i)
		3'd0: return 8'hE0;  3'd1: return 8'hEC;  3'd2: return 8'hFC;  3'd3: return 8'h3C;
		3'd4: return 8'h1F;  3'd5: return 8'h4B;  3'd6: return 8'hA3;  default: return 8'hE3;
	endcase
endfunction

function automatic logic [7:0] twinkle(input logic [2:0] i);
	case (i)
		3'd0: return 8'h49;  3'd1: return 8'h6D;  3'd2: return 8'h92;  3'd3: return 8'hB6;
		3'd4: return 8'hDB;  3'd5: return 8'hFE;  3'd6: return 8'hDB;  default: return 8'h92;
	endcase
endfunction

function automatic logic [7:0] sky(input logic [1:0] i);  // dark night gradient
	case (i)
		2'd0: return 8'h00;  2'd1: return 8'h00;  2'd2: return 8'h01;  default: return 8'h21;
	endcase
endfunction

// ---------------- stage 0 -> 1: everything computed from pixelX/pixelY ----------------
// text (with horizontal wave)
logic signed [11:0] waveX, relX, relY;
assign waveX = waveLUT(pixelY[7:4] + frameCnt[4:1]);
assign relX  = $signed({1'b0, pixelX}) - TEXT_X - waveX;
assign relY  = $signed({1'b0, pixelY}) - TEXT_Y;
wire inText  = (relX >= 0) && (relX < 512) && (relY >= 0) && (relY < 128);
wire [10:0] diag = relX[10:0] + relY[10:0] - {1'b0, frameCnt[6:0], 3'b000};
wire shine   = (diag < 11'd24);                      // diagonal white band moving right

// pilot (hops: triangle 0..15..0 every 32 frames)
logic [3:0] hop;
assign hop = frameCnt[4] ? ~frameCnt[3:0] : frameCnt[3:0];
logic signed [11:0] relCX, relCY;
assign relCX = $signed({1'b0, pixelX}) - CHAR_X;
assign relCY = $signed({1'b0, pixelY}) - CHAR_Y + hop;
wire inChar  = (relCX >= 0) && (relCX < 128) && (relCY >= 0) && (relCY < 128);

// picture card (SHOW_IMAGE): ROM pixel = 3x3 screen px. n/3 == (n*683)>>11 for n < 384
logic signed [11:0] relIX, relIY;
assign relIX = $signed({1'b0, pixelX}) - IMG_X;
assign relIY = $signed({1'b0, pixelY}) - IMG_Y;
wire inImg   = (relIX >= 0) && (relIX < 384) && (relIY >= 0) && (relIY < 384);
wire inFrame = (relIX >= -4) && (relIX < 388) && (relIY >= -4) && (relIY < 388) && !inImg;
wire [19:0] ixMul = relIX[8:0] * 11'd683;
wire [19:0] iyMul = relIY[8:0] * 11'd683;
wire [2:0] frameHue = pixelX[6:4] + pixelY[6:4] + frameCnt[4:2];

// marquee bulbs in a 16 px border, every 4th bulb lit, chasing
wire inBorder = (pixelX < 16) || (pixelX >= 624) || (pixelY < 16) || (pixelY >= 464);
wire bxIn = (pixelX[3:0] >= 4) && (pixelX[3:0] <= 11);
wire byIn = (pixelY[3:0] >= 4) && (pixelY[3:0] <= 11);
wire bxEdge = (pixelX[3:0] == 4) || (pixelX[3:0] == 11);
wire byEdge = (pixelY[3:0] == 4) || (pixelY[3:0] == 11);
wire bulb   = inBorder && bxIn && byIn && !(bxEdge && byEdge);   // rounded 8x8 bulb
wire [1:0] bulbPhase = pixelX[5:4] + pixelY[5:4] + frameCnt[4:3];
wire bulbLit = (bulbPhase == 2'd0);

// stars: 2x2 dots from a hash of (x, y - scroll), each with its own twinkle phase
logic [9:0]  starY;
logic [8:0]  ha, hb;
logic [11:0] h0, h;
assign starY = pixelY[9:0] - {3'b000, frameCnt[7:1]};   // drift down 1 px every 2 frames
assign ha    = pixelX[9:1];
assign hb    = starY[9:1];
assign h0    = (12'(ha) * 12'h2C5) ^ (12'(hb) * 12'h1B7) ^ {ha, 3'b000} ^ 12'(hb >> 2);
assign h     = h0 ^ (h0 >> 5);
wire isStar  = (h[6:0] == 7'h2A);

// stage-1 registers
logic [11:0] textAddr;
logic [9:0]  charAddr;
logic [13:0] imgAddr;
logic        s1_inImg, s1_inFrame;
logic [2:0]  s1_frameHue;
logic        s1_inText, s1_shine, s1_inChar, s1_bulb, s1_bulbLit, s1_star, s1_win;
logic [2:0]  s1_hue;
logic [7:0]  s1_starColor, s1_sky;

always_ff @(posedge clk or negedge resetN)
begin
	if (!resetN) begin
		textAddr <= '0;  charAddr <= '0;  imgAddr <= '0;
		s1_inImg <= 0;   s1_inFrame <= 0; s1_frameHue <= '0;
		s1_inText <= 0;  s1_shine <= 0;  s1_inChar <= 0;  s1_bulb <= 0;
		s1_bulbLit <= 0; s1_star <= 0;   s1_win <= 0;
		s1_hue <= '0;    s1_starColor <= '0;  s1_sky <= '0;
	end
	else begin
		textAddr     <= {relY[6:2], relX[8:2]};     // row*128 + col, ROM pixel = 4x4 screen px
		charAddr     <= {relCY[6:2], relCX[6:2]};   // row*32 + col
		imgAddr      <= {iyMul[17:11], ixMul[17:11]}; // row*128 + col
		s1_inImg     <= SHOW_IMAGE && inImg;
		s1_inFrame   <= SHOW_IMAGE && inFrame;
		s1_frameHue  <= frameHue;
		s1_inText    <= inText && !SHOW_IMAGE;
		s1_shine     <= shine;
		s1_hue       <= {1'b0, relY[6:5]} + frameCnt[5:3];
		s1_inChar    <= inChar && !SHOW_IMAGE;
		s1_bulb      <= bulb;
		s1_bulbLit   <= bulbLit;
		s1_star      <= isStar;
		s1_starColor <= twinkle(h[9:7] + frameCnt[5:3]);
		s1_sky       <= sky(pixelY[8:7]);
		s1_win       <= winDrawRequest;
	end
end

// ---------------- ROMs (address registered inside, like NumbersBitMap) ----------------
logic [1:0] textShade;
logic [7:0] charColor;

logic [0:0] imgInk;   // 1 = black ink, 0 = white paper

generate
if (SHOW_IMAGE) begin : g_image
	assign textShade = 2'd0;
	assign charColor = TRANSPARENT_ENCODING;

lpm_rom #(
	.LPM_WIDTH(1),
	.LPM_WIDTHAD(14),
	.LPM_NUMWORDS(16384),
	.LPM_FILE("RTL/win.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.AUTO_CARRY_CHAINS      ("ON"),
	.AUTO_CASCADE_BUFFERS   ("ON"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) image_rom (
	.address(imgAddr),
	.inclock(clk),
	.q(imgInk)
);
end
else begin : g_text_pilot
	assign imgInk = 1'b0;

lpm_rom #(
	.LPM_WIDTH(2),
	.LPM_WIDTHAD(12),
	.LPM_NUMWORDS(4096),
	.LPM_FILE("RTL/win_text.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.AUTO_CARRY_CHAINS      ("ON"),
	.AUTO_CASCADE_BUFFERS   ("ON"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) text_rom (
	.address(textAddr),
	.inclock(clk),
	.q(textShade)
);

lpm_rom #(
	.LPM_WIDTH(8),
	.LPM_WIDTHAD(10),
	.LPM_NUMWORDS(1024),
	.LPM_FILE("RTL/win_pilot.mif"),
	.LPM_TYPE               ("LPM_ROM"),
	.LPM_ADDRESS_CONTROL    ("REGISTERED"),
	.LPM_OUTDATA            ("UNREGISTERED"),
	.AUTO_CARRY_CHAINS      ("ON"),
	.AUTO_CASCADE_BUFFERS   ("ON"),
	.INTENDED_DEVICE_FAMILY ("Cyclone V")
) pilot_rom (
	.address(charAddr),
	.inclock(clk),
	.q(charColor)
);
end
endgenerate

// ---------------- stage 1 -> 2: delay the flags to line up with the ROM data ----------------
logic       s2_inImg, s2_inFrame;
logic [2:0] s2_frameHue;
logic       s2_inText, s2_shine, s2_inChar, s2_bulb, s2_bulbLit, s2_star, s2_win;
logic [2:0] s2_hue;
logic [7:0] s2_starColor, s2_sky;

always_ff @(posedge clk or negedge resetN)
begin
	if (!resetN) begin
		s2_inImg <= 0;   s2_inFrame <= 0; s2_frameHue <= '0;
		s2_inText <= 0;  s2_shine <= 0;  s2_inChar <= 0;  s2_bulb <= 0;
		s2_bulbLit <= 0; s2_star <= 0;   s2_win <= 0;
		s2_hue <= '0;    s2_starColor <= '0;  s2_sky <= '0;
	end
	else begin
		s2_inImg <= s1_inImg;     s2_inFrame <= s1_inFrame; s2_frameHue <= s1_frameHue;
		s2_inText <= s1_inText;   s2_shine <= s1_shine;     s2_hue <= s1_hue;
		s2_inChar <= s1_inChar;   s2_bulb <= s1_bulb;       s2_bulbLit <= s1_bulbLit;
		s2_star <= s1_star;       s2_starColor <= s1_starColor;
		s2_sky <= s1_sky;         s2_win <= s1_win;
	end
end

// ---------------- final color (priority: picture, text, pilot, bulbs, stars, sky) ----------------
wire textPix = s2_inText && (textShade != 2'd0);
wire charPix = s2_inChar && (charColor != TRANSPARENT_ENCODING);

always_comb
begin
	if (s2_inImg)           RGBout = imgInk[0] ? 8'h00 : WHITE;   // picture card
	else if (s2_inFrame)    RGBout = rainbow(s2_frameHue);        // its rainbow frame
	else if (textPix) begin
		case (textShade)
			2'd1:    RGBout = OUTLINE;
			2'd3:    RGBout = WHITE;                               // corner glint
			default: RGBout = s2_shine ? WHITE : rainbow(s2_hue);  // letter body
		endcase
	end
	else if (charPix)  RGBout = charColor;
	else if (s2_bulb)  RGBout = s2_bulbLit ? BULB_ON : BULB_OFF;
	else if (s2_star)  RGBout = s2_starColor;
	else               RGBout = s2_sky;
end

assign drawingRequest = s2_win && (s2_inImg || s2_inFrame || textPix || charPix || s2_bulb || FULL_SCREEN);

endmodule
