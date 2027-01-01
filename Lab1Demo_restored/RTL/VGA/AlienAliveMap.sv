// (c) Technion IIT, Department of Electrical Engineering 2025
// Remembers what is left of every alien in the matrix. An alien takes three hits and
// changes form after each one (stage 0 -> 1 -> 2 -> dead).
// Sits between square_object and HartsMatrixBitMap:
//     InsideRectangle(bitmap) = drawingRequest(square) AND cellAlive, stage(bitmap) = cellStage
// so a dead alien is simply never drawn (and can't be hit again).
// Grid: COLS x ROWS cells of CELL x CELL pixels (default 12 x 5 of 32x32 = 384x160).
// allDead: goes high when a WHOLE frame passes with no alien pixel drawn, then stays high
// until reset. This works whatever the matrix layout is, including empty cells
// (cells with no alien in HartsMatrixBitMap never get hit, so counting the alive bits could never reach 0).

module AlienAliveMap #(
	parameter int COLS = 12,
	parameter int ROWS = 5,
	parameter int CELL_BITS = 5   // 2^5 = 32-pixel cells
) (
	input  logic clk,
	input  logic resetN,
	input  logic startOfFrame,                  // same net as MatrixMovement
	input  logic alienDrawingRequest,           // HartsMatrixBitMap drawingRequest (the one to the mux)
	input  logic [10:0] offsetX,                // from the matrix square_object
	input  logic [10:0] offsetY,
	input  logic squareDrawingRequest,          // from the matrix square_object
	input  logic signed [10:0] matrixTopLeftX,  // from MatrixMovement
	input  logic signed [10:0] matrixTopLeftY,
	input  logic hit,                           // alienHit from BulletPool
	input  logic signed [10:0] hitX,
	input  logic signed [10:0] hitY,
	input  logic killHalf,                      // cheat: destroy every other alien

	output logic insideAliveCell,               // to HartsMatrixBitMap InsideRectangle
	output logic [1:0] cellStage,               // to HartsMatrixBitMap stage: form of the alien drawn now
	output logic allDead,                       // every alien destroyed: level cleared
	output logic [ROWS*COLS-1:0] aliveFlat,     // to MonsterShooter: bit (row*COLS + col)
	output logic hitLanded,                     // one-clock pulse when a living alien is hit
	output logic [1:0] hitStage                 // its form before the hit (2 = destroyed by it)
);

localparam logic [1:0] DEAD = 2'd3;
logic [1:0] stage [ROWS][COLS];  // 0, 1, 2 = first, second, third form

// cell of the pixel being drawn now
wire [10:0] curCol = offsetX >> CELL_BITS;
wire [10:0] curRow = offsetY >> CELL_BITS;

// cell that was hit
wire signed [10:0] relX = hitX - matrixTopLeftX;
wire signed [10:0] relY = hitY - matrixTopLeftY;
wire [10:0] hitCol = relX >>> CELL_BITS;
wire [10:0] hitRow = relY >>> CELL_BITS;
wire hitInGrid = (relX >= 0) && (relY >= 0) && (hitCol < COLS) && (hitRow < ROWS);

always_ff @(posedge clk or negedge resetN)
begin
	if (!resetN) begin
		for (int r = 0; r < ROWS; r++)
			for (int c = 0; c < COLS; c++)
				stage[r][c] <= 2'd0;
		hitLanded <= 1'b0;
		hitStage  <= 2'd0;
	end
	else begin
		hitLanded <= 1'b0;
		if (hit && hitInGrid && stage[hitRow][hitCol] != DEAD) begin
			stage[hitRow][hitCol] <= stage[hitRow][hitCol] + 2'd1;   // the third hit makes it DEAD
			hitLanded <= 1'b1;
			hitStage  <= stage[hitRow][hitCol];
		end
		if (killHalf)
			for (int r = 0; r < ROWS; r++)
				for (int c = 0; c < COLS; c++)
					if ((r + c) % 2)
						stage[r][c] <= DEAD;
	end
end

assign cellStage       = ((curCol < COLS) && (curRow < ROWS)) ? stage[curRow][curCol] : DEAD;
assign insideAliveCell = squareDrawingRequest && (cellStage != DEAD);

always_comb
	for (int r = 0; r < ROWS; r++)
		for (int c = 0; c < COLS; c++)
			aliveFlat[r*COLS + c] = (stage[r][c] != DEAD);

// level cleared = one full frame with no alien drawn
logic sawAlien, primed;   // primed: skip the first (partial) frame after reset
always_ff @(posedge clk or negedge resetN)
begin
	if (!resetN) begin
		sawAlien <= 1'b0;
		primed   <= 1'b0;
		allDead  <= 1'b0;
	end
	else if (startOfFrame) begin
		if (primed && !sawAlien)
			allDead <= 1'b1;                    // stays high until reset
		primed   <= 1'b1;
		sawAlien <= 1'b0;
	end
	else if (alienDrawingRequest)
		sawAlien <= 1'b1;
end

endmodule
