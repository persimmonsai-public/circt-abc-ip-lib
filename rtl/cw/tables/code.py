"""ChipWare wrappers for the coding family (doc/families/code.md).

Interfaces from chisel-chipware's interface tables (Apache-2.0), defaults
as listed there. CW_arbiter_sp / _fcfs / _2t are not here: their public
interfaces have no init_n / enable ports, which this table format cannot
tie off, so they are hand-written in rtl/cw/.
"""
ONE = "1"

_CRC_P = "data_width=16, poly_size=16, crc_cfg=7, bit_order=3, poly_coef0=4129, poly_coef1=0, poly_coef2=0, poly_coef3=0"
_CRC_MAP = {p: p for p in ("data_width", "poly_size", "crc_cfg", "bit_order",
                           "poly_coef0", "poly_coef1", "poly_coef2", "poly_coef3")}
_8B = {p: p for p in ("bytes", "k28_5_only", "en_mode", "init_mode", "rst_mode", "op_iso_mode")}

T = {
    "CW_crc_p": (_CRC_P, "DW_crc_p", _CRC_MAP,
                 [("input", "data_width", "data_in", "data_in"), ("input", "poly_size", "crc_in", "crc_in"),
                  ("output", ONE, "crc_ok", "crc_ok"), ("output", "poly_size", "crc_out", "crc_out")]),
    "CW_crc_s": (_CRC_P, "DW_crc_s", _CRC_MAP,
                 [("input", ONE, p, p) for p in ("clk", "rst_n", "init_n", "enable", "drain", "ld_crc_n")]
                 + [("input", "data_width", "data_in", "data_in"), ("input", "poly_size", "crc_in", "crc_in")]
                 + [("output", ONE, p, p) for p in ("draining", "drain_done", "crc_ok")]
                 + [("output", "data_width", "data_out", "data_out"), ("output", "poly_size", "crc_out", "crc_out")]),
    "CW_ecc": ("width=32, chkbits=7, synd_sel=0", "DW_ecc", {p: p for p in ("width", "chkbits", "synd_sel")},
               [("input", ONE, "gen", "gen"), ("input", ONE, "correct_n", "correct_n"),
                ("input", "width", "datain", "datain"), ("input", "chkbits", "chkin", "chkin"),
                ("output", ONE, "err_detect", "err_detect"), ("output", ONE, "err_multpl", "err_multpl"),
                ("output", "width", "dataout", "dataout"), ("output", "chkbits", "chkout", "chkout")]),
    "CW_par_gen": ("width=8, par_type=0", "DW04_par_gen", {"width": "width", "par_type": "par_type"},
                   [("input", "width", "datain", "datain"), ("output", ONE, "parity", "parity")]),
    "CW_8b10b_enc": ("bytes=2, k28_5_only=0, en_mode=0, init_mode=0, rst_mode=0, op_iso_mode=0", "DW_8b10b_enc", _8B,
                     [("input", ONE, p, p) for p in ("clk", "rst_n", "init_rd_n", "init_rd_val")]
                     + [("input", "bytes", "k_char", "k_char"), ("input", "(bytes*8)", "data_in", "data_in"),
                        ("input", ONE, "enable", "enable"), ("output", ONE, "rd", "rd"),
                        ("output", "(bytes*10)", "data_out", "data_out")]),
    "CW_8b10b_dec": ("bytes=2, k28_5_only=0, en_mode=0, init_mode=0, rst_mode=0, op_iso_mode=0", "DW_8b10b_dec", _8B,
                     [("input", ONE, p, p) for p in ("clk", "rst_n", "init_rd_n", "init_rd_val")]
                     + [("input", "(bytes*10)", "data_in", "data_in"), ("output", ONE, "error", "error"),
                        ("output", ONE, "rd", "rd"), ("output", "bytes", "k_char", "k_char"),
                        ("output", "(bytes*8)", "data_out", "data_out"), ("output", ONE, "rd_err", "rd_err"),
                        ("output", ONE, "code_err", "code_err"), ("input", ONE, "enable", "enable"),
                        ("output", "bytes", "rd_err_bus", "rd_err_bus"),
                        ("output", "bytes", "code_err_bus", "code_err_bus")]),
    "CW_8b10b_unbal": ("k28_5_only=0", "DW_8b10b_unbal", {"k28_5_only": "k28_5_only"},
                       [("input", ONE, "k_char", "k_char"), ("input", "8", "data_in", "data_in"),
                        ("output", ONE, "unbal", "unbal")]),
    "CW_lfsr_load": ("width=8", "DW03_lfsr_load", {"width": "width"},
                     [("input", "width", "data", "data")] + [("input", ONE, p, p) for p in ("load", "cen", "clk", "reset")]
                     + [("output", "width", "count", "count")]),
    "CW_lfsr_scnto": ("width=8, count_to=5", "DW03_lfsr_scnto", {"width": "width", "count_to": "count_to"},
                      [("input", "width", "data", "data")] + [("input", ONE, p, p) for p in ("load", "cen", "clk", "reset")]
                      + [("output", "width", "count", "count"), ("output", ONE, "tercnt", "tercnt")]),
    "CW_lfsr_dcnto": ("width=8", "DW03_lfsr_dcnto", {"width": "width"},
                      [("input", "width", "data", "data"), ("input", "width", "count_to", "count_to")]
                      + [("input", ONE, p, p) for p in ("load", "cen", "clk", "reset")]
                      + [("output", "width", "count", "count"), ("output", ONE, "tercnt", "tercnt")]),
    "CW_lfsr_updn": ("width=8", "DW03_lfsr_updn", {"width": "width"},
                     [("input", ONE, p, p) for p in ("updn", "cen", "clk", "reset")]
                     + [("output", "width", "count", "count"), ("output", ONE, "tercnt", "tercnt")]),
    "CW_bictr_dcnto": ("WIDTH=3", "DW03_bictr_dcnto", {"width": "WIDTH"},
                       [("input", "WIDTH", "data", "data"), ("input", "WIDTH", "count_to", "count_to")]
                       + [("input", ONE, p, p) for p in ("up_dn", "load", "cen", "clk", "reset")]
                       + [("output", "WIDTH", "count", "count"), ("output", ONE, "tercnt", "tercnt")]),
    "CW_bictr_decode": ("WIDTH=3", "DW03_bictr_decode", {"width": "WIDTH"},
                        [("input", "WIDTH", "data", "data")]
                        + [("input", ONE, p, p) for p in ("up_dn", "cen", "load", "clk", "reset")]
                        + [("output", "(1<<WIDTH)", "count_dec", "count_dec"), ("output", ONE, "tercnt", "tercnt")]),
    "CW_arbiter_rr": ("num_req=4, reg_output=1, index_mode=0", "DW_arb_rr",
                      {"n": "num_req", "output_mode": "reg_output", "index_mode": "index_mode"},
                      [("input", ONE, p, p) for p in ("clk", "rst_n", "init_n", "enable")]
                      + [("input", "num_req", "cw_arb_request", "request"), ("input", "num_req", "cw_arb_mask", "mask"),
                         ("output", ONE, "cw_arb_granted", "granted"), ("output", "num_req", "cw_arb_grant", "grant"),
                         ("output", "((index_mode == 1) ? $clog2(num_req+1) : $clog2(num_req))",
                          "cw_arb_grant_index", "grant_index")]),
    "CW_arbiter_dp": ("n=4, park_mode=1, park_index=0, output_mode=1", "DW_arb_dp",
                      {p: p for p in ("n", "park_mode", "park_index", "output_mode")},
                      [("input", ONE, p, p) for p in ("clk", "rst_n", "init_n", "enable")]
                      + [("input", "n", "request", "request"), ("input", "n", "lock", "lock"), ("input", "n", "mask", "mask"),
                         ("input", "(n*$clog2(n))", "prior", "prior")]
                      + [("output", ONE, p, p) for p in ("parked", "granted", "locked")]
                      + [("output", "n", "grant", "grant"), ("output", "$clog2(n)", "grant_index", "grant_index")]),
}
