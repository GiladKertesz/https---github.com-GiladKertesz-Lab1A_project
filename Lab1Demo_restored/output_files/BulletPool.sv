// (c) Technion IIT, Department of Electrical Engineering 2025
// Bullet pool: NUM_BULLETS slots shared by the player and the monsters.
//
// Each slot holds: active, owner (1 = player, 0 = monster), x, y.
//  - Firing takes the first free slot. The player may own at most MAX_PLAYER slots,
//    so the monsters always have bullets left.
//  - Every frame player bullets move up, monster bullets move down.
//  - A slot frees itself when it leaves the play area or hits a target.
//
// The module also DRAWS all bullets (one drawingRequest + RGB for the mux) and does
// the collision, smiley style: a hit is a bullet pixel on the same pixel as a target
// pixel. Because the drawer knows which slot is on the current pixel, only that
// bullet is removed.
//
// Timing: the bullet drawing outputs are delayed by DRAW_LATENCY clocks so they line
// up with your bitmap objects (square_object 1 clk + bitmap ROM 1 clk = 2).

module BulletPool #(
	parameter int NUM_BULLETS  = 10,
	parameter int MAX_PLAYER   = 3,     // player bullets on screen at once
	parameter int BULLET_W     = 4,
	parameter int BULLET_H     = 10,
	parameter int PLAYER_SPEED = 8,     // pixels per frame, up
	parameter int MONSTER_SPEED= 4,     // pixels per frame, down
	parameter int TOP_LIMIT    = 32,    // player bullets vanish above this row
	parameter int BOTTOM_LIMIT = 448,   // monster bullets vanish below this row
	parameter int PLAYER_W     = 32,    // to fire from the player's center
	parameter int DRAW_LATENCY = 2,
	parameter logic [7:0] PLAYER_BULLET_COLOR  = 8'hFC,  // yellow
	parameter logic [7:0] MONSTER_BULLET_COLOR = 8'hE0   // red
) (
	input  logic clk,
	input  logic resetN,
	input  logic startOfFrame,
	input  logic [10:0] pixelX,                 // current VGA pixel
	input  logic [10:0] pixelY,

	// player firing
	input  logic playerFire,                    // fire key (level); each new press fires once
	input  logic signed [10:0] playerTopLeftX,
	input  logic signed [10:0] playerTopLeftY,

	// monster firing (from MonsterShooter)
	input  logic monsterFire,                   // held for one frame = one bullet
	input  logic signed [10:0] monsterShotX,    // where the monster bullet starts (its center x, top y)
	input  logic signed [10:0] monsterShotY,

	// targets for collision (the drawingRequests that go to the mux)
	input  logic alienDrawingRequest,           // HartsMatrixBitMap drawingRequest
	input  logic playerDrawingRequest,          // PlayerBitMap drawingRequest
	input  logic shieldDrawingRequest,          // Shields drawingRequest (blocks monster bullets)

	// to the mux
	output logic bulletDrawingRequest,
	output logic [7:0] bulletRGB,

	// collision results (1-clock pulses)
	output logic alienHit,                      // -> AlienAliveMap hit
	output logic signed [10:0] alienHitX,       // -> AlienAliveMap hitX
	output logic signed [10:0] alienHitY,       // -> AlienAliveMap hitY
	output logic playerHit,                     // -> lives counter / game over
	output logic shieldHit,                     // -> Shields hit
	output logic signed [10:0] shieldHitX,      // -> Shields hitX
	output logic signed [10:0] shieldHitY       // -> Shields hitY
);

localparam int IDXW = $clog2(NUM_BULLETS);

logic                     active [NUM_BULLETS];
logic                     owner  [NUM_BULLETS];   // 1 = player, 0 = monster
logic signed [11:0]       bx     [NUM_BULLETS];   // top-left x
logic signed [11:0]       by     [NUM_BULLETS];   // top-left y

logic playerFire_d;        // fire key on the previous frame (edge detect)

// ---------------------------------------------------------------------------
// Find free slots and count player bullets
// ---------------------------------------------------------------------------
logic            freeA_found, freeB_found;
logic [IDXW-1:0] freeA, freeB;                    // first and second free slot
int              playerCount;

always_comb begin
	freeA_found = 1'b0; freeA = '0;
	freeB_found = 1'b0; freeB = '0;
	playerCount = 0;
	for (int i = 0; i < NUM_BULLETS; i++) begin
		if (active[i] && owner[i]) playerCount++;
		if (!active[i]) begin
			if (!freeA_found) begin
				freeA_found = 1'b1; freeA = IDXW'(i);
			end
			else if (!freeB_found) begin
				freeB_found = 1'b1; freeB = IDXW'(i);
			end
		end
	end
end

wire playerWantsShot  = playerFire && !playerFire_d && (playerCount < MAX_PLAYER);
// player takes the first free slot; the monster takes the next one
wire playerGetsSlot   = playerWantsShot && freeA_found;
wire monsterGetsSlot  = monsterFire && (playerGetsSlot ? freeB_found : freeA_found);
wire [IDXW-1:0] monsterSlot = playerGetsSlot ? freeB : freeA;

