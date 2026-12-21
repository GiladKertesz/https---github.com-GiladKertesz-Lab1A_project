// (c) Technion IIT, Department of Electrical Engineering 2025
// Remembers which aliens in the matrix are still alive.
// Sits between square_object and HartsMatrixBitMap:
//     InsideRectangle(bitmap) = drawingRequest(square) AND cellAlive
// so a dead alien is simply never drawn (and can't be hit again).
// Grid: COLS x ROWS cells of CELL x CELL pixels (default 16 x 8 of 32x32 = 512x256).

module AlienAliveMap #(
	parameter int COLS = 16,
	parameter int ROWS = 8,
	parameter int CELL_BITS = 5   // 2^5 = 32-pixel cells
) (
	input  logic clk,
	input  logic resetN,
	input  logic [10:0] offsetX,                // from the matrix square_object
	input  logic [10:0] offsetY,
	input  logic squareDrawingRequest,          // from the matrix square_object
	input  logic signed [10:0] matrixTopLeftX,  // from MatrixMovement
	input  logic signed [10:0] matrixTopLeftY,
	input  logic hit,                           // alienHit from BulletPool
	input  logic signed [10:0] hitX,
	input  logic signed [10:0] hitY,

	output logic insideAliveCell,               // to HartsMatrixBitMap InsideRectangle
	output logic allDead,                       // every alien destroyed: level cleared
	output logic [ROWS*COLS-1:0] aliveFlat      // to MonsterShooter: bit (row*COLS + col)
);

logic [COLS-1:0] alive [ROWS];   // alive[row][col], 1 = alien still there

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
			alive[r] <= '1;                     // all aliens alive at start
	end
	else if (hit && hitInGrid)
		alive[hitRow][hitCol] <= 1'b0;
end

assign insideAliveCell = squareDrawingRequest && (curCol < COLS) && (curRow < ROWS)
                         && alive[curRow][curCol];
always_comb
	for (int r = 0; r < ROWS; r++)
		aliveFlat[r*COLS +: COLS] = alive[r];

always_comb begin
	allDead = 1'b1;
	for (int r = 0; r < ROWS; r++)
		if (alive[r] != '0) allDead = 1'b0;
end

endmodule