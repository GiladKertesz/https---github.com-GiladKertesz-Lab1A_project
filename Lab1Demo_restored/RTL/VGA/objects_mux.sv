
// (c) Technion IIT, Department of Electrical Engineering 2025 
//-- Alex Grinshpun Apr 2017
//-- Dudy Nov 13 2017
// SystemVerilog version Alex Grinshpun May 2018
// coding convention dudy December 2018

//-- Eyal Lev 31 Jan 2021

module	objects_mux	(	
//		--------	Clock Input	 	
					input		logic	clk,
					input		logic	resetN,
		   // bullet
					input		logic	bulletDrawingRequest, // two set of inputs per unit
					input		logic	[7:0] bulletRGB,
					input		logic boxDrawingRequest,
					input 	logic [7:0] boxRGB,
					
					     
		  // add the box here 
					
			  
		  ////////////////////////
		  // background 
					input    logic HartDrawingRequest, // box of numbers
					input		logic	[7:0] hartRGB,   
					input		logic	[7:0] backGroundRGB, 
					input		logic	BGDrawingRequest, 
					input		logic	[7:0] RGB_MIF, 
					input    logic playerDrawingRequest,
					input		logic [7:0] playerRGB,
					input 	logic winDrawRequest,
					input 	logic [7:0] winRGB,
					input 	logic loseDrawRequest,
					input 	logic [7:0] loseRGB,
					input 	logic livesDrawingRequest,
					input 	logic [7:0] livesRGB,
					input 	logic scoreDrawingRequest,
					input 	logic [7:0] scoreRGB,
					input 	logic shieldDrawingRequest,
					input 	logic [7:0] shieldRGB,
			  
				   output	logic	[7:0] RGBOut
);

always_ff@(posedge clk or negedge resetN)
begin
	if(!resetN) begin
			RGBOut	<= 8'b0;
	end
	
	else begin
		if (loseDrawRequest)
			RGBOut <= loseRGB;  //first priority: end screens cover everything
		else if (winDrawRequest)
			RGBOut <= winRGB;
		else if (bulletDrawingRequest == 1'b1 )   
			RGBOut <= bulletRGB;
		
		 
//--- add logic for box here ------------------------------------------------------		
		else if (boxDrawingRequest == 1'b1 )
			RGBOut <= boxRGB;
			

				
//---------------------------------------------------------------------------------		
		else if (livesDrawingRequest)
			RGBOut <= livesRGB;
		else if (scoreDrawingRequest)
			RGBOut <= scoreRGB;
 		else if (HartDrawingRequest == 1'b1)
				RGBOut <= hartRGB;
		else if (shieldDrawingRequest)
			RGBOut <= shieldRGB;
		else if (BGDrawingRequest == 1'b1)
				RGBOut <= backGroundRGB ;
		else if (playerDrawingRequest)
			RGBOut <= playerRGB ;
		else RGBOut <= RGB_MIF ;// last priority 
		end ; 
	end

endmodule


