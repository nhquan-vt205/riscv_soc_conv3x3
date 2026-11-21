// ---------------------------------------------------------------------------
// Module   : lsu
// Function : Load/store unit, purely combinational: drives the data bus, places
//            store data in byte lanes, computes byte enables (for loads too)
//            and selects/extends load data. No address decoding.
// Spec     : doc/spec/architecture/single_cycle_spec.md (sub-module of single_cycle)
// Diagram  : none (S2 skipped by user request)
// ---------------------------------------------------------------------------
module lsu (
  input  wire [31:0] i_lsu_addr,
  input  wire [31:0] i_st_data,
  input  wire        i_lsu_wren,
  input  wire        i_lsu_rden,
  input  wire [2:0]  i_funct3,
  output reg  [31:0] o_ld_data,
  output wire [31:0] o_bus_addr,
  output reg  [31:0] o_bus_wdata,
  output reg  [3:0]  o_bus_be,
  output wire        o_bus_we,
  output wire        o_bus_re,
  input  wire [31:0] i_bus_rdata
);

  wire [15:0] half_data;
  wire [7:0]  byte_data;
  wire [31:0] half_ext;
  wire [31:0] byte_ext;

  assign o_bus_addr = i_lsu_addr;
  assign o_bus_we   = i_lsu_wren;
  assign o_bus_re   = i_lsu_rden;

  // Store data lanes and byte enables
  always @(*) begin
    o_bus_wdata = i_st_data;
    o_bus_be    = 4'b1111;
    if (i_funct3[1]) begin
      // word
      o_bus_wdata = i_st_data;
      o_bus_be    = 4'b1111;
    end else if (i_funct3[0]) begin
      // halfword: unselected half is 0
      o_bus_wdata = i_lsu_addr[1] ? {i_st_data[15:0], 16'h0000} : {16'h0000, i_st_data[15:0]};
      o_bus_be    = i_lsu_addr[1] ? 4'b1100 : 4'b0011;
    end else begin
      // byte: replicated in every lane, one-hot enable
      o_bus_wdata = {4{i_st_data[7:0]}};
      o_bus_be    = {(i_lsu_addr[1:0] == 2'b11), (i_lsu_addr[1:0] == 2'b10),
                     (i_lsu_addr[1:0] == 2'b01), (i_lsu_addr[1:0] == 2'b00)};
    end
  end

  // Load data select and extension
  assign half_data = i_lsu_addr[1] ? i_bus_rdata[31:16] : i_bus_rdata[15:0];
  assign byte_data = i_lsu_addr[0] ? half_data[15:8] : half_data[7:0];
  assign half_ext  = i_funct3[2] ? {16'h0000, half_data} : {{16{half_data[15]}}, half_data};
  assign byte_ext  = i_funct3[2] ? {24'h00_0000, byte_data} : {{24{byte_data[7]}}, byte_data};

  always @(*) begin
    o_ld_data = byte_ext;
    if (i_funct3[1]) begin
      o_ld_data = i_bus_rdata;
    end else if (i_funct3[0]) begin
      o_ld_data = half_ext;
    end
  end

endmodule
