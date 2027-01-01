// (c) Technion IIT, Department of Electrical Engineering 2025
// Cheat codes typed on the keypad: the last four digits pressed are compared with each code
// (one hex digit per key, so 16'h1379 means 1, 3, 7, 9).
//   KILL_CODE: one-clock pulse that destroys every other alien
//   FAST_CODE: toggles a faster player

module CheatCodes #(
	parameter logic [15:0] KILL_CODE = 16'h1379,
	parameter logic [15:0] FAST_CODE = 16'h2580
) (
	input  logic clk,
	input  logic resetN,
	input  logic [3:0] keyPad,       // digit of the key being pressed
	input  logic keypadValid,        // high while a digit key is held

	output logic killHalf,
	output logic fast
);

localparam logic [15:0] NOTHING = 16'hFFFF;   // F is not a digit, so it never matches

logic        valid_d;
logic [15:0] last4;                           // newest digit in the low nibble
wire  [15:0] typed = {last4[11:0], keyPad};
wire         press = keypadValid && !valid_d;

always_ff @(posedge clk or negedge resetN)
	if (!resetN) begin
		valid_d  <= 1'b0;
		last4    <= NOTHING;
		killHalf <= 1'b0;
		fast     <= 1'b0;
	end
	else begin
		valid_d  <= keypadValid;
		killHalf <= 1'b0;
		if (press) begin
			last4 <= typed;
			if (typed == KILL_CODE) begin
				killHalf <= 1'b1;
				last4    <= NOTHING;
			end
			if (typed == FAST_CODE) begin
				fast  <= ~fast;
				last4 <= NOTHING;
			end
		end
	end

endmodule
