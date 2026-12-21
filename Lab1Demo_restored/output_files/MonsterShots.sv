// (c) Technion IIT, Department of Electrical Engineering 2025
// Decides when and from where the monsters shoot.
//  - A frame counter fires roughly every FIRE_PERIOD frames, with random jitter.
//  - A random column is chosen (LFSR). If it has no living alien, the next column
//    to the right that does is used.
//  - The bullet starts under the LOWEST living alien of that column.
// Output monsterFire is held for exactly one frame, so BulletPool spawns one bullet.

module MonsterShooter #(
	parameter int COLS        = 16,
	parameter int ROWS        = 8,
	parameter int CELL        = 32,
	parameter int FIRE_PERIOD = 45,   // frames between shots (60 = once a second)
	parameter int JITTER_BITS = 5     // adds 0..31 random frames
) (
	input  logic clk,
	input  logic resetN,
	input  logic startOfFrame,
	input  logic enable,                          // tie to 1, or to "game running"
	input  logic [ROWS*COLS-1:0] aliveFlat,       // from AlienAliveMap
	input  logic signed [10:0] matrixTopLeftX,    // from MatrixMovement
	input  logic signed [10:0] matrixTopLeftY,

	output logic monsterFire,                     // to BulletPool
	output logic signed [10:0] monsterShotX,
	output logic signed [10:0] monsterShotY
);

logic [15:0] lfsr;
int          frameCnt;
int          nextPeriod;

// pick the column: random start, then first column (wrapping) that has a living alien
logic [$clog2(COLS)-1:0] startCol;
assign startCol = lfsr[$clog2(COLS)-1:0] % COLS;

logic        found;
int          shotCol, shotRow;

always_comb begin
	found = 1'b0; shotCol = 0; shotRow = 0;
	for (int k = 0; k < COLS; k++) begin
		int c;
		c = (startCol + k) % COLS;
		if (!found)
			for (int r = ROWS-1; r >= 0; r--)      // lowest alive alien in column c
				if (!found && aliveFlat[r*COLS + c]) begin
					found = 1'b1; shotCol = c; shotRow = r;
				end
	end
end

always_ff @(posedge clk or negedge resetN)
begin
	if (!resetN) begin
		lfsr         <= 16'hACE1;
		frameCnt     <= 0;
		nextPeriod   <= FIRE_PERIOD;
		monsterFire  <= 1'b0;
		monsterShotX <= '0;
		monsterShotY <= '0;
	end
	else begin
		lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]}; // runs every clock

		if (startOfFrame) begin
			monsterFire <= 1'b0;
			if (enable) begin
				if (frameCnt >= nextPeriod) begin
					frameCnt   <= 0;
					nextPeriod <= FIRE_PERIOD + int'(lfsr[15 -: JITTER_BITS]);
					if (found) begin
						monsterFire  <= 1'b1;
						monsterShotX <= matrixTopLeftX + shotCol*CELL + CELL/2;
						monsterShotY <= matrixTopLeftY + (shotRow+1)*CELL;
					end
				end
				else
					frameCnt <= frameCnt + 1;
			end
		end
	end
end

endmodule
