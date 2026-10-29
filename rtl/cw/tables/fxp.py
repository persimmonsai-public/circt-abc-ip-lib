"""ChipWare fixed-point math wrappers over DW_exp2 (doc/families/fxp.md).

Only CW_exp2 is listed by the chisel-chipware interface tables
(github.com/SingularityKChen/chisel-chipware, Apache-2.0,
chipware/src/CW_exp2.scala): op_width (2..60, default 8), arch (0 area /
1 speed, default 0), err_range (default 1, "unused"), ports a and z. The
same table documents a in [0, 1), z in [1, 2) with MSB 1, accurate to
1 ULP. There is no CW_log2, CW_ln or CW_inv_sqrt there, so none is
generated. CW_sincos (chipware/src/CW_sincos.scala: A_width, WAVE_width,
default 34 each; ports A, SIN_COS, WAVE) wraps DW_sincos. Format: see
rtl/cw/gen_cw.py.
"""
T = {
    "CW_exp2": ("op_width=8, arch=0, err_range=1", "DW_exp2",
                {"op_width": "op_width", "arch": "arch", "err_range": "err_range"},
                [("input", "op_width", "a", "a"), ("output", "op_width", "z", "z")]),
    "CW_sincos": ("A_width=34, WAVE_width=34", "DW_sincos",
                  {"A_width": "A_width", "WAVE_width": "WAVE_width"},
                  [("input", "A_width", "A", "A"), ("input", "1", "SIN_COS", "SIN_COS"),
                   ("output", "WAVE_width", "WAVE", "WAVE")]),
}
