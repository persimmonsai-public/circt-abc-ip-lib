#!/usr/bin/env python3
"""Generate the ChipWare-compatible wrappers (CW_*.v) over the DW blocks.

ChipWare names drop DesignWare's DW01_/DW02_/DW03_ prefix and, for the
older arithmetic parts, rename parameters and ports (wA, Z, SUB, DEC, ...).
The interfaces below come from public sources only: interface tables in
github.com/SingularityKChen/chisel-chipware (Apache-2.0) and public
instantiations; see doc/compatibility.md. Defaults are those tables'
defaults.

Each entry: CW name -> (CW params, DW block, DW param map, ports), where a
port is (dir, width expression in CW params, CW name, DW name).
Run from anywhere; writes next to this script.
"""
from pathlib import Path

ONE = "1"
T = {
    "CW_add": ("wA=4", "DW01_add", {"width": "wA"},
               [("input", "wA", "A", "A"), ("input", "wA", "B", "B"), ("input", ONE, "CI", "CI"),
                ("output", "wA", "Z", "SUM"), ("output", ONE, "CO", "CO")]),
    "CW_sub": ("wA=8", "DW01_sub", {"width": "wA"},
               [("input", "wA", "A", "A"), ("input", "wA", "B", "B"), ("input", ONE, "CI", "CI"),
                ("output", "wA", "Z", "DIFF"), ("output", ONE, "CO", "CO")]),
    "CW_addsub": ("wA=8", "DW01_addsub", {"width": "wA"},
                  [("input", "wA", "A", "A"), ("input", "wA", "B", "B"), ("input", ONE, "CI", "CI"),
                   ("input", ONE, "SUB", "ADD_SUB"), ("output", "wA", "Z", "SUM"), ("output", ONE, "CO", "CO")]),
    "CW_inc": ("wA=8", "DW01_inc", {"width": "wA"},
               [("input", "wA", "A", "A"), ("output", "wA", "Z", "SUM")]),
    "CW_dec": ("wA=8", "DW01_dec", {"width": "wA"},
               [("input", "wA", "A", "A"), ("output", "wA", "Z", "SUM")]),
    "CW_incdec": ("wA=8", "DW01_incdec", {"width": "wA"},
                  [("input", "wA", "A", "A"), ("input", ONE, "DEC", "INC_DEC"), ("output", "wA", "Z", "SUM")]),
    "CW_absval": ("wA=8", "DW01_absval", {"width": "wA"},
                  [("input", "wA", "A", "A"), ("output", "wA", "Z", "ABSVAL")]),
    "CW_cmp6": ("wA=8", "DW01_cmp6", {"width": "wA"},
                [("input", "wA", "A", "A"), ("input", "wA", "B", "B"), ("input", ONE, "TC", "TC")]
                + [("output", ONE, p, p) for p in ("LT", "GT", "EQ", "LE", "GE", "NE")]),
    "CW_csa": ("width=4", "DW01_csa", {"width": "width"},
               [("input", "width", p, p) for p in "abc"] + [("input", ONE, "ci", "ci"),
                ("output", "width", "carry", "carry"), ("output", "width", "sum", "sum"), ("output", ONE, "co", "co")]),
    "CW_ash": ("wA=4, wSH=2", "DW01_ash", {"A_width": "wA", "SH_width": "wSH"},
               [("input", "wA", "A", "A"), ("input", ONE, "DATA_TC", "DATA_TC"), ("input", "wSH", "SH", "SH"),
                ("input", ONE, "SH_TC", "SH_TC"), ("output", "wA", "Z", "B")]),
    "CW_rash": ("wA=4, wSH=2", "DW_rash", {"A_width": "wA", "SH_width": "wSH"},
                [("input", "wA", "A", "A"), ("input", ONE, "DATA_TC", "DATA_TC"), ("input", "wSH", "SH", "SH"),
                 ("input", ONE, "SH_TC", "SH_TC"), ("output", "wA", "Z", "B")]),
    "CW_bsh": ("A_width=8, SH_width=3", "DW01_bsh", {"A_width": "A_width", "SH_width": "SH_width"},
               [("input", "A_width", "A", "A"), ("input", "SH_width", "SH", "SH"), ("output", "A_width", "B", "B")]),
    "CW_decode": ("wA=4", "DW01_decode", {"width": "wA"},
                  [("input", "wA", "A", "A"), ("output", "(1<<wA)", "Z", "B")]),
    "CW_mux_any": ("wA=8, wS=2, wZ=2", "DW01_mux_any", {"A_width": "wA", "SEL_width": "wS", "MUX_width": "wZ"},
                   [("input", "wA", "A", "A"), ("input", "wS", "S", "SEL"), ("output", "wZ", "Z", "MUX")]),
    "CW_prienc": ("wA=2, wZ=2", "DW01_prienc", {"A_width": "wA", "INDEX_width": "wZ"},
                  [("input", "wA", "A", "A"), ("output", "wZ", "Z", "INDEX")]),
    "CW_satrnd": ("W=16, M=15, L=0", "DW01_satrnd", {"width": "W", "msb_out": "M", "lsb_out": "L"},
                  [("input", "W", "din", "din"), ("input", ONE, "tc", "tc"), ("input", ONE, "sat", "sat"),
                   ("input", ONE, "rnd", "rnd"), ("output", "(M-L+1)", "dout", "dout"), ("output", ONE, "ov", "ov")]),
    "CW_mult": ("wA=8, wB=8", "DW02_mult", {"A_width": "wA", "B_width": "wB"},
                [("input", "wA", "A", "A"), ("input", "wB", "B", "B"), ("input", ONE, "TC", "TC"),
                 ("output", "(wA+wB)", "Z", "PRODUCT")]),
    "CW_mac": ("A_width=8, B_width=8", "DW02_mac", {"A_width": "A_width", "B_width": "B_width"},
               [("input", ONE, "TC", "TC"), ("input", "A_width", "A", "A"), ("input", "B_width", "B", "B"),
                ("input", "(A_width+B_width)", "C", "C"), ("output", "(A_width+B_width)", "MAC", "MAC")]),
    "CW_tree": ("num_inputs=8, input_width=8", "DW02_tree", {"num_inputs": "num_inputs", "input_width": "input_width"},
                [("input", "(num_inputs*input_width)", "INPUT", "INPUT"),
                 ("output", "input_width", "OUT0", "OUT0"), ("output", "input_width", "OUT1", "OUT1")]),
    "CW_multp": ("a_width=8, b_width=8, out_width=18", "DW02_multp",
                 {"a_width": "a_width", "b_width": "b_width", "out_width": "out_width"},
                 [("input", "a_width", "a", "a"), ("input", "b_width", "b", "b"), ("input", ONE, "tc", "tc"),
                  ("output", "out_width", "out0", "out0"), ("output", "out_width", "out1", "out1")]),
    "CW_square": ("wA=8", "DW_square", {"width": "wA"},
                  [("input", "wA", "A", "a"), ("input", ONE, "TC", "tc"), ("output", "(2*wA)", "Z", "square")]),
    "CW_div": ("a_width=8, b_width=8, tc_mode=0, rem_mode=1, arch=0", "DW_div",
               {"a_width": "a_width", "b_width": "b_width", "tc_mode": "tc_mode", "rem_mode": "rem_mode"},
               [("input", "a_width", "a", "a"), ("input", "b_width", "b", "b"),
                ("output", "a_width", "quotient", "quotient"), ("output", "b_width", "remainder", "remainder"),
                ("output", ONE, "divide_by_0", "divide_by_0")]),
    "CW_sqrt": ("width=8, tc_mode=0", "DW_sqrt", {"width": "width", "tc_mode": "tc_mode"},
                [("input", "width", "a", "a"), ("output", "((width+1)/2)", "root", "root")]),
    "CW_minmax": ("width=4, num_inputs=2", "DW_minmax", {"width": "width", "num_inputs": "num_inputs"},
                  [("input", "(num_inputs*width)", "a", "a"), ("input", ONE, "tc", "tc"),
                   ("input", ONE, "min_max", "min_max"), ("output", "width", "value", "value"),
                   ("output", "((num_inputs > 1) ? $clog2(num_inputs) : 1)", "index", "index")]),
    "CW_lzd": ("a_width=8", "DW_lzd", {"a_width": "a_width"},
               [("input", "a_width", "a", "a"), ("output", "($clog2(a_width)+1)", "enc", "enc"),
                ("output", "a_width", "dec", "dec")]),
    "CW_bin2gray": ("WIDTH=4", "DW_bin2gray", {"width": "WIDTH"},
                    [("input", "WIDTH", "b", "b"), ("output", "WIDTH", "g", "g")]),
    "CW_gray2bin": ("WIDTH=3", "DW_gray2bin", {"width": "WIDTH"},
                    [("input", "WIDTH", "g", "g"), ("output", "WIDTH", "b", "b")]),
    "CW_inc_gray": ("width=8", "DW_inc_gray", {"width": "width"},
                    [("input", "width", "a", "a"), ("input", ONE, "ci", "ci"), ("output", "width", "z", "z")]),
    "CW_thermdec": ("width=3", "DW_thermdec", {"width": "width"},
                    [("input", ONE, "en", "en"), ("input", "width", "a", "a"), ("output", "(1<<width)", "b", "b")]),
    "CW_updn_ctr": ("WIDTH=3", "DW03_updn_ctr", {"width": "WIDTH"},
                    [("input", "WIDTH", "data", "data")] + [("input", ONE, p, p) for p in ("up_dn", "load", "cen", "clk", "reset")]
                    + [("output", "WIDTH", "count", "count"), ("output", ONE, "tercnt", "tercnt")]),
    "CW_bictr_scnto": ("WIDTH=3, COUNT_TO=2", "DW03_bictr_scnto", {"width": "WIDTH", "count_to": "COUNT_TO"},
                       [("input", "WIDTH", "data", "data")] + [("input", ONE, p, p) for p in ("up_dn", "cen", "load", "clk", "reset")]
                       + [("output", "WIDTH", "count", "count"), ("output", ONE, "tercnt", "tercnt")]),
    "CW_cntr_gray": ("width=4", "DW_cntr_gray", {"width": "width"},
                     [("input", ONE, p, p) for p in ("clk", "rst_n", "init_n", "load_n")]
                     + [("input", "width", "data", "data"), ("input", ONE, "cen", "cen"), ("output", "width", "count", "count")]),
    "CW_fifo_s1_sf": ("width=8, depth=4, ae_level=1, af_level=1, err_mode=0, rst_mode=0", "DW_fifo_s1_sf",
                      {p: p for p in ("width", "depth", "ae_level", "af_level", "err_mode", "rst_mode")},
                      [("input", ONE, p, p) for p in ("clk", "rst_n", "push_req_n", "pop_req_n", "diag_n")]
                      + [("input", "width", "data_in", "data_in")]
                      + [("output", ONE, p, p) for p in ("empty", "almost_empty", "half_full", "almost_full", "full", "error")]
                      + [("output", "width", "data_out", "data_out")]),
    "CW_ram_r_w_s_dff": ("data_width=16, depth=8, rst_mode=0", "DW_ram_r_w_s_dff",
                         {p: p for p in ("data_width", "depth", "rst_mode")},
                         [("input", ONE, p, p) for p in ("clk", "rst_n", "cs_n", "wr_n")]
                         + [("input", "((depth > 1) ? $clog2(depth) : 1)", p, p) for p in ("rd_addr", "wr_addr")]
                         + [("input", "data_width", "data_in", "data_in"), ("output", "data_width", "data_out", "data_out")]),
}


def emit(name, spec):
    params, dw, pmap, ports = spec
    plist = ",\n  ".join(f"parameter {p.strip()}" for p in params.split(","))
    decls = []
    for d, w, cw, _ in ports:
        rng = "" if w == ONE else f"[{w}-1:0] "
        decls.append(f"  {d:6s} {rng}{cw}")
    pm = ", ".join(f".{k}({v})" for k, v in pmap.items())
    conns = ",\n    ".join(f".{dwp}({cw})" for _, _, cw, dwp in ports)
    # a parameter-less block (e.g. the boundary-scan cells) gets no #( )
    head = f"module {name} #(\n  {plist}\n) (\n" if params.strip() else f"module {name} (\n"
    inst = f"  {dw} #({pm}) u_{dw.lower()} (\n" if pmap else f"  {dw} u_{dw.lower()} (\n"
    return (f"// {name} -- ChipWare-compatible interface over {dw}.\n"
            f"// GENERATED by rtl/cw/gen_cw.py; edit the table there, not this file.\n"
            + head + ",\n".join(decls) + "\n);\n"
            + inst + f"    {conns}\n  );\nendmodule\n")


def load_tables(here: Path) -> dict:
    """The table above plus every tables/*.py fragment (each defines T in the
    same format), one per block family."""
    import importlib.util
    t = dict(T)
    for f in sorted((here / "tables").glob("*.py")):
        spec = importlib.util.spec_from_file_location(f.stem, f)
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        dup = set(mod.T) & set(t)
        if dup:
            raise SystemExit(f"{f}: duplicate CW entries {sorted(dup)}")
        t.update(mod.T)
    return t


if __name__ == "__main__":
    here = Path(__file__).resolve().parent
    T = load_tables(here)
    for n, s in T.items():
        (here / f"{n}.v").write_text(emit(n, s))
    print(f"wrote {len(T)} wrappers")
