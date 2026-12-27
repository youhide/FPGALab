// Autonomous test with a registered command boundary. No CPU host,
// external program, or video/PCM transport required. Board I/O lives outside.
module console_selftest #(parameter integer TIMEOUT=500000, parameter integer INJECT_FAULT=0)(
    input wire clk, reset,
    output reg passed, failed,
    output reg [5:0] command_index,
    output reg [15:0] sample_count, pixel_count,
    output reg [31:0] audio_digest, raster_digest,
    output reg [3:0] failure_code
);
    `include "oracle.svh"
    localparam WAIT_BOOT=0,ISSUE=1,WAIT_CMD=2,CHECK=3,RENDER=4,WAIT_OUTPUT=5,HALT=6,PREPARE=7;
    reg [2:0] phase;
    reg [31:0] elapsed;
    wire boot_ready,host_ready,host_done,host_rejected,fault;
    wire confirm_ready,confirm_done,confirm_rejected,render_allowed,render_ready;
    wire event_valid,event_kind,sample_valid,sample_kind,active_video,image_valid;
    wire [31:0] confirmed_next,event_frame,sample_frame,display_tag,memory_frame,retained_floor;
    wire [2:0] allocated_pages;
    wire signed [15:0] sample;
    wire [6:0] sample_index;
    wire [7:0] display_pixel;
    wire [15:0] pixel_x,pixel_y;
    wire [255:0] published_regs;
    reg [1:0] operation,a,b,buttons;
    reg [31:0] target;
    reg player,confirmation,expect_rejection;
    reg [1:0] dec_operation,dec_a,dec_b,dec_buttons;
    reg [31:0] dec_target;
    reg dec_player,dec_confirmation,dec_expect_rejection;
    reg [2:0] check_word;
    wire [255:0] expected_regs = command_index==8 ? EXPECTED_FOUR : EXPECTED_EIGHT;
    wire [31:0] expected_word=expected_regs[check_word*32+:32];
    wire [31:0] actual_word=published_regs[check_word*32+:32];
    wire [31:0] next_audio={audio_digest[26:0],audio_digest[31:27]}+
       {7'b0,sample_kind,sample_frame[7:0],sample}+32'h9e3779b9;
    wire [31:0] next_raster={raster_digest[26:0],raster_digest[31:27]}+
       {8'b0,pixel_y[7:0],pixel_x[7:0],display_pixel}+32'h9e3779b9;
    always @* begin
        dec_operation=1;dec_a=0;dec_b=0;dec_buttons=0;dec_target=0;dec_player=0;dec_confirmation=0;dec_expect_rejection=0;
        case(command_index)
            2:dec_a=3;
            4:dec_expect_rejection=1;
            5:begin dec_operation=2;dec_buttons=1;end
            6:begin dec_operation=2;dec_target=1;dec_player=1;dec_buttons=2;end
            7:begin dec_operation=2;dec_target=2;dec_player=1;dec_buttons=1;end
            8:begin dec_confirmation=1;dec_target=1;dec_expect_rejection=1;end
            9,10,11,12:begin dec_confirmation=1;dec_target=32'(command_index)-9;end
            13:dec_a=2;
            14:dec_a=1;
            16:begin dec_a=2;dec_b=2;end
            17:begin dec_operation=2;dec_target=2;dec_buttons=3;dec_expect_rejection=1;end
            18:begin dec_operation=2;dec_target=4;dec_player=1;dec_buttons=1;end
            19:begin dec_operation=2;dec_target=6;dec_player=1;dec_buttons=3;end
            20,21,22,23:begin dec_confirmation=1;dec_target=32'(command_index)-16;end
            24:begin dec_confirmation=1;dec_target=7;dec_expect_rejection=1;end
            default:begin end
        endcase
    end
    pooled_console_top dut(.clk(clk),.display_clk(clk),.system_reset(reset),.boot_ready(boot_ready),
        .valid(phase==ISSUE&&!confirmation),.op(operation),.p1(a),.p2(b),
        .correction_frame(target),.correction_player(player),.correction_input(buttons),
        .host_ready(host_ready),.host_done(host_done),.host_rejected(host_rejected),.fault(fault),
        .published_regs(published_regs),.memory_frame(memory_frame),.confirmed_next(confirmed_next),
        .retained_floor(retained_floor),.allocated_pages(allocated_pages),
        .confirm_valid(phase==ISSUE&&confirmation),.confirm_frame(target),
        .confirm_ready(confirm_ready),.confirm_done(confirm_done),.confirm_rejected(confirm_rejected),
        .render_start(phase==RENDER),.play_ready(1'b1),.render_allowed(render_allowed),.render_ready(render_ready),
        .event_valid(event_valid),.event_kind(event_kind),.event_frame(event_frame),
        .sample_valid(sample_valid),.sample_kind(sample_kind),.sample(sample),.sample_frame(sample_frame),.sample_index(sample_index),
        .active_video(active_video),.image_valid(image_valid),.pixel_x(pixel_x),.pixel_y(pixel_y),.display_tag(display_tag),.display_pixel(display_pixel));
    task automatic fail(input [3:0] code);
        begin passed<=0;failed<=1; failure_code<=code;phase<=HALT;end
    endtask
    always @(posedge clk) begin
        if(reset) begin
            phase<=WAIT_BOOT;operation<=0;a<=0;b<=0;buttons<=0;target<=0;player<=0;confirmation<=0;expect_rejection<=0;passed<=0;failed<=0;failure_code<=0;command_index<=0;elapsed<=0;check_word<=0;
            pixel_count<=0;sample_count<=0;audio_digest<=0;raster_digest<=0;
        end else if(phase!=HALT) begin
            elapsed<=elapsed+1;
            if(sample_valid) begin
                sample_count<=sample_count+1;
                audio_digest<=next_audio;
            end
            if(active_video&&image_valid&&phase==WAIT_OUTPUT&&pixel_count<19200) begin
                // Start only at the first pixel of a complete confirmed image.
                if(pixel_count!=0 || (pixel_x==0&&pixel_y==0)) begin
                    pixel_count<=pixel_count+1;
                    raster_digest<=next_raster;
                end
            end
            case(phase)
                WAIT_BOOT:if(boot_ready)phase<=PREPARE;
                PREPARE:begin
                    operation<=dec_operation;a<=dec_a;b<=dec_b;buttons<=dec_buttons;
                    target<=dec_target;player<=dec_player;confirmation<=dec_confirmation;
                    expect_rejection<=dec_expect_rejection;phase<=ISSUE;
                end
                ISSUE:if(confirmation?confirm_ready:host_ready)phase<=WAIT_CMD;
                WAIT_CMD:if(confirmation?confirm_done:host_done) begin
                    if((confirmation?confirm_rejected:host_rejected)!=expect_rejection)fail(1);
                    else begin
                        command_index<=command_index+1;
                        if(command_index==7||command_index==19) begin check_word<=0;phase<=CHECK;end
                        else if(command_index==24)phase<=RENDER;
                        else phase<=PREPARE;
                    end
                end
                CHECK:begin
                    if(actual_word!=expected_word || memory_frame!=(command_index==8?4:8) ||
                        (INJECT_FAULT!=0&&command_index==8&&check_word==0)) fail(2);
                    else if(check_word==7) phase<=PREPARE;
                    else check_word<=check_word+1;
                end
                RENDER:if(!render_allowed)fail(3);else if(render_ready)phase<=WAIT_OUTPUT;
                WAIT_OUTPUT:begin
                    if(pixel_count==19200 && sample_count==EXPECTED_SAMPLES)begin
                        if(audio_digest!=EXPECTED_AUDIO||raster_digest!=EXPECTED_RASTER||
                           display_tag!=8||confirmed_next!=8||retained_floor!=4)fail(4);
                        else begin passed<=1;phase<=HALT;end
                    end
                end
                default:fail(5);
            endcase
            // Watchdog and fault are higher priority than the normal verdict.
            if(elapsed>=TIMEOUT || fault || allocated_pages>4 ||
                (sample_valid&&(sample_frame>confirmed_next||(sample_frame==confirmed_next&&!(phase==WAIT_CMD&&confirmation&&!expect_rejection&&target==sample_frame))||sample_count>=EXPECTED_SAMPLES)) ||
                (image_valid&&display_tag!=8)) fail(6);
        end
    end
endmodule