// ---------------------------------------------------------------------------
// Which slot (if any) covers the current pixel
// ---------------------------------------------------------------------------
logic            covHit;
logic [IDXW-1:0] covIdx;
wire signed [11:0] px = {1'b0, pixelX};
wire signed [11:0] py = {1'b0, pixelY};

always_comb begin
	covHit = 1'b0; covIdx = '0;
	for (int i = NUM_BULLETS-1; i >= 0; i--)     // lowest index wins on overlap
		if (active[i] && px >= bx[i] && px < bx[i] + BULLET_W
		              && py >= by[i] && py < by[i] + BULLET_H) begin
			covHit = 1'b1; covIdx = IDXW'(i);
		end
end

// delay line so the bullet pixel lines up with the bitmap objects (DRAW_LATENCY >= 1)
logic [DRAW_LATENCY-1:0]           hitSR;
logic [DRAW_LATENCY-1:0][IDXW-1:0] idxSR;
logic [DRAW_LATENCY-1:0][10:0]     pySR;

always_ff @(posedge clk or negedge resetN)
	if (!resetN) begin
		hitSR <= '0; idxSR <= '0; pySR <= '0;
	end
	else begin
		hitSR[0] <= covHit; idxSR[0] <= covIdx; pySR[0] <= pixelY;
		for (int k = 1; k < DRAW_LATENCY; k++) begin
			hitSR[k] <= hitSR[k-1]; idxSR[k] <= idxSR[k-1]; pySR[k] <= pySR[k-1];
		end
	end

wire            drawHit = hitSR[DRAW_LATENCY-1];
wire [IDXW-1:0] drawIdx = idxSR[DRAW_LATENCY-1];
// the slot may have been freed during the delay; only draw/collide if still active
wire            drawLive = drawHit && active[drawIdx];

assign bulletDrawingRequest = drawLive;
assign bulletRGB = owner[drawIdx] ? PLAYER_BULLET_COLOR : MONSTER_BULLET_COLOR;

wire hitsAlien  = drawLive &&  owner[drawIdx] && alienDrawingRequest;
wire hitsPlayer = drawLive && !owner[drawIdx] && playerDrawingRequest;
wire hitsShield = drawLive && !owner[drawIdx] && shieldDrawingRequest;

// ---------------------------------------------------------------------------
// Slot state: spawn, move, free
// ---------------------------------------------------------------------------
always_ff @(posedge clk or negedge resetN)
begin
	if (!resetN) begin
		for (int i = 0; i < NUM_BULLETS; i++) begin
			active[i] <= 1'b0; owner[i] <= 1'b0; bx[i] <= '0; by[i] <= '0;
		end
		playerFire_d <= 1'b0;
		alienHit     <= 1'b0;
		alienHitX    <= '0;
		alienHitY    <= '0;
		playerHit    <= 1'b0;
		shieldHit    <= 1'b0;
		shieldHitX   <= '0;
		shieldHitY   <= '0;
	end
	else begin
		alienHit  <= 1'b0;
		playerHit <= 1'b0;
		shieldHit <= 1'b0;

		// once per frame: move, retire, spawn
		if (startOfFrame) begin
			playerFire_d <= playerFire;

			for (int i = 0; i < NUM_BULLETS; i++)
				if (active[i]) begin
					if (owner[i]) begin
						if (by[i] - PLAYER_SPEED < TOP_LIMIT) active[i] <= 1'b0;
						else                                  by[i] <= by[i] - PLAYER_SPEED;
					end
					else begin
						if (by[i] + MONSTER_SPEED > BOTTOM_LIMIT) active[i] <= 1'b0;
						else                                      by[i] <= by[i] + MONSTER_SPEED;
					end
				end

			if (playerGetsSlot) begin
				active[freeA] <= 1'b1;
				owner[freeA]  <= 1'b1;
				bx[freeA]     <= playerTopLeftX + (PLAYER_W/2) - (BULLET_W/2);
				by[freeA]     <= playerTopLeftY - BULLET_H;
			end
			if (monsterGetsSlot) begin
				active[monsterSlot] <= 1'b1;
				owner[monsterSlot]  <= 1'b0;
				bx[monsterSlot]     <= monsterShotX - (BULLET_W/2);
				by[monsterSlot]     <= monsterShotY;
			end
		end

		// any pixel: collision frees that one bullet (written last, so it wins)
		if (hitsAlien) begin
			active[drawIdx] <= 1'b0;
			alienHit  <= 1'b1;
			alienHitX <= bx[drawIdx][10:0] + (BULLET_W/2);
			alienHitY <= pySR[DRAW_LATENCY-1];
		end
		else if (hitsShield) begin
			active[drawIdx] <= 1'b0;
			shieldHit  <= 1'b1;
			shieldHitX <= bx[drawIdx][10:0] + (BULLET_W/2);
			shieldHitY <= pySR[DRAW_LATENCY-1];
		end
		else if (hitsPlayer) begin
			active[drawIdx] <= 1'b0;
			playerHit <= 1'b1;
		end
	end
end

endmodule
