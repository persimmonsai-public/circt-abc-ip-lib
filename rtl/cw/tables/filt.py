"""ChipWare wrappers for the filter family (doc/families/filt.md).

Same format as the table in ../gen_cw.py. Interfaces and defaults: the
chisel-chipware interface tables (Apache-2.0); the names match DesignWare's.
"""
ONE = "1"


def _same(names):
    return {p: p for p in names}


_FIR_P = ("data_in_width", "coef_width", "data_out_width", "order")
_FIR_IN = [("input", ONE, p, p) for p in ("clk", "rst_n", "coef_shift_en", "tc")]
_IIR_P = ("data_in_width", "data_out_width", "frac_data_out_width", "feedback_width",
          "max_coef_width", "frac_coef_width", "saturation_mode", "out_reg")
_IIR_IN = [("input", ONE, p, p) for p in ("clk", "rst_n", "init_n", "enable")]
_IIR_OUT = [("output", "data_out_width", "data_out", "data_out"), ("output", ONE, "saturation", "saturation")]

T = {
    "CW_fir": ("data_in_width=8, coef_width=8, data_out_width=16, order=6", "DW_fir", _same(_FIR_P),
               _FIR_IN + [("input", "data_in_width", "data_in", "data_in"),
                          ("input", "coef_width", "coef_in", "coef_in"),
                          ("input", "data_out_width", "init_acc_val", "init_acc_val"),
                          ("output", "data_out_width", "data_out", "data_out"),
                          ("output", "coef_width", "coef_out", "coef_out")]),
    "CW_fir_seq": ("data_in_width=8, coef_width=8, data_out_width=16, order=6", "DW_fir_seq", _same(_FIR_P),
                   _FIR_IN + [("input", ONE, "run", "run"),
                              ("input", "data_in_width", "data_in", "data_in"),
                              ("input", "coef_width", "coef_in", "coef_in"),
                              ("input", "data_out_width", "init_acc_val", "init_acc_val"),
                              ("output", ONE, "start", "start"), ("output", ONE, "hold", "hold"),
                              ("output", "data_out_width", "data_out", "data_out")]),
    "CW_iir_dc": ("data_in_width=8, data_out_width=16, frac_data_out_width=4, feedback_width=12, "
                  "max_coef_width=8, frac_coef_width=4, saturation_mode=0, out_reg=1", "DW_iir_dc", _same(_IIR_P),
                  _IIR_IN + [("input", "max_coef_width", c, c)
                             for c in ("A1_coef", "A2_coef", "B0_coef", "B1_coef", "B2_coef")]
                  + [("input", "data_in_width", "data_in", "data_in")] + _IIR_OUT),
    "CW_iir_sc": ("data_in_width=4, data_out_width=6, frac_data_out_width=0, feedback_width=8, "
                  "max_coef_width=4, frac_coef_width=0, saturation_mode=1, out_reg=1, "
                  "A1_coef=-2, A2_coef=3, B0_coef=5, B1_coef=-6, B2_coef=-2", "DW_iir_sc",
                  _same(_IIR_P + ("A1_coef", "A2_coef", "B0_coef", "B1_coef", "B2_coef")),
                  _IIR_IN + [("input", "data_in_width", "data_in", "data_in")] + _IIR_OUT),
}
