"""ChipWare floating-point wrappers (CW_fp_*) over the DW_fp_* blocks.

Interfaces (parameter names, defaults, port names and widths) are from the
chisel-chipware interface tables (github.com/SingularityKChen/chisel-chipware,
Apache-2.0, chipware/src/CW_fp_*.scala). Parameters with no DW_fp_
counterpart (arch, ieee_NaN_compliance, quieten_nans) are accepted and
ignored; see doc/families/fp.md. Format: see rtl/cw/gen_cw.py.
"""
ONE = "1"
FW = "(sig_width+exp_width+1)"
_BASE = {"sig_width": "sig_width", "exp_width": "exp_width", "ieee_compliance": "ieee_compliance"}


def _bin():
    return [("input", FW, "a", "a"), ("input", FW, "b", "b"), ("input", "3", "rnd", "rnd"),
            ("output", "8", "status", "status"), ("output", FW, "z", "z")]


T = {
    "CW_fp_add": ("sig_width=23, exp_width=8, ieee_compliance=1, ieee_NaN_compliance=0, arch=0",
                  "DW_fp_add", _BASE, _bin()),
    "CW_fp_sub": ("sig_width=23, exp_width=8, ieee_compliance=1", "DW_fp_sub", _BASE, _bin()),
    "CW_fp_addsub": ("sig_width=23, exp_width=8, ieee_compliance=1", "DW_fp_addsub", _BASE,
                     [("input", FW, "a", "a"), ("input", FW, "b", "b"), ("input", "3", "rnd", "rnd"),
                      ("input", ONE, "op", "op"), ("output", "8", "status", "status"),
                      ("output", FW, "z", "z")]),
    "CW_fp_mult": ("sig_width=23, exp_width=8, ieee_compliance=1, arch=0", "DW_fp_mult", _BASE, _bin()),
    "CW_fp_div": ("sig_width=23, exp_width=8, ieee_compliance=1", "DW_fp_div", _BASE, _bin()),
    # chisel-chipware lists rnd as 2 bits here; it drives DW rnd[1:0], rnd[2] = 0
    "CW_fp_sqrt": ("sig_width=23, exp_width=8, ieee_compliance=1", "DW_fp_sqrt", _BASE,
                   [("input", FW, "a", "a"), ("input", "2", "rnd", "rnd"),
                    ("output", "8", "status", "status"), ("output", FW, "z", "z")]),
    "CW_fp_recip": ("sig_width=23, exp_width=8, ieee_compliance=1, faithful_round=0, arch=0",
                    "DW_fp_recip", {**_BASE, "faithful_round": "faithful_round"},
                    [("input", FW, "a", "a"), ("input", "3", "rnd", "rnd"),
                     ("output", "8", "status", "status"), ("output", FW, "z", "z")]),
    "CW_fp_mac": ("sig_width=23, exp_width=8, ieee_compliance=1", "DW_fp_mac", _BASE,
                  [("input", FW, "a", "a"), ("input", FW, "b", "b"), ("input", FW, "c", "c"),
                   ("input", "3", "rnd", "rnd"), ("output", FW, "z", "z"),
                   ("output", "8", "status", "status")]),
    "CW_fp_cmp": ("sig_width=23, exp_width=8, ieee_compliance=1, quieten_nans=1", "DW_fp_cmp", _BASE,
                  [("input", FW, "a", "a"), ("input", FW, "b", "b"),
                   ("output", "8", "status0", "status0"), ("output", "8", "status1", "status1"),
                   ("output", FW, "z0", "z0"), ("output", FW, "z1", "z1"),
                   ("input", ONE, "zctr", "zctr"), ("output", ONE, "agtb", "agtb"),
                   ("output", ONE, "altb", "altb"), ("output", ONE, "aeqb", "aeqb"),
                   ("output", ONE, "unordered", "unordered")]),
    "CW_fp_flt2i": ("sig_width=23, exp_width=8, isize=32, ieee_compliance=1", "DW_fp_flt2i",
                    {**_BASE, "isize": "isize"},
                    [("input", FW, "a", "a"), ("input", "3", "rnd", "rnd"),
                     ("output", "8", "status", "status"), ("output", "isize", "z", "z")]),
    "CW_fp_i2flt": ("sig_width=23, exp_width=8, isize=32, isign=1", "DW_fp_i2flt",
                    {"sig_width": "sig_width", "exp_width": "exp_width", "isize": "isize", "isign": "isign"},
                    [("input", "isize", "a", "a"), ("input", "3", "rnd", "rnd"),
                     ("output", "8", "status", "status"), ("output", FW, "z", "z")]),
    "CW_fp_exp": ("sig_width=23, exp_width=8, ieee_compliance=1, arch=0", "DW_fp_exp",
                  {**_BASE, "arch": "arch"},
                  [("input", FW, "a", "a"), ("output", "8", "status", "status"), ("output", FW, "z", "z")]),
    # chisel-chipware lists rnd as 1 bit here; it drives DW rnd[0], rnd[2:1] = 0
    # (0 = nearest-even, 1 = toward zero). arch is accepted and ignored.
    "CW_fp_div_seq": ("sig_width=23, exp_width=8, ieee_compliance=0, rst_mode=0, input_mode=1, "
                      "output_mode=1, early_start=0, internal_reg=1, num_cyc=5, arch=0",
                      "DW_fp_div_seq",
                      {**_BASE, **{k: k for k in ("num_cyc", "rst_mode", "input_mode", "output_mode",
                                                  "early_start", "internal_reg")}},
                      [("input", ONE, "clk", "clk"), ("input", ONE, "rst_n", "rst_n"),
                       ("input", ONE, "start", "start"), ("input", ONE, "rnd", "rnd"),
                       ("input", FW, "a", "a"), ("input", FW, "b", "b"),
                       ("output", FW, "z", "z"), ("output", "8", "status", "status"),
                       ("output", ONE, "complete", "complete")]),
    "CW_fp_exp2": ("sig_width=23, exp_width=8, ieee_compliance=1, arch=0", "DW_fp_exp2",
                   {**_BASE, "arch": "arch"},
                   [("input", FW, "a", "a"), ("output", "8", "status", "status"), ("output", FW, "z", "z")]),
    # logarithms (chisel-chipware: arch, extra_prec accepted; ports a, status, z)
    **{f"CW_fp_{n}": ("sig_width=23, exp_width=8, ieee_compliance=1, arch=0, extra_prec=0", f"DW_fp_{n}",
                      {**_BASE, "arch": "arch", "extra_prec": "extra_prec"},
                      [("input", FW, "a", "a"), ("output", "8", "status", "status"), ("output", FW, "z", "z")])
       for n in ("ln", "log2")},
    "CW_fp_sincos": ("sig_width=33, exp_width=6, ieee_compliance=1, pi_multiple=1", "DW_fp_sincos",
                     {**_BASE, "pi_multiple": "pi_multiple"},
                     [("input", FW, "a", "a"), ("input", "1", "sin_cos", "sin_cos"),
                      ("output", FW, "z", "z"), ("output", "8", "status", "status")]),
}
