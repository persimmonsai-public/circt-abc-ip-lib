"""ChipWare wrappers for the datapath family (doc/families/dp.md).

Same format as the table in ../gen_cw.py: CW name -> (CW params, DW block,
DW param map, ports), a port being (dir, width expression in CW params, CW
name, DW name). Interfaces and defaults: the chisel-chipware interface
tables (Apache-2.0). Where a table gives no default (CW_mult_pipe, rotate
amounts) the DesignWare template's default is used.
"""
ONE = "1"

_SEQ = "rst_mode=0, input_mode=1, output_mode=1, early_start=0"
_SEQ_MAP = {p: p for p in ("num_cyc", "rst_mode", "input_mode", "output_mode", "early_start")}
_HS = [("input", ONE, p, p) for p in ("clk", "rst_n", "hold", "start")]
_PIPE = "stall_mode=1, rst_mode=1, op_iso_mode=0"
_PIPE_MAP = {p: p for p in ("num_stages", "stall_mode", "rst_mode", "op_iso_mode")}
_PCLK = [("input", ONE, p, p) for p in ("clk", "rst_n", "en")]


def _same(names):
    return {p: p for p in names}


T = {
    # ---- multi-cycle
    "CW_mult_seq": (f"a_width=3, b_width=3, tc_mode=0, num_cyc=3, {_SEQ}", "DW_mult_seq",
                    {"a_width": "a_width", "b_width": "b_width", "tc_mode": "tc_mode", **_SEQ_MAP},
                    _HS + [("input", "a_width", "a", "a"), ("input", "b_width", "b", "b"),
                           ("output", ONE, "complete", "complete"),
                           ("output", "(a_width+b_width)", "product", "product")]),
    "CW_div_seq": (f"a_width=3, b_width=3, tc_mode=0, num_cyc=3, {_SEQ}", "DW_div_seq",
                   {"a_width": "a_width", "b_width": "b_width", "tc_mode": "tc_mode", **_SEQ_MAP},
                   _HS + [("input", "a_width", "a", "a"), ("input", "b_width", "b", "b"),
                          ("output", ONE, "complete", "complete"), ("output", ONE, "divide_by_0", "divide_by_0"),
                          ("output", "a_width", "quotient", "quotient"),
                          ("output", "b_width", "remainder", "remainder")]),
    "CW_sqrt_seq": (f"width=6, tc_mode=0, num_cyc=3, {_SEQ}", "DW_sqrt_seq",
                    {"width": "width", "tc_mode": "tc_mode", **_SEQ_MAP},
                    _HS + [("input", "width", "a", "a"), ("output", ONE, "complete", "complete"),
                           ("output", "((width+1)/2)", "root", "root")]),
    # ---- pipeline register (CW_pl_reg defaults: width=1, stages=1)
    "CW_pl_reg": ("width=1, in_reg=0, stages=1, out_reg=0, rst_mode=0", "DW_pl_reg",
                  _same(("width", "in_reg", "stages", "out_reg", "rst_mode")),
                  [("input", ONE, "clk", "clk"), ("input", ONE, "rst_n", "rst_n"),
                   ("input", "(stages-1+in_reg+out_reg)", "enable", "enable"),
                   ("input", "width", "data_in", "data_in"), ("output", "width", "data_out", "data_out")]),
    # ---- shadow register (CW_shad_reg default bld_shad_reg=0)
    "CW_shad_reg": ("width=8, bld_shad_reg=0", "DW04_shad_reg", _same(("width", "bld_shad_reg")),
                    [("input", "width", "datain", "datain")]
                    + [("input", ONE, p, p) for p in ("sys_clk", "shad_clk", "reset", "SI", "SE")]
                    + [("output", "width", "sys_out", "sys_out"), ("output", "width", "shad_out", "shad_out"),
                       ("output", ONE, "SO", "SO")]),
    # ---- pipelined
    "CW_mult_pipe": (f"a_width=2, b_width=2, num_stages=2, {_PIPE}", "DW_mult_pipe",
                     {"a_width": "a_width", "b_width": "b_width", **_PIPE_MAP},
                     _PCLK + [("input", ONE, "tc", "tc"), ("input", "a_width", "a", "a"),
                              ("input", "b_width", "b", "b"),
                              ("output", "(a_width+b_width)", "product", "product")]),
    "CW_div_pipe": (f"a_width=2, b_width=2, tc_mode=0, rem_mode=1, num_stages=2, {_PIPE}, arch=1",
                    "DW_div_pipe",
                    {"a_width": "a_width", "b_width": "b_width", "tc_mode": "tc_mode",
                     "rem_mode": "rem_mode", **_PIPE_MAP},
                    _PCLK + [("input", "a_width", "a", "a"), ("input", "b_width", "b", "b"),
                             ("output", "a_width", "quotient", "quotient"),
                             ("output", "b_width", "remainder", "remainder"),
                             ("output", ONE, "divide_by_0", "divide_by_0")]),
    "CW_sqrt_pipe": (f"width=2, tc_mode=0, num_stages=2, {_PIPE}", "DW_sqrt_pipe",
                     {"width": "width", "tc_mode": "tc_mode", **_PIPE_MAP},
                     _PCLK + [("input", "width", "a", "a"), ("output", "((width+1)/2)", "root", "root")]),
    "CW_prod_sum_pipe": (f"a_width=2, b_width=2, num_inputs=2, sum_width=4, num_stages=2, {_PIPE}",
                         "DW_prod_sum_pipe",
                         {**_same(("a_width", "b_width", "num_inputs", "sum_width")), **_PIPE_MAP},
                         _PCLK + [("input", ONE, "tc", "tc"),
                                  ("input", "(a_width*num_inputs)", "a", "a"),
                                  ("input", "(b_width*num_inputs)", "b", "b"),
                                  ("output", "sum_width", "sum", "sum")]),
    # ---- combinational arithmetic
    "CW_prod_sum": ("wAi=4, wBi=5, numinputs=4, wZ=12", "DW02_prod_sum",
                    {"A_width": "wAi", "B_width": "wBi", "num_inputs": "numinputs", "SUM_width": "wZ"},
                    [("input", "(wAi*numinputs)", "A", "A"), ("input", "(wBi*numinputs)", "B", "B"),
                     ("input", ONE, "TC", "TC"), ("output", "wZ", "Z", "SUM")]),
    "CW_squarep": ("width=8", "DW_squarep", {"width": "width"},
                   [("input", "width", "a", "a"), ("input", ONE, "tc", "tc"),
                    ("output", "(width*2)", "out0", "out0"), ("output", "(width*2)", "out1", "out1")]),
    "CW_mult_dx": ("width=16, p1_width=8", "DW_mult_dx", _same(("width", "p1_width")),
                   [("input", "width", "a", "a"), ("input", "width", "b", "b"), ("input", ONE, "tc", "tc"),
                    ("input", ONE, "dplx", "dplx"), ("output", "(width*2)", "product", "product")]),
    "CW_cmp_dx": ("width=8, p1_width=4", "DW_cmp_dx", _same(("width", "p1_width")),
                  [("input", "width", "a", "a"), ("input", "width", "b", "b"), ("input", ONE, "tc", "tc"),
                   ("input", ONE, "dplx", "dplx")]
                  + [("output", ONE, p, p) for p in ("lt1", "eq1", "gt1", "lt2", "eq2", "gt2")]),
    "CW_addsub_dx": ("width=4, p1_width=2", "DW_addsub_dx", _same(("width", "p1_width")),
                     [("input", "width", "a", "a"), ("input", "width", "b", "b")]
                     + [("input", ONE, p, p) for p in ("ci1", "ci2", "addsub", "tc", "sat", "avg", "dplx")]
                     + [("output", "width", "sum", "sum"), ("output", ONE, "co1", "co1"),
                        ("output", ONE, "co2", "co2")]),
    # ---- shifters
    "CW_shifter": ("data_width=8, sh_width=3, inv_mode=0", "DW_shifter",
                   _same(("data_width", "sh_width", "inv_mode")),
                   [("input", "data_width", "data_in", "data_in"), ("input", ONE, "data_tc", "data_tc"),
                    ("input", "sh_width", "sh", "sh"), ("input", ONE, "sh_tc", "sh_tc"),
                    ("input", ONE, "sh_mode", "sh_mode"), ("output", "data_width", "data_out", "data_out")]),
}
for _n, _dw, _d in (("CW_sla", "DW_sla", "A_width=4, SH_width=2"), ("CW_sra", "DW_sra", "A_width=4, SH_width=2"),
                    ("CW_lbsh", "DW_lbsh", "A_width=8, SH_width=3"), ("CW_rbsh", "DW_rbsh", "A_width=8, SH_width=3")):
    T[_n] = (_d, _dw, _same(("A_width", "SH_width")),
             [("input", "A_width", "A", "A"), ("input", "SH_width", "SH", "SH"),
              ("input", ONE, "SH_TC", "SH_TC"), ("output", "A_width", "B", "B")])
