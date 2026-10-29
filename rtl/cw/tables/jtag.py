"""ChipWare wrappers for the JTAG family (doc/families/jtag.md).

Same format as the table in ../gen_cw.py. Interfaces and defaults: the
chisel-chipware interface tables (Apache-2.0). CW_tap_uc is not provided:
its table gives sentinel_val as width-2 bits (width-1 in the DesignWare
template), which has no bits at the legal width 2.
"""
ONE = "1"

_BC_OUT = ("data_out", "so", "ic_input")
_BC = {
    1: "capture_clk update_clk capture_en update_en shift_dr mode si data_in data_out so",
    2: "capture_clk update_clk capture_en update_en shift_dr mode si data_in data_out so",
    3: "capture_clk capture_en shift_dr mode si data_in data_out so",
    4: "capture_clk capture_en shift_dr si data_in so data_out",
    5: "capture_clk update_clk capture_en update_en shift_dr mode intest si data_in data_out so",
    7: "capture_clk update_clk capture_en update_en shift_dr mode1 mode2 si pin_input control_out "
       "output_data ic_input data_out so",
    8: "capture_clk update_clk capture_en update_en shift_dr mode si pin_input output_data ic_input data_out so",
    9: "capture_clk update_clk capture_en update_en shift_dr mode1 mode2 si pin_input output_data data_out so",
    10: "capture_clk update_clk capture_en update_en shift_dr mode si pin_input output_data data_out so",
}

T = {
    f"CW_bc_{n}": ("", f"DW_bc_{n}", {},
                   [("output" if p in _BC_OUT else "input", ONE, p, p) for p in ports.split()])
    for n, ports in _BC.items()
}
T["CW_tap"] = ("width=2, id=0, version=0, part=0, man_num=0, sync_mode=0", "DW_tap",
               {p: p for p in ("width", "id", "version", "part", "man_num", "sync_mode")},
               [("input", ONE, p, p) for p in ("tck", "trst_n", "tms", "tdi", "so", "bypass_sel")]
               + [("input", "(width-1)", "sentinel_val", "sentinel_val")]
               + [("output", ONE, p, p) for p in ("clock_dr", "shift_dr", "update_dr", "tdo", "tdo_en")]
               + [("output", "16", "tap_state", "tap_state"), ("output", ONE, "extest", "extest"),
                  ("output", ONE, "samp_load", "samp_load"), ("output", "width", "instructions", "instructions"),
                  ("output", ONE, "sync_capture_en", "sync_capture_en"),
                  ("output", ONE, "sync_update_dr", "sync_update_dr"), ("input", ONE, "test", "test")])
