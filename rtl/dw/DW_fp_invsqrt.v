// DW_fp_invsqrt -- IEEE 754 reciprocal square root: z = 1 / sqrt(a),
// correctly rounded by rnd.
// Interface: Synopsys public template DW_fp_invsqrt_inst.v (parameters
// sig_width, exp_width, ieee_compliance; ports a, rnd, z, status).
// Special values follow IEEE 754-2019 rSqrt: 1/sqrt(+-0) = +inf with
// status[7] (divide by zero), 1/sqrt(+inf) = +0, any other negative a
// (including -inf) gives the canonical quiet NaN with invalid.
// Library-defined (see doc/families/fp.md): correct rounding in every rnd
// mode, rnd encoding, status[7:0] layout, canonical NaN output,
// ieee_compliance = 0 behaving like 1.
// Architecture: normalize a = m * 2^k (m in [1, 2)). T = floor(2^(2P+3)/m)
// by SRT division (cip_fp_divq); then root = isqrt(4T) (k odd) or isqrt(8T)
// (k even) without its one or two extra low bits (cip_fp_isqrt_sd, SRT), so
// root = floor(2^(P+1) * sqrt(2^j/m)) with j = 1 (k odd) or 0 (k even).
// floor(sqrt(floor(X))) = floor(sqrt(X)), and sqrt(X) is an integer only if
// X is an integer perfect square, so the division and root remainders
// together are an exact sticky bit. root has P+1 or P+2 bits, so no rounding
// boundary lies strictly between root and root + 1. T goes to the root as
// the divider's digit vectors, unconverted, and the root consumes them as
// they arrive: its rows run alongside the division's (cip_fp_isqrt_sd).
// binary32 (sig_width = 23) has its own datapath with the same result (no
// division, no root recurrence): u = 2^25 / sqrt(x), x = m 2^j in [1, 4)
// (j = 1 for odd k), so floor(u) = root when k is even and floor(root / 2)
// when k is odd; u is irrational except for m = 1, j = 0 (u = 2^25), so the
// sticky bit is 1 elsewhere and the P+1-bit floor(u) (P kept bits + guard)
// rounds exactly as root does in every mode.
//  1. Candidate c = round(u) from a 256-entry table (index: j and the top 7
//     fraction bits) and a quadratic in the low 16 fraction bits, summed as
//     one expression (products with their low partial-product columns left
//     out); |c - u| < 1 for every input (tests/fp/gen_invsqrt.py writes the
//     table and checks all 2^24 significand/parity cases).
//  2. Exact decision floor(u) = c - [c > u]: c > u <=> d = c^2 mn - 2^(73-j)
//     > 0. |d| = |c - u| (c + u) mn < 2^50 in general and below 2^49 for
//     this table (largest 2^48.995), so d is the low DB = 50 bits of c^2 mn
//     read as a signed number (2^(73-j) vanishes mod 2^50); d = 0 only in
//     the exact case. c^2 is a folded square of {1, c[23:0]} (c = 2^25 only near
//     x = 1, where c > u unless exact); the product leaves out its partial
//     products below 2^TT, which changes the sign of d for no input (the
//     smallest nonzero |d| is 2^20.66; checked exhaustively by the generator).
module DW_fp_invsqrt #(parameter sig_width = 23, parameter exp_width = 8,
                       parameter ieee_compliance = 0) (
  input  [sig_width+exp_width:0] a,
  input  [2:0]                   rnd,
  output [sig_width+exp_width:0] z,
  output [7:0]                   status
);
  localparam integer W  = sig_width + exp_width + 1;
  localparam integer P  = sig_width + 1;
  localparam integer N  = P + 1;                     // root bits below 1.0
  localparam integer K  = 2 * N + 1;                 // quotient bits below 1.0
  localparam integer EW = exp_width + $clog2(3 * sig_width + 10) + 3;
  localparam [EW-1:0] BIAS = (1 << (exp_width - 1)) - 1;
  localparam integer DOV = 0;                        // overlapped digit selection (cip_fp_divq, cip_fp_isqrt_sd OV): off,
  // the root rows overlap the division instead; on costs area and gains nothing (bench 2026-12-10)
  localparam integer ROV = 0;
  // the result exponent lies within [1, 2 bias] for every finite nonzero input when the bias exceeds the
  // significand width by 5 or more (fp16, bfloat16, fp32, fp64): the rounder needs no subnormal or overflow logic
  localparam integer NOEXC = ((1 << (exp_width - 1)) - 1 >= sig_width + 5) ? 1 : 0;

  wire sa, za, ia, na, qa;
  wire [exp_width-1:0] ea;
  wire [P-1:0] ma, mn;
  wire [EW-1:0] en;
  cip_fp_dec #(sig_width, exp_width) u_da (.a(a), .s(sa), .e(ea), .m(ma), .zero(za), .inf(ia), .nan(na), .snan(qa));
  cip_fp_norm #(sig_width, exp_width, EW) u_na (.e(ea), .m(ma), .mn(mn), .en(en));

  wire [EW-1:0] k   = en - BIAS;                     // unbiased exponent of a
  wire          odd = k[0];
  wire          p2  = (mn == {1'b1, {(P-1){1'b0}}});
  wire [EW-1:0] ko  = k + {{(EW-1){1'b0}}, odd};
  wire [EW-1:0] e2  = {ko[EW-1], ko[EW-1:1]};

  wire [W-1:0] zr;
  wire hg, tn, ix, zf, nf;
  generate
    if (sig_width == 23) begin : g_tab
      // c = round(u), u = 2^25 / sqrt(mn 2^(j-23)), j = odd: |c - u| < 1, c in [2^24, 2^25]
      wire [25:0] c;
      // ---- generated table (tests/fp/gen_invsqrt.py; do not edit by hand)
      function automatic [27:0] tc0(input [7:0] h);
        case (h)
          8'd0: tc0 = 28'd268435453;
          8'd1: tc0 = 28'd267392981;
          8'd2: tc0 = 28'd266362563;
          8'd3: tc0 = 28'd265343965;
          8'd4: tc0 = 28'd264336961;
          8'd5: tc0 = 28'd263341340;
          8'd6: tc0 = 28'd262356882;
          8'd7: tc0 = 28'd261383384;
          8'd8: tc0 = 28'd260420642;
          8'd9: tc0 = 28'd259468462;
          8'd10: tc0 = 28'd258526650;
          8'd11: tc0 = 28'd257595019;
          8'd12: tc0 = 28'd256673388;
          8'd13: tc0 = 28'd255761579;
          8'd14: tc0 = 28'd254859418;
          8'd15: tc0 = 28'd253966738;
          8'd16: tc0 = 28'd253083373;
          8'd17: tc0 = 28'd252209162;
          8'd18: tc0 = 28'd251343947;
          8'd19: tc0 = 28'd250487578;
          8'd20: tc0 = 28'd249639901;
          8'd21: tc0 = 28'd248800774;
          8'd22: tc0 = 28'd247970050;
          8'd23: tc0 = 28'd247147594;
          8'd24: tc0 = 28'd246333268;
          8'd25: tc0 = 28'd245526937;
          8'd26: tc0 = 28'd244728474;
          8'd27: tc0 = 28'd243937749;
          8'd28: tc0 = 28'd243154641;
          8'd29: tc0 = 28'd242379025;
          8'd30: tc0 = 28'd241610787;
          8'd31: tc0 = 28'd240849806;
          8'd32: tc0 = 28'd240095969;
          8'd33: tc0 = 28'd239349168;
          8'd34: tc0 = 28'd238609293;
          8'd35: tc0 = 28'd237876236;
          8'd36: tc0 = 28'd237149895;
          8'd37: tc0 = 28'd236430166;
          8'd38: tc0 = 28'd235716952;
          8'd39: tc0 = 28'd235010152;
          8'd40: tc0 = 28'd234309674;
          8'd41: tc0 = 28'd233615422;
          8'd42: tc0 = 28'd232927304;
          8'd43: tc0 = 28'd232245231;
          8'd44: tc0 = 28'd231569116;
          8'd45: tc0 = 28'd230898871;
          8'd46: tc0 = 28'd230234413;
          8'd47: tc0 = 28'd229575659;
          8'd48: tc0 = 28'd228922525;
          8'd49: tc0 = 28'd228274935;
          8'd50: tc0 = 28'd227632811;
          8'd51: tc0 = 28'd226996075;
          8'd52: tc0 = 28'd226364652;
          8'd53: tc0 = 28'd225738469;
          8'd54: tc0 = 28'd225117453;
          8'd55: tc0 = 28'd224501536;
          8'd56: tc0 = 28'd223890648;
          8'd57: tc0 = 28'd223284718;
          8'd58: tc0 = 28'd222683681;
          8'd59: tc0 = 28'd222087471;
          8'd60: tc0 = 28'd221496025;
          8'd61: tc0 = 28'd220909279;
          8'd62: tc0 = 28'd220327172;
          8'd63: tc0 = 28'd219749643;
          8'd64: tc0 = 28'd219176631;
          8'd65: tc0 = 28'd218608079;
          8'd66: tc0 = 28'd218043929;
          8'd67: tc0 = 28'd217484123;
          8'd68: tc0 = 28'd216928607;
          8'd69: tc0 = 28'd216377326;
          8'd70: tc0 = 28'd215830226;
          8'd71: tc0 = 28'd215287258;
          8'd72: tc0 = 28'd214748365;
          8'd73: tc0 = 28'd214213499;
          8'd74: tc0 = 28'd213682609;
          8'd75: tc0 = 28'd213155647;
          8'd76: tc0 = 28'd212632565;
          8'd77: tc0 = 28'd212113315;
          8'd78: tc0 = 28'd211597850;
          8'd79: tc0 = 28'd211086125;
          8'd80: tc0 = 28'd210578096;
          8'd81: tc0 = 28'd210073716;
          8'd82: tc0 = 28'd209572945;
          8'd83: tc0 = 28'd209075737;
          8'd84: tc0 = 28'd208582050;
          8'd85: tc0 = 28'd208091845;
          8'd86: tc0 = 28'd207605079;
          8'd87: tc0 = 28'd207121714;
          8'd88: tc0 = 28'd206641709;
          8'd89: tc0 = 28'd206165026;
          8'd90: tc0 = 28'd205691628;
          8'd91: tc0 = 28'd205221475;
          8'd92: tc0 = 28'd204754531;
          8'd93: tc0 = 28'd204290760;
          8'd94: tc0 = 28'd203830127;
          8'd95: tc0 = 28'd203372595;
          8'd96: tc0 = 28'd202918131;
          8'd97: tc0 = 28'd202466700;
          8'd98: tc0 = 28'd202018268;
          8'd99: tc0 = 28'd201572803;
          8'd100: tc0 = 28'd201130271;
          8'd101: tc0 = 28'd200690642;
          8'd102: tc0 = 28'd200253883;
          8'd103: tc0 = 28'd199819963;
          8'd104: tc0 = 28'd199388851;
          8'd105: tc0 = 28'd198960517;
          8'd106: tc0 = 28'd198534933;
          8'd107: tc0 = 28'd198112068;
          8'd108: tc0 = 28'd197691894;
          8'd109: tc0 = 28'd197274381;
          8'd110: tc0 = 28'd196859502;
          8'd111: tc0 = 28'd196447231;
          8'd112: tc0 = 28'd196037538;
          8'd113: tc0 = 28'd195630399;
          8'd114: tc0 = 28'd195225785;
          8'd115: tc0 = 28'd194823673;
          8'd116: tc0 = 28'd194424033;
          8'd117: tc0 = 28'd194026844;
          8'd118: tc0 = 28'd193632079;
          8'd119: tc0 = 28'd193239715;
          8'd120: tc0 = 28'd192849724;
          8'd121: tc0 = 28'd192462086;
          8'd122: tc0 = 28'd192076777;
          8'd123: tc0 = 28'd191693772;
          8'd124: tc0 = 28'd191313048;
          8'd125: tc0 = 28'd190934584;
          8'd126: tc0 = 28'd190558359;
          8'd127: tc0 = 28'd190184348;
          8'd128: tc0 = 28'd189812530;
          8'd129: tc0 = 28'd189075391;
          8'd130: tc0 = 28'd188346774;
          8'd131: tc0 = 28'd187626517;
          8'd132: tc0 = 28'd186914459;
          8'd133: tc0 = 28'd186210447;
          8'd134: tc0 = 28'd185514330;
          8'd135: tc0 = 28'd184825963;
          8'd136: tc0 = 28'd184145203;
          8'd137: tc0 = 28'd183471909;
          8'd138: tc0 = 28'd182805947;
          8'd139: tc0 = 28'd182147184;
          8'd140: tc0 = 28'd181495493;
          8'd141: tc0 = 28'd180850747;
          8'd142: tc0 = 28'd180212824;
          8'd143: tc0 = 28'd179581603;
          8'd144: tc0 = 28'd178956969;
          8'd145: tc0 = 28'd178338809;
          8'd146: tc0 = 28'd177727010;
          8'd147: tc0 = 28'd177121466;
          8'd148: tc0 = 28'd176522068;
          8'd149: tc0 = 28'd175928714;
          8'd150: tc0 = 28'd175341304;
          8'd151: tc0 = 28'd174759739;
          8'd152: tc0 = 28'd174183924;
          8'd153: tc0 = 28'd173613762;
          8'd154: tc0 = 28'd173049163;
          8'd155: tc0 = 28'd172490036;
          8'd156: tc0 = 28'd171936294;
          8'd157: tc0 = 28'd171387853;
          8'd158: tc0 = 28'd170844624;
          8'd159: tc0 = 28'd170306530;
          8'd160: tc0 = 28'd169773488;
          8'd161: tc0 = 28'd169245422;
          8'd162: tc0 = 28'd168722250;
          8'd163: tc0 = 28'd168203900;
          8'd164: tc0 = 28'd167690298;
          8'd165: tc0 = 28'd167181374;
          8'd166: tc0 = 28'd166677056;
          8'd167: tc0 = 28'd166177273;
          8'd168: tc0 = 28'd165681960;
          8'd169: tc0 = 28'd165191049;
          8'd170: tc0 = 28'd164704476;
          8'd171: tc0 = 28'd164222179;
          8'd172: tc0 = 28'd163744092;
          8'd173: tc0 = 28'd163270158;
          8'd174: tc0 = 28'd162800314;
          8'd175: tc0 = 28'd162334506;
          8'd176: tc0 = 28'd161872671;
          8'd177: tc0 = 28'd161414755;
          8'd178: tc0 = 28'd160960705;
          8'd179: tc0 = 28'd160510463;
          8'd180: tc0 = 28'd160063980;
          8'd181: tc0 = 28'd159621202;
          8'd182: tc0 = 28'd159182078;
          8'd183: tc0 = 28'd158746559;
          8'd184: tc0 = 28'd158314595;
          8'd185: tc0 = 28'd157886137;
          8'd186: tc0 = 28'd157461141;
          8'd187: tc0 = 28'd157039558;
          8'd188: tc0 = 28'd156621342;
          8'd189: tc0 = 28'd156206450;
          8'd190: tc0 = 28'd155794837;
          8'd191: tc0 = 28'd155386462;
          8'd192: tc0 = 28'd154981282;
          8'd193: tc0 = 28'd154579255;
          8'd194: tc0 = 28'd154180341;
          8'd195: tc0 = 28'd153784499;
          8'd196: tc0 = 28'd153391689;
          8'd197: tc0 = 28'd153001875;
          8'd198: tc0 = 28'd152615017;
          8'd199: tc0 = 28'd152231079;
          8'd200: tc0 = 28'd151850025;
          8'd201: tc0 = 28'd151471817;
          8'd202: tc0 = 28'd151096422;
          8'd203: tc0 = 28'd150723804;
          8'd204: tc0 = 28'd150353929;
          8'd205: tc0 = 28'd149986763;
          8'd206: tc0 = 28'd149622275;
          8'd207: tc0 = 28'd149260431;
          8'd208: tc0 = 28'd148901199;
          8'd209: tc0 = 28'd148544549;
          8'd210: tc0 = 28'd148190451;
          8'd211: tc0 = 28'd147838871;
          8'd212: tc0 = 28'd147489782;
          8'd213: tc0 = 28'd147143155;
          8'd214: tc0 = 28'd146798960;
          8'd215: tc0 = 28'd146457168;
          8'd216: tc0 = 28'd146117754;
          8'd217: tc0 = 28'd145780688;
          8'd218: tc0 = 28'd145445945;
          8'd219: tc0 = 28'd145113496;
          8'd220: tc0 = 28'd144783318;
          8'd221: tc0 = 28'd144455383;
          8'd222: tc0 = 28'd144129665;
          8'd223: tc0 = 28'd143806141;
          8'd224: tc0 = 28'd143484787;
          8'd225: tc0 = 28'd143165577;
          8'd226: tc0 = 28'd142848487;
          8'd227: tc0 = 28'd142533495;
          8'd228: tc0 = 28'd142220579;
          8'd229: tc0 = 28'd141909714;
          8'd230: tc0 = 28'd141600879;
          8'd231: tc0 = 28'd141294051;
          8'd232: tc0 = 28'd140989208;
          8'd233: tc0 = 28'd140686331;
          8'd234: tc0 = 28'd140385397;
          8'd235: tc0 = 28'd140086387;
          8'd236: tc0 = 28'd139789279;
          8'd237: tc0 = 28'd139494052;
          8'd238: tc0 = 28'd139200689;
          8'd239: tc0 = 28'd138909169;
          8'd240: tc0 = 28'd138619473;
          8'd241: tc0 = 28'd138331583;
          8'd242: tc0 = 28'd138045478;
          8'd243: tc0 = 28'd137761140;
          8'd244: tc0 = 28'd137478552;
          8'd245: tc0 = 28'd137197698;
          8'd246: tc0 = 28'd136918556;
          8'd247: tc0 = 28'd136641112;
          8'd248: tc0 = 28'd136365348;
          8'd249: tc0 = 28'd136091246;
          8'd250: tc0 = 28'd135818791;
          8'd251: tc0 = 28'd135547965;
          8'd252: tc0 = 28'd135278754;
          8'd253: tc0 = 28'd135011140;
          8'd254: tc0 = 28'd134745108;
          8'd255: tc0 = 28'd134480642;
          default: tc0 = 28'd0;
        endcase
      endfunction
      function automatic [18:0] tc1(input [7:0] h);
        case (h)
          8'd0: tc1 = 19'd524275;
          8'd1: tc1 = 19'd518191;
          8'd2: tc1 = 19'd512224;
          8'd3: tc1 = 19'd506370;
          8'd4: tc1 = 19'd500627;
          8'd5: tc1 = 19'd494992;
          8'd6: tc1 = 19'd489461;
          8'd7: tc1 = 19'd484033;
          8'd8: tc1 = 19'd478704;
          8'd9: tc1 = 19'd473473;
          8'd10: tc1 = 19'd468336;
          8'd11: tc1 = 19'd463291;
          8'd12: tc1 = 19'd458336;
          8'd13: tc1 = 19'd453469;
          8'd14: tc1 = 19'd448687;
          8'd15: tc1 = 19'd443989;
          8'd16: tc1 = 19'd439372;
          8'd17: tc1 = 19'd434835;
          8'd18: tc1 = 19'd430375;
          8'd19: tc1 = 19'd425991;
          8'd20: tc1 = 19'd421681;
          8'd21: tc1 = 19'd417444;
          8'd22: tc1 = 19'd413276;
          8'd23: tc1 = 19'd409177;
          8'd24: tc1 = 19'd405147;
          8'd25: tc1 = 19'd401181;
          8'd26: tc1 = 19'd397280;
          8'd27: tc1 = 19'd393441;
          8'd28: tc1 = 19'd389665;
          8'd29: tc1 = 19'd385947;
          8'd30: tc1 = 19'd382290;
          8'd31: tc1 = 19'd378689;
          8'd32: tc1 = 19'd375144;
          8'd33: tc1 = 19'd371654;
          8'd34: tc1 = 19'd368218;
          8'd35: tc1 = 19'd364835;
          8'd36: tc1 = 19'd361503;
          8'd37: tc1 = 19'd358222;
          8'd38: tc1 = 19'd354990;
          8'd39: tc1 = 19'd351806;
          8'd40: tc1 = 19'd348670;
          8'd41: tc1 = 19'd345580;
          8'd42: tc1 = 19'd342535;
          8'd43: tc1 = 19'd339535;
          8'd44: tc1 = 19'd336578;
          8'd45: tc1 = 19'd333664;
          8'd46: tc1 = 19'd330792;
          8'd47: tc1 = 19'd327961;
          8'd48: tc1 = 19'd325170;
          8'd49: tc1 = 19'd322418;
          8'd50: tc1 = 19'd319705;
          8'd51: tc1 = 19'd317030;
          8'd52: tc1 = 19'd314392;
          8'd53: tc1 = 19'd311790;
          8'd54: tc1 = 19'd309223;
          8'd55: tc1 = 19'd306692;
          8'd56: tc1 = 19'd304196;
          8'd57: tc1 = 19'd301733;
          8'd58: tc1 = 19'd299303;
          8'd59: tc1 = 19'd296905;
          8'd60: tc1 = 19'd294539;
          8'd61: tc1 = 19'd292205;
          8'd62: tc1 = 19'd289901;
          8'd63: tc1 = 19'd287627;
          8'd64: tc1 = 19'd285383;
          8'd65: tc1 = 19'd283168;
          8'd66: tc1 = 19'd280982;
          8'd67: tc1 = 19'd278823;
          8'd68: tc1 = 19'd276692;
          8'd69: tc1 = 19'd274588;
          8'd70: tc1 = 19'd272510;
          8'd71: tc1 = 19'd270459;
          8'd72: tc1 = 19'd268433;
          8'd73: tc1 = 19'd266432;
          8'd74: tc1 = 19'd264456;
          8'd75: tc1 = 19'd262504;
          8'd76: tc1 = 19'd260576;
          8'd77: tc1 = 19'd258672;
          8'd78: tc1 = 19'd256791;
          8'd79: tc1 = 19'd254932;
          8'd80: tc1 = 19'd253096;
          8'd81: tc1 = 19'd251282;
          8'd82: tc1 = 19'd249490;
          8'd83: tc1 = 19'd247718;
          8'd84: tc1 = 19'd245967;
          8'd85: tc1 = 19'd244237;
          8'd86: tc1 = 19'd242527;
          8'd87: tc1 = 19'd240837;
          8'd88: tc1 = 19'd239166;
          8'd89: tc1 = 19'd237515;
          8'd90: tc1 = 19'd235883;
          8'd91: tc1 = 19'd234269;
          8'd92: tc1 = 19'd232673;
          8'd93: tc1 = 19'd231096;
          8'd94: tc1 = 19'd229536;
          8'd95: tc1 = 19'd227994;
          8'd96: tc1 = 19'd226469;
          8'd97: tc1 = 19'd224961;
          8'd98: tc1 = 19'd223470;
          8'd99: tc1 = 19'd221995;
          8'd100: tc1 = 19'd220536;
          8'd101: tc1 = 19'd219093;
          8'd102: tc1 = 19'd217666;
          8'd103: tc1 = 19'd216254;
          8'd104: tc1 = 19'd214857;
          8'd105: tc1 = 19'd213475;
          8'd106: tc1 = 19'd212108;
          8'd107: tc1 = 19'd210756;
          8'd108: tc1 = 19'd209418;
          8'd109: tc1 = 19'd208094;
          8'd110: tc1 = 19'd206783;
          8'd111: tc1 = 19'd205487;
          8'd112: tc1 = 19'd204204;
          8'd113: tc1 = 19'd202935;
          8'd114: tc1 = 19'd201678;
          8'd115: tc1 = 19'd200435;
          8'd116: tc1 = 19'd199203;
          8'd117: tc1 = 19'd197985;
          8'd118: tc1 = 19'd196779;
          8'd119: tc1 = 19'd195586;
          8'd120: tc1 = 19'd194404;
          8'd121: tc1 = 19'd193234;
          8'd122: tc1 = 19'd192076;
          8'd123: tc1 = 19'd190929;
          8'd124: tc1 = 19'd189793;
          8'd125: tc1 = 19'd188669;
          8'd126: tc1 = 19'd187556;
          8'd127: tc1 = 19'd186454;
          8'd128: tc1 = 19'd370719;
          8'd129: tc1 = 19'd366417;
          8'd130: tc1 = 19'd362197;
          8'd131: tc1 = 19'd358058;
          8'd132: tc1 = 19'd353997;
          8'd133: tc1 = 19'd350012;
          8'd134: tc1 = 19'd346101;
          8'd135: tc1 = 19'd342263;
          8'd136: tc1 = 19'd338495;
          8'd137: tc1 = 19'd334796;
          8'd138: tc1 = 19'd331163;
          8'd139: tc1 = 19'd327596;
          8'd140: tc1 = 19'd324093;
          8'd141: tc1 = 19'd320651;
          8'd142: tc1 = 19'd317270;
          8'd143: tc1 = 19'd313948;
          8'd144: tc1 = 19'd310683;
          8'd145: tc1 = 19'd307475;
          8'd146: tc1 = 19'd304321;
          8'd147: tc1 = 19'd301222;
          8'd148: tc1 = 19'd298174;
          8'd149: tc1 = 19'd295177;
          8'd150: tc1 = 19'd292230;
          8'd151: tc1 = 19'd289332;
          8'd152: tc1 = 19'd286482;
          8'd153: tc1 = 19'd283678;
          8'd154: tc1 = 19'd280919;
          8'd155: tc1 = 19'd278205;
          8'd156: tc1 = 19'd275534;
          8'd157: tc1 = 19'd272906;
          8'd158: tc1 = 19'd270319;
          8'd159: tc1 = 19'd267773;
          8'd160: tc1 = 19'd265267;
          8'd161: tc1 = 19'd262800;
          8'd162: tc1 = 19'd260370;
          8'd163: tc1 = 19'd257978;
          8'd164: tc1 = 19'd255621;
          8'd165: tc1 = 19'd253301;
          8'd166: tc1 = 19'd251016;
          8'd167: tc1 = 19'd248765;
          8'd168: tc1 = 19'd246547;
          8'd169: tc1 = 19'd244362;
          8'd170: tc1 = 19'd242209;
          8'd171: tc1 = 19'd240088;
          8'd172: tc1 = 19'd237997;
          8'd173: tc1 = 19'd235936;
          8'd174: tc1 = 19'd233905;
          8'd175: tc1 = 19'd231904;
          8'd176: tc1 = 19'd229930;
          8'd177: tc1 = 19'd227984;
          8'd178: tc1 = 19'd226066;
          8'd179: tc1 = 19'd224174;
          8'd180: tc1 = 19'd222308;
          8'd181: tc1 = 19'd220469;
          8'd182: tc1 = 19'd218654;
          8'd183: tc1 = 19'd216865;
          8'd184: tc1 = 19'd215099;
          8'd185: tc1 = 19'd213357;
          8'd186: tc1 = 19'd211639;
          8'd187: tc1 = 19'd209944;
          8'd188: tc1 = 19'd208271;
          8'd189: tc1 = 19'd206620;
          8'd190: tc1 = 19'd204991;
          8'd191: tc1 = 19'd203383;
          8'd192: tc1 = 19'd201796;
          8'd193: tc1 = 19'd200230;
          8'd194: tc1 = 19'd198684;
          8'd195: tc1 = 19'd197158;
          8'd196: tc1 = 19'd195651;
          8'd197: tc1 = 19'd194163;
          8'd198: tc1 = 19'd192694;
          8'd199: tc1 = 19'd191243;
          8'd200: tc1 = 19'd189811;
          8'd201: tc1 = 19'd188396;
          8'd202: tc1 = 19'd186999;
          8'd203: tc1 = 19'd185619;
          8'd204: tc1 = 19'd184256;
          8'd205: tc1 = 19'd182909;
          8'd206: tc1 = 19'd181579;
          8'd207: tc1 = 19'd180264;
          8'd208: tc1 = 19'd178966;
          8'd209: tc1 = 19'd177683;
          8'd210: tc1 = 19'd176416;
          8'd211: tc1 = 19'd175163;
          8'd212: tc1 = 19'd173925;
          8'd213: tc1 = 19'd172702;
          8'd214: tc1 = 19'd171493;
          8'd215: tc1 = 19'd170297;
          8'd216: tc1 = 19'd169116;
          8'd217: tc1 = 19'd167948;
          8'd218: tc1 = 19'd166794;
          8'd219: tc1 = 19'd165653;
          8'd220: tc1 = 19'd164525;
          8'd221: tc1 = 19'd163410;
          8'd222: tc1 = 19'd162307;
          8'd223: tc1 = 19'd161216;
          8'd224: tc1 = 19'd160138;
          8'd225: tc1 = 19'd159072;
          8'd226: tc1 = 19'd158017;
          8'd227: tc1 = 19'd156974;
          8'd228: tc1 = 19'd155942;
          8'd229: tc1 = 19'd154922;
          8'd230: tc1 = 19'd153913;
          8'd231: tc1 = 19'd152915;
          8'd232: tc1 = 19'd151927;
          8'd233: tc1 = 19'd150950;
          8'd234: tc1 = 19'd149983;
          8'd235: tc1 = 19'd149027;
          8'd236: tc1 = 19'd148081;
          8'd237: tc1 = 19'd147144;
          8'd238: tc1 = 19'd146218;
          8'd239: tc1 = 19'd145301;
          8'd240: tc1 = 19'd144394;
          8'd241: tc1 = 19'd143497;
          8'd242: tc1 = 19'd142608;
          8'd243: tc1 = 19'd141728;
          8'd244: tc1 = 19'd140858;
          8'd245: tc1 = 19'd139997;
          8'd246: tc1 = 19'd139144;
          8'd247: tc1 = 19'd138300;
          8'd248: tc1 = 19'd137464;
          8'd249: tc1 = 19'd136637;
          8'd250: tc1 = 19'd135818;
          8'd251: tc1 = 19'd135007;
          8'd252: tc1 = 19'd134204;
          8'd253: tc1 = 19'd133409;
          8'd254: tc1 = 19'd132622;
          8'd255: tc1 = 19'd131843;
          default: tc1 = 19'd0;
        endcase
      endfunction
      function automatic [12:0] tc2(input [7:0] h);
        case (h)
          8'd0: tc2 = 13'd6084;
          8'd1: tc2 = 13'd5968;
          8'd2: tc2 = 13'd5854;
          8'd3: tc2 = 13'd5743;
          8'd4: tc2 = 13'd5636;
          8'd5: tc2 = 13'd5531;
          8'd6: tc2 = 13'd5428;
          8'd7: tc2 = 13'd5329;
          8'd8: tc2 = 13'd5232;
          8'd9: tc2 = 13'd5137;
          8'd10: tc2 = 13'd5045;
          8'd11: tc2 = 13'd4955;
          8'd12: tc2 = 13'd4867;
          8'd13: tc2 = 13'd4782;
          8'd14: tc2 = 13'd4698;
          8'd15: tc2 = 13'd4617;
          8'd16: tc2 = 13'd4537;
          8'd17: tc2 = 13'd4460;
          8'd18: tc2 = 13'd4384;
          8'd19: tc2 = 13'd4310;
          8'd20: tc2 = 13'd4238;
          8'd21: tc2 = 13'd4168;
          8'd22: tc2 = 13'd4099;
          8'd23: tc2 = 13'd4031;
          8'd24: tc2 = 13'd3966;
          8'd25: tc2 = 13'd3901;
          8'd26: tc2 = 13'd3838;
          8'd27: tc2 = 13'd3777;
          8'd28: tc2 = 13'd3717;
          8'd29: tc2 = 13'd3658;
          8'd30: tc2 = 13'd3601;
          8'd31: tc2 = 13'd3545;
          8'd32: tc2 = 13'd3490;
          8'd33: tc2 = 13'd3436;
          8'd34: tc2 = 13'd3383;
          8'd35: tc2 = 13'd3332;
          8'd36: tc2 = 13'd3281;
          8'd37: tc2 = 13'd3232;
          8'd38: tc2 = 13'd3184;
          8'd39: tc2 = 13'd3136;
          8'd40: tc2 = 13'd3090;
          8'd41: tc2 = 13'd3045;
          8'd42: tc2 = 13'd3000;
          8'd43: tc2 = 13'd2957;
          8'd44: tc2 = 13'd2914;
          8'd45: tc2 = 13'd2872;
          8'd46: tc2 = 13'd2831;
          8'd47: tc2 = 13'd2791;
          8'd48: tc2 = 13'd2752;
          8'd49: tc2 = 13'd2713;
          8'd50: tc2 = 13'd2675;
          8'd51: tc2 = 13'd2638;
          8'd52: tc2 = 13'd2602;
          8'd53: tc2 = 13'd2566;
          8'd54: tc2 = 13'd2531;
          8'd55: tc2 = 13'd2497;
          8'd56: tc2 = 13'd2463;
          8'd57: tc2 = 13'd2430;
          8'd58: tc2 = 13'd2398;
          8'd59: tc2 = 13'd2366;
          8'd60: tc2 = 13'd2335;
          8'd61: tc2 = 13'd2304;
          8'd62: tc2 = 13'd2274;
          8'd63: tc2 = 13'd2244;
          8'd64: tc2 = 13'd2215;
          8'd65: tc2 = 13'd2187;
          8'd66: tc2 = 13'd2159;
          8'd67: tc2 = 13'd2131;
          8'd68: tc2 = 13'd2104;
          8'd69: tc2 = 13'd2078;
          8'd70: tc2 = 13'd2052;
          8'd71: tc2 = 13'd2026;
          8'd72: tc2 = 13'd2001;
          8'd73: tc2 = 13'd1976;
          8'd74: tc2 = 13'd1952;
          8'd75: tc2 = 13'd1928;
          8'd76: tc2 = 13'd1904;
          8'd77: tc2 = 13'd1881;
          8'd78: tc2 = 13'd1859;
          8'd79: tc2 = 13'd1836;
          8'd80: tc2 = 13'd1814;
          8'd81: tc2 = 13'd1793;
          8'd82: tc2 = 13'd1772;
          8'd83: tc2 = 13'd1751;
          8'd84: tc2 = 13'd1730;
          8'd85: tc2 = 13'd1710;
          8'd86: tc2 = 13'd1690;
          8'd87: tc2 = 13'd1671;
          8'd88: tc2 = 13'd1651;
          8'd89: tc2 = 13'd1632;
          8'd90: tc2 = 13'd1614;
          8'd91: tc2 = 13'd1595;
          8'd92: tc2 = 13'd1577;
          8'd93: tc2 = 13'd1560;
          8'd94: tc2 = 13'd1542;
          8'd95: tc2 = 13'd1525;
          8'd96: tc2 = 13'd1508;
          8'd97: tc2 = 13'd1491;
          8'd98: tc2 = 13'd1475;
          8'd99: tc2 = 13'd1459;
          8'd100: tc2 = 13'd1443;
          8'd101: tc2 = 13'd1427;
          8'd102: tc2 = 13'd1412;
          8'd103: tc2 = 13'd1397;
          8'd104: tc2 = 13'd1382;
          8'd105: tc2 = 13'd1367;
          8'd106: tc2 = 13'd1352;
          8'd107: tc2 = 13'd1338;
          8'd108: tc2 = 13'd1324;
          8'd109: tc2 = 13'd1310;
          8'd110: tc2 = 13'd1296;
          8'd111: tc2 = 13'd1283;
          8'd112: tc2 = 13'd1270;
          8'd113: tc2 = 13'd1257;
          8'd114: tc2 = 13'd1244;
          8'd115: tc2 = 13'd1231;
          8'd116: tc2 = 13'd1218;
          8'd117: tc2 = 13'd1206;
          8'd118: tc2 = 13'd1194;
          8'd119: tc2 = 13'd1182;
          8'd120: tc2 = 13'd1170;
          8'd121: tc2 = 13'd1158;
          8'd122: tc2 = 13'd1147;
          8'd123: tc2 = 13'd1135;
          8'd124: tc2 = 13'd1124;
          8'd125: tc2 = 13'd1113;
          8'd126: tc2 = 13'd1102;
          8'd127: tc2 = 13'd1091;
          8'd128: tc2 = 13'd4302;
          8'd129: tc2 = 13'd4220;
          8'd130: tc2 = 13'd4139;
          8'd131: tc2 = 13'd4061;
          8'd132: tc2 = 13'd3985;
          8'd133: tc2 = 13'd3911;
          8'd134: tc2 = 13'd3838;
          8'd135: tc2 = 13'd3768;
          8'd136: tc2 = 13'd3699;
          8'd137: tc2 = 13'd3633;
          8'd138: tc2 = 13'd3567;
          8'd139: tc2 = 13'd3504;
          8'd140: tc2 = 13'd3442;
          8'd141: tc2 = 13'd3381;
          8'd142: tc2 = 13'd3322;
          8'd143: tc2 = 13'd3265;
          8'd144: tc2 = 13'd3208;
          8'd145: tc2 = 13'd3154;
          8'd146: tc2 = 13'd3100;
          8'd147: tc2 = 13'd3048;
          8'd148: tc2 = 13'd2997;
          8'd149: tc2 = 13'd2947;
          8'd150: tc2 = 13'd2898;
          8'd151: tc2 = 13'd2851;
          8'd152: tc2 = 13'd2804;
          8'd153: tc2 = 13'd2759;
          8'd154: tc2 = 13'd2714;
          8'd155: tc2 = 13'd2671;
          8'd156: tc2 = 13'd2628;
          8'd157: tc2 = 13'd2587;
          8'd158: tc2 = 13'd2546;
          8'd159: tc2 = 13'd2506;
          8'd160: tc2 = 13'd2468;
          8'd161: tc2 = 13'd2430;
          8'd162: tc2 = 13'd2392;
          8'd163: tc2 = 13'd2356;
          8'd164: tc2 = 13'd2320;
          8'd165: tc2 = 13'd2285;
          8'd166: tc2 = 13'd2251;
          8'd167: tc2 = 13'd2218;
          8'd168: tc2 = 13'd2185;
          8'd169: tc2 = 13'd2153;
          8'd170: tc2 = 13'd2122;
          8'd171: tc2 = 13'd2091;
          8'd172: tc2 = 13'd2061;
          8'd173: tc2 = 13'd2031;
          8'd174: tc2 = 13'd2002;
          8'd175: tc2 = 13'd1974;
          8'd176: tc2 = 13'd1946;
          8'd177: tc2 = 13'd1919;
          8'd178: tc2 = 13'd1892;
          8'd179: tc2 = 13'd1866;
          8'd180: tc2 = 13'd1840;
          8'd181: tc2 = 13'd1815;
          8'd182: tc2 = 13'd1790;
          8'd183: tc2 = 13'd1766;
          8'd184: tc2 = 13'd1742;
          8'd185: tc2 = 13'd1718;
          8'd186: tc2 = 13'd1695;
          8'd187: tc2 = 13'd1673;
          8'd188: tc2 = 13'd1651;
          8'd189: tc2 = 13'd1629;
          8'd190: tc2 = 13'd1608;
          8'd191: tc2 = 13'd1587;
          8'd192: tc2 = 13'd1566;
          8'd193: tc2 = 13'd1546;
          8'd194: tc2 = 13'd1526;
          8'd195: tc2 = 13'd1507;
          8'd196: tc2 = 13'd1488;
          8'd197: tc2 = 13'd1469;
          8'd198: tc2 = 13'd1451;
          8'd199: tc2 = 13'd1433;
          8'd200: tc2 = 13'd1415;
          8'd201: tc2 = 13'd1397;
          8'd202: tc2 = 13'd1380;
          8'd203: tc2 = 13'd1363;
          8'd204: tc2 = 13'd1347;
          8'd205: tc2 = 13'd1330;
          8'd206: tc2 = 13'd1314;
          8'd207: tc2 = 13'd1298;
          8'd208: tc2 = 13'd1283;
          8'd209: tc2 = 13'd1268;
          8'd210: tc2 = 13'd1253;
          8'd211: tc2 = 13'd1238;
          8'd212: tc2 = 13'd1223;
          8'd213: tc2 = 13'd1209;
          8'd214: tc2 = 13'd1195;
          8'd215: tc2 = 13'd1181;
          8'd216: tc2 = 13'd1168;
          8'd217: tc2 = 13'd1154;
          8'd218: tc2 = 13'd1141;
          8'd219: tc2 = 13'd1128;
          8'd220: tc2 = 13'd1115;
          8'd221: tc2 = 13'd1103;
          8'd222: tc2 = 13'd1091;
          8'd223: tc2 = 13'd1078;
          8'd224: tc2 = 13'd1066;
          8'd225: tc2 = 13'd1055;
          8'd226: tc2 = 13'd1043;
          8'd227: tc2 = 13'd1032;
          8'd228: tc2 = 13'd1020;
          8'd229: tc2 = 13'd1009;
          8'd230: tc2 = 13'd998;
          8'd231: tc2 = 13'd988;
          8'd232: tc2 = 13'd977;
          8'd233: tc2 = 13'd967;
          8'd234: tc2 = 13'd956;
          8'd235: tc2 = 13'd946;
          8'd236: tc2 = 13'd936;
          8'd237: tc2 = 13'd926;
          8'd238: tc2 = 13'd917;
          8'd239: tc2 = 13'd907;
          8'd240: tc2 = 13'd898;
          8'd241: tc2 = 13'd889;
          8'd242: tc2 = 13'd879;
          8'd243: tc2 = 13'd870;
          8'd244: tc2 = 13'd862;
          8'd245: tc2 = 13'd853;
          8'd246: tc2 = 13'd844;
          8'd247: tc2 = 13'd836;
          8'd248: tc2 = 13'd827;
          8'd249: tc2 = 13'd819;
          8'd250: tc2 = 13'd811;
          8'd251: tc2 = 13'd803;
          8'd252: tc2 = 13'd795;
          8'd253: tc2 = 13'd787;
          8'd254: tc2 = 13'd779;
          8'd255: tc2 = 13'd772;
          default: tc2 = 13'd0;
        endcase
      endfunction
      wire [7:0]  h  = {odd, mn[22:16]};
      wire [15:0] dx = mn[15:0];
      wire [23:0] dq = dx[15:4] * dx[15:4];
      wire [14:0] pq = dq[23:9];
      // c0 2^15 - c1 dx + c2 pq + 2^17 as one sum (one compressor tree), fraction bits 18; c = round(u)
      wire [27:0] k0 = tc0(h);
      wire [18:0] k1 = tc1(h);
      wire [12:0] k2 = tc2(h);
      wire [44:0] s = {k0, 15'b0} - (({45{dx[0]}} & ({26'd0, k1} << 0) & 45'h1fffffffe000)
          + ({45{dx[1]}} & ({26'd0, k1} << 1) & 45'h1fffffffe000)
          + ({45{dx[2]}} & ({26'd0, k1} << 2) & 45'h1fffffffe000)
          + ({45{dx[3]}} & ({26'd0, k1} << 3) & 45'h1fffffffe000)
          + ({45{dx[4]}} & ({26'd0, k1} << 4) & 45'h1fffffffe000)
          + ({45{dx[5]}} & ({26'd0, k1} << 5) & 45'h1fffffffe000)
          + ({45{dx[6]}} & ({26'd0, k1} << 6) & 45'h1fffffffe000)
          + ({45{dx[7]}} & ({26'd0, k1} << 7) & 45'h1fffffffe000)
          + ({45{dx[8]}} & ({26'd0, k1} << 8) & 45'h1fffffffe000)
          + ({45{dx[9]}} & ({26'd0, k1} << 9) & 45'h1fffffffe000)
          + ({45{dx[10]}} & ({26'd0, k1} << 10) & 45'h1fffffffe000)
          + ({45{dx[11]}} & ({26'd0, k1} << 11) & 45'h1fffffffe000)
          + ({45{dx[12]}} & ({26'd0, k1} << 12) & 45'h1fffffffe000)
          + ({45{dx[13]}} & ({26'd0, k1} << 13) & 45'h1fffffffe000)
          + ({45{dx[14]}} & ({26'd0, k1} << 14) & 45'h1fffffffe000)
          + ({45{dx[15]}} & ({26'd0, k1} << 15) & 45'h1fffffffe000)) + (({45{pq[1]}} & ({32'd0, k2} << 1) & 45'h1fffffffe000)
          + ({45{pq[2]}} & ({32'd0, k2} << 2) & 45'h1fffffffe000)
          + ({45{pq[3]}} & ({32'd0, k2} << 3) & 45'h1fffffffe000)
          + ({45{pq[4]}} & ({32'd0, k2} << 4) & 45'h1fffffffe000)
          + ({45{pq[5]}} & ({32'd0, k2} << 5) & 45'h1fffffffe000)
          + ({45{pq[6]}} & ({32'd0, k2} << 6) & 45'h1fffffffe000)
          + ({45{pq[7]}} & ({32'd0, k2} << 7) & 45'h1fffffffe000)
          + ({45{pq[8]}} & ({32'd0, k2} << 8) & 45'h1fffffffe000)
          + ({45{pq[9]}} & ({32'd0, k2} << 9) & 45'h1fffffffe000)
          + ({45{pq[10]}} & ({32'd0, k2} << 10) & 45'h1fffffffe000)
          + ({45{pq[11]}} & ({32'd0, k2} << 11) & 45'h1fffffffe000)
          + ({45{pq[12]}} & ({32'd0, k2} << 12) & 45'h1fffffffe000)
          + ({45{pq[13]}} & ({32'd0, k2} << 13) & 45'h1fffffffe000)
          + ({45{pq[14]}} & ({32'd0, k2} << 14) & 45'h1fffffffe000)) + 45'd131072;
      assign c = s[43:18];
      localparam integer TT = 20;                  // exact test: product columns below 2^TT left out
      localparam integer DB = 50;                  // exact test: residual bits
      // ---- end of the generated table
      // exact decision: d = c^2 mn - 2^(73-j), |d| < 2^(DB-1), is the low DB bits of (c^2 mod 2^DB) mn
      // c = 2^25 (c[25]) only near x = 1: then u < c unless exact. Otherwise c < 2^25: folded square of {1, c[23:0]}
      // (row i = c_i 2^2i (1 + sum_{k>i} c_k 2^(k-i+1))), summed as one expression
      wire [24:0] cl = {1'b1, c[23:0]};                 // c in [2^24, 2^25) here
      wire [49:0] sq [0:25];
      assign sq[0] = 50'd0;
      genvar gi;
      for (gi = 0; gi < 25; gi = gi + 1) begin : g_sq
        wire [26:0] rw = (((({2'b00, cl}) >> (gi + 1)) << 2) | 27'd1) & {27{cl[gi]}};
        assign sq[gi+1] = sq[gi] + ({23'd0, rw} << (2 * gi));
      end
      // w = c^2 mn mod 2^DB without the partial-product bits below 2^TT: leaving them out changes the sign of d for
      // no input (checked exhaustively by the generator), so w[DB-1] is the exact sign
      wire [23:0]   mm = {1'b1, mn[22:0]};
      wire [DB-1:0] cs = sq[25][DB-1:0];
      wire [DB-1:0] pr [0:24];
      assign pr[0] = {DB{1'b0}};
      for (gi = 0; gi < 24; gi = gi + 1) begin : g_pr
        wire [DB-1:0] rw = (cs << gi) & ~(({{(DB-1){1'b0}}, 1'b1} << TT) - {{(DB-1){1'b0}}, 1'b1});
        assign pr[gi+1] = pr[gi] + (mm[gi] ? rw : {DB{1'b0}});
      end
      wire [DB-1:0] w  = pr[24];
      wire        ex = p2 & ~odd;                    // m = 1, k even: u = 2^25 exactly (c = u, d = 0)
      wire        gt = c[25] ? ~ex : ~w[DB-1];       // c > u
      wire [25:0] G  = c - {25'd0, gt};               // floor(u): 2^24 < G < 2^25, or 2^25 when ex
      wire [EW-1:0] E = BIAS - e2 - {{(EW-1){1'b0}}, ~(odd | ex)};
      cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(P+1), .EW(EW), .NOEXC(NOEXC)) u_rnd (
        .s(1'b0), .E(E), .M({1'b1, G[23:0]}), .st(~ex), .rnd(rnd),
        .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));
    end else begin : g_div
      // T = floor(2^K / m), m = mn / 2^(P-1); a = 0 would leave the divisor
      // without its MSB (a special case below). T is used as the divider's digit
      // vectors, T = Tp - Tn - Twn, without their carry-propagate conversion.
      wire [K:0] Tp, Tn;
      wire       qst, Twn;
      cip_fp_divq #(.P(P), .K(K), .OV(DOV)) u_q (.x({1'b1, {(P-1){1'b0}}}),
                                       .y(za ? {1'b1, {(P-1){1'b0}}} : mn), .q(), .st(qst),
                                       .qp_o(Tp), .qn_o(Tn), .wn_o(Twn));
      // root = isqrt(rad), rad = 4T (k odd, in (2^(K+1), 2^(K+2)]) or 8T (k
      // even, in [2^(K+2), 2^(K+3)]), by the SRT root of a normalized radicand on
      // K+3 bits, so the root has one or two extra low bits, which also count as
      // remainder (floor(r2 / 4) = floor(sqrt(T / 2)) for k even). The one
      // radicand that does not fit (k even, T = 2^K, i.e. a power of two) has the
      // exact root 2^N. The radicand goes to the root as two words,
      // rad = xs + xc - 2^(K+4): xs = Tp << sh and xc = the complement of
      // Tn << sh above bit sh, each with ~Twn at bit sh - 1 (sh = 2 / 3), so
      // the root rows run as the quotient digits arrive (cip_fp_isqrt_sd).
      wire [K+3:0]  xs  = odd ? {1'b0, Tp, ~Twn, 1'b0} : {Tp, ~Twn, 2'b00};
      wire [K+3:0]  xc  = odd ? {1'b1, ~Tn, ~Twn, 1'b0} : {~Tn, ~Twn, 2'b00};
      wire [N+1:0]  r2;
      wire          rs2;
      cip_fp_isqrt_sd #(.W(K + 3), .OV(ROV)) u_sq (.xs(xs), .xc(xc), .root(r2), .st(rs2));
      wire [N:0]    root = (~odd & p2) ? {1'b1, {N{1'b0}}} : odd ? r2[N+1:1] : {1'b0, r2[N+1:2]};
      wire          rst  = (~odd & p2) ? 1'b0 : (rs2 | r2[0] | (~odd & r2[1]));
      wire st = qst | rst;

      // value = root / 2^N * 2^(-e2), e2 = (k + odd) / 2
      wire          top = root[N];
      wire [N:0]    M   = top ? root : {root[N-1:0], 1'b0};
      wire [EW-1:0] E   = BIAS - e2 - {{(EW-1){1'b0}}, ~top};

      cip_fp_rnd #(.sig_width(sig_width), .exp_width(exp_width), .MW(N+1), .EW(EW), .NOEXC(NOEXC)) u_rnd (
        .s(1'b0), .E(E), .M(M), .st(st), .rnd(rnd),
        .z(zr), .huge(hg), .tiny(tn), .inexact(ix), .zero(zf), .inf(nf));
    end
  endgenerate

  wire neg   = sa & ~za & ~na;
  wire nan_o = na | neg;
  wire inv   = qa | neg;
  wire dz    = ~nan_o & za;                          // +-0 -> +inf
  wire zer_o = ~nan_o & ia;                          // +inf -> +0
  wire [W-1:0] qnan = {1'b0, {exp_width{1'b1}}, 1'b1, {(sig_width-1){1'b0}}};
  assign z = nan_o ? qnan
           : dz    ? {1'b0, {exp_width{1'b1}}, {sig_width{1'b0}}}
           : zer_o ? {W{1'b0}}
           : zr;
  wire spec = nan_o | dz | zer_o;
  assign status = {dz, 1'b0, ~spec & ix, ~spec & hg, ~spec & tn, inv,
                   dz | (~spec & nf), zer_o | (~spec & zf)};
endmodule