T.update({
    # ---- leading digits, encoders, normalization
    "CW_lod": ("a_width=8", "DW_lod", {"a_width": "a_width"},
               [("input", "a_width", "a", "a"), ("output", "($clog2(a_width)+1)", "enc", "enc"),
                ("output", "a_width", "dec", "dec")]),
    "CW_lsd": ("a_width=8", "DW_lsd", {"a_width": "a_width"},
               [("input", "a_width", "a", "a"),
                ("output", "((a_width > 1) ? $clog2(a_width) : 1)", "enc", "enc"),
                ("output", "a_width", "dec", "dec")]),
    "CW_lza": ("width=4", "DW_lza", {"width": "width"},
               [("input", "width", "a", "a"), ("input", "width", "b", "b"),
                ("output", "$clog2(width)", "count", "count")]),
    "CW_pricod": ("a_width=8", "DW_pricod", {"a_width": "a_width"},
                  [("input", "a_width", "a", "a"), ("output", "a_width", "cod", "cod"),
                   ("output", ONE, "zero", "zero")]),
    "CW_decode_en": ("width=3", "DW_decode_en", {"width": "width"},
                     [("input", ONE, "en", "en"), ("input", "width", "a", "a"),
                      ("output", "(1<<width)", "b", "b")]),
    "CW_norm": ("a_width=8, srch_wind=8, exp_width=4, exp_ctr=0", "DW_norm",
                _same(("a_width", "srch_wind", "exp_width", "exp_ctr")),
                [("input", "a_width", "a", "a"), ("input", "exp_width", "exp_offset", "exp_offset"),
                 ("output", ONE, "no_detect", "no_detect"), ("output", ONE, "ovfl", "ovfl"),
                 ("output", "a_width", "b", "b"), ("output", "exp_width", "exp_adj", "exp_adj")]),
})
