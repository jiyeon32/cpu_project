`timescale 1ns/1ps
module rv32i_gpio_system (
    input  logic clk, rst_n,
    input  logic [7:0] GPI,
    output wire [7:0] GPO,
    input  wire [7:0] GPIO_IN,
    output wire [7:0] GPIO_OUT, GPIO_OE,
    output logic [7:0] GPI_SAMPLE,
    output logic [7:0] GPIO_SAMPLE
);
    logic [31:0] instr, instr_addr, daddr, dwdata, drdata;
    logic [31:0] PAddr, PWdata;
    logic [31:0] PRData [0:5];
    logic [5:0] PSel, PReady;
    logic [2:0] itype, ptype;
    logic wReq, rReq, READY, PWRITE, PEnable;
    logic periph_ready;
    logic [31:0] periph_rdata;
    wire rst = ~rst_n;

    rv32i_cpu U_CPU (.dwe(wReq), .*);
    instruction_mem U_ROM (.*);
    apb_requester U_APB_REQUESTER (
        .Addr(daddr), .wData(dwdata), .rData(drdata), .*
    );

    assign PReady[0] = PSel[0] && PEnable;
    data_mem U_RAM (
        .clk(clk), .dwe(PReady[0] && PWRITE), .itype(ptype),
        .daddr({24'b0, PAddr[7:0]}), .dwdata(PWdata), .drdata(PRData[0])
    );

    gpio_peripherals_top #(
        .GPO_WIDTH(8), .GPI_WIDTH(8), .GPIO_WIDTH(8),
        .GPO_ZERO_DISABLED(1), .GPIO_READ_OUTPUTS(0), .GPIO_SPLIT_IO(1)
    ) U_GPIO_PERIPHERALS (
        .clk(clk), .rst_n(rst_n), .PSEL(|PSel[3:1]), .PENABLE(PEnable),
        .PWRITE(PWRITE), .PADDR(PAddr), .PWDATA(PWdata),
        .PREADY(periph_ready), .PRDATA(periph_rdata), .GPI(GPI),
        .GPO(GPO), .GPIO(), .GPIO_IN(GPIO_IN),
        .GPIO_OUT(GPIO_OUT), .GPIO_OE(GPIO_OE)
    );
    // Display the values actually returned to the CPU by the APB peripherals.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            GPI_SAMPLE <= '0;
            GPIO_SAMPLE <= '0;
        end else if (PEnable && periph_ready && !PWRITE) begin
            if (PSel[2] && PAddr == 32'h20001004) GPI_SAMPLE <= periph_rdata[7:0];
            if (PSel[3] && PAddr == 32'h20002008) GPIO_SAMPLE <= periph_rdata[7:0];
        end
    end
    for (genvar i = 1; i <= 3; i++) begin : gen_response
        assign PReady[i] = PSel[i] && periph_ready;
        assign PRData[i] = periph_rdata;
    end
    // FND and UART are not present in this GPIO build.
    assign PReady[5:4] = PSel[5:4] & {2{PEnable}};
    assign PRData[4] = '0;
    assign PRData[5] = '0;
endmodule
