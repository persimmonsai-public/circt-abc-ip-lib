"""ChipWare wrappers for the memory / FIFO / stack / CDC family (see
rtl/cw/gen_cw.py for the format and doc/families/mem.md for the sources).

Parameter defaults and port order follow the chisel-chipware interface
tables (Apache-2.0). Where a table gives no default (CW_ram_rw_a_dff,
CW_fifo_s2_sf) the DesignWare instantiation template's default is used.
"""

ONE = "1"
AW = "((depth > 1) ? $clog2(depth) : 1)"
CNT = "$clog2(depth + 1)"


def _p(names):
    return {n: n for n in names}


def _ram(dw, lists, extra_in=(), sync=True):
    """lists: address ports (inputs), then outputs."""
    addrs, outs = lists
    ports = ([("input", ONE, "clk", "clk")] if sync else [])
    ports += [("input", ONE, p, p) for p in (("rst_n", "cs_n", "wr_n") + tuple(extra_in))]
    ports += [("input", AW, a, a) for a in addrs]
    ports += [("input", "data_width", "data_in", "data_in")]
    ports += [("output", "data_width", o, o) for o in outs]
    return ("data_width=16, depth=8, rst_mode=0", dw, _p(("data_width", "depth", "rst_mode")), ports)


_ASYNC = ("test_mode", "test_clk")

T = {
    "CW_ram_rw_s_dff": _ram("DW_ram_rw_s_dff", (("rw_addr",), ("data_out",))),
    "CW_ram_2r_w_s_dff": _ram("DW_ram_2r_w_s_dff",
                              (("rd1_addr", "rd2_addr", "wr_addr"), ("data_rd1_out", "data_rd2_out"))),
    "CW_ram_r_w_a_dff": _ram("DW_ram_r_w_a_dff", (("rd_addr", "wr_addr"), ("data_out",)),
                             extra_in=_ASYNC, sync=False),
    "CW_ram_rw_a_dff": _ram("DW_ram_rw_a_dff", (("rw_addr",), ("data_out",)),
                            extra_in=_ASYNC, sync=False),
    "CW_ram_2r_w_a_dff": _ram("DW_ram_2r_w_a_dff",
                              (("rd1_addr", "rd2_addr", "wr_addr"), ("data_rd1_out", "data_rd2_out")),
                              extra_in=_ASYNC, sync=False),

    "CW_fifoctl_s1_sf": ("depth=4, ae_level=1, af_level=1, err_mode=0, rst_mode=0", "DW_fifoctl_s1_sf",
                         _p(("depth", "ae_level", "af_level", "err_mode", "rst_mode")),
                         [("input", ONE, p, p) for p in ("clk", "rst_n", "push_req_n", "pop_req_n", "diag_n")]
                         + [("output", ONE, p, p) for p in ("we_n", "empty", "almost_empty", "half_full",
                                                            "almost_full", "full", "error")]
                         + [("output", AW, "wr_addr", "wr_addr"), ("output", AW, "rd_addr", "rd_addr")]),
    "CW_fifoctl_s1_df": ("depth=4, err_mode=0, rst_mode=0", "DW_fifoctl_s1_df",
                         _p(("depth", "err_mode", "rst_mode")),
                         [("input", ONE, p, p) for p in ("clk", "rst_n", "push_req_n", "pop_req_n", "diag_n")]
                         + [("input", AW, "ae_level", "ae_level"), ("input", AW, "af_thresh", "af_thresh")]
                         + [("output", ONE, p, p) for p in ("empty", "full", "half_full", "almost_full",
                                                            "almost_empty")]
                         + [("output", AW, "rd_addr", "rd_addr"), ("output", AW, "wr_addr", "wr_addr")]
                         + [("output", ONE, "we_n", "we_n"), ("output", ONE, "error", "error")]),
    "CW_fifo_s1_df": ("width=8, depth=4, err_mode=0, rst_mode=0", "DW_fifo_s1_df",
                      _p(("width", "depth", "err_mode", "rst_mode")),
                      [("input", ONE, p, p) for p in ("clk", "rst_n", "push_req_n", "pop_req_n", "diag_n")]
                      + [("input", AW, "ae_level", "ae_level"), ("input", AW, "af_thresh", "af_thresh"),
                         ("input", "width", "data_in", "data_in")]
                      + [("output", ONE, p, p) for p in ("empty", "almost_empty", "half_full", "almost_full",
                                                         "full", "error")]
                      + [("output", "width", "data_out", "data_out")]),
    "CW_fifoctl_s2_sf": ("depth=8, push_ae_lvl=2, push_af_lvl=2, pop_ae_lvl=2, pop_af_lvl=2, err_mode=0, "
                         "push_sync=2, pop_sync=2, rst_mode=0, tst_mode=0", "DW_fifoctl_s2_sf",
                         _p(("depth", "push_ae_lvl", "push_af_lvl", "pop_ae_lvl", "pop_af_lvl", "err_mode",
                             "push_sync", "pop_sync", "rst_mode", "tst_mode")),
                         [("input", ONE, p, p) for p in ("clk_push", "clk_pop", "rst_n", "push_req_n",
                                                         "pop_req_n", "test")]
                         + [("output", ONE, p, p) for p in ("we_n", "push_empty", "push_ae", "push_hf",
                                                            "push_af", "push_full", "push_error", "pop_empty",
                                                            "pop_ae", "pop_hf", "pop_af", "pop_full",
                                                            "pop_error")]
                         + [("output", AW, "wr_addr", "wr_addr"), ("output", AW, "rd_addr", "rd_addr"),
                            ("output", CNT, "push_word_count", "push_word_count"),
                            ("output", CNT, "pop_word_count", "pop_word_count")]),
    "CW_fifo_s2_sf": ("width=8, depth=8, push_ae_lvl=2, push_af_lvl=2, pop_ae_lvl=2, pop_af_lvl=2, "
                      "err_mode=0, push_sync=2, pop_sync=2, rst_mode=0", "DW_fifo_s2_sf",
                      _p(("width", "depth", "push_ae_lvl", "push_af_lvl", "pop_ae_lvl", "pop_af_lvl",
                          "err_mode", "push_sync", "pop_sync", "rst_mode")),
                      [("input", ONE, p, p) for p in ("clk_push", "clk_pop", "rst_n", "push_req_n", "pop_req_n")]
                      + [("input", "width", "data_in", "data_in")]
                      + [("output", ONE, p, p) for p in ("push_empty", "push_ae", "push_hf", "push_af",
                                                         "push_full", "push_error", "pop_empty", "pop_ae",
                                                         "pop_hf", "pop_af", "pop_full", "pop_error")]
                      + [("output", "width", "data_out", "data_out")]),

    "CW_stackctl": ("depth=8, err_mode=0, rst_mode=0", "DW_stackctl", _p(("depth", "err_mode", "rst_mode")),
                    [("input", ONE, p, p) for p in ("clk", "rst_n", "push_req_n", "pop_req_n")]
                    + [("output", ONE, p, p) for p in ("we_n", "empty", "full", "error")]
                    + [("output", AW, "wr_addr", "wr_addr"), ("output", AW, "rd_addr", "rd_addr")]),
    "CW_stack": ("width=8, depth=4, err_mode=0, rst_mode=0", "DW_stack",
                 _p(("width", "depth", "err_mode", "rst_mode")),
                 [("input", ONE, p, p) for p in ("clk", "rst_n", "push_req_n", "pop_req_n")]
                 + [("input", "width", "data_in", "data_in")]
                 + [("output", ONE, p, p) for p in ("empty", "full", "error")]
                 + [("output", "width", "data_out", "data_out")]),

    "CW_sync": ("width=8, f_sync_type=2, tst_mode=0, verif_en=0", "DW_sync",
                _p(("width", "f_sync_type", "tst_mode", "verif_en")),
                [("input", "width", "data_s", "data_s")]
                + [("input", ONE, p, p) for p in ("clk_d", "rst_d_n", "init_d_n", "test")]
                + [("output", "width", "data_d", "data_d")]),
    "CW_pulse_sync": ("reg_event=1, f_sync_type=2, tst_mode=0, verif_en=0, pulse_mode=0", "DW_pulse_sync",
                      _p(("reg_event", "f_sync_type", "tst_mode", "verif_en", "pulse_mode")),
                      [("input", ONE, p, p) for p in ("event_s", "clk_s", "init_s_n", "rst_s_n", "clk_d",
                                                      "init_d_n", "rst_d_n", "test")]
                      + [("output", ONE, "event_d", "event_d")]),
    "CW_reset_sync": ("f_sync_type=2, r_sync_type=2, clk_d_faster=1, reg_in_prog=1, tst_mode=1, verif_en=0",
                      "DW_reset_sync",
                      _p(("f_sync_type", "r_sync_type", "clk_d_faster", "reg_in_prog", "tst_mode", "verif_en")),
                      [("input", ONE, p, p) for p in ("clk_s", "rst_s_n", "init_s_n", "clr_s", "clk_d",
                                                      "rst_d_n", "init_d_n", "clr_d", "test")]
                      + [("output", ONE, p, p) for p in ("clr_sync_s", "clr_in_prog_s", "clr_cmplt_s",
                                                         "clr_in_prog_d", "clr_sync_d", "clr_cmplt_d")]),
    "CW_gray_sync": ("width=8, offset=0, reg_count_d=1, f_sync_type=2, tst_mode=0, verif_en=0, pipe_delay=0, "
                     "reg_count_s=1, reg_offset_count_s=1", "DW_gray_sync",
                     _p(("width", "offset", "reg_count_d", "f_sync_type", "tst_mode", "verif_en", "pipe_delay",
                         "reg_count_s", "reg_offset_count_s")),
                     [("input", ONE, p, p) for p in ("clk_s", "rst_s_n", "init_s_n", "en_s")]
                     + [("output", "width", "count_s", "count_s"),
                        ("output", "width", "offset_count_s", "offset_count_s")]
                     + [("input", ONE, p, p) for p in ("clk_d", "rst_d_n", "init_d_n")]
                     + [("output", "width", "count_d", "count_d"), ("input", ONE, "test", "test")]),
}

_MAXW = "((data_in_width > data_out_width) ? data_in_width : data_out_width)"
_ASYM_P = ("data_in_width", "data_out_width", "depth", "ae_level", "af_level", "err_mode", "rst_mode",
           "byte_order")
_ASYM_IN = [("input", ONE, p, p) for p in ("clk", "rst_n", "push_req_n", "flush_n", "pop_req_n", "diag_n")] \
    + [("input", "data_in_width", "data_in", "data_in")]
_FLAGS = ("empty", "almost_empty", "half_full", "almost_full", "full", "ram_full", "error", "part_wd")
_ASYM_DF_P = ("data_in_width", "data_out_width", "depth", "err_mode", "rst_mode", "byte_order")
_LVL = [("input", AW, "ae_level", "ae_level"), ("input", AW, "af_thresh", "af_thresh")]

T.update({
    "CW_asymfifo_s1_sf": ("data_in_width=4, data_out_width=16, depth=10, ae_level=1, af_level=9, err_mode=2, "
                          "rst_mode=1, byte_order=0", "DW_asymfifo_s1_sf", _p(_ASYM_P),
                          _ASYM_IN + [("output", ONE, p, p) for p in _FLAGS]
                          + [("output", "data_out_width", "data_out", "data_out")]),
    "CW_asymfifoctl_s1_sf": ("data_in_width=4, data_out_width=16, depth=10, ae_level=1, af_level=9, err_mode=1, "
                             "rst_mode=1, byte_order=0", "DW_asymfifoctl_s1_sf", _p(_ASYM_P),
                             _ASYM_IN + [("input", _MAXW, "rd_data", "rd_data"), ("output", ONE, "we_n", "we_n")]
                             + [("output", ONE, p, p) for p in _FLAGS]
                             + [("output", _MAXW, "wr_data", "wr_data"), ("output", AW, "wr_addr", "wr_addr"),
                                ("output", AW, "rd_addr", "rd_addr"),
                                ("output", "data_out_width", "data_out", "data_out")]),
    # asymmetric data buffers (chisel-chipware port order: data_out before push_wd_n)
    "CW_asymdata_inbuf": ("in_width=8, out_width=16, err_mode=0, byte_order=0, flush_value=0",
                          "DW_asymdata_inbuf", _p(("in_width", "out_width", "err_mode", "byte_order", "flush_value")),
                          [("input", ONE, p, p) for p in ("clk_push", "rst_push_n", "init_push_n", "push_req_n")]
                          + [("input", "in_width", "data_in", "data_in"), ("input", ONE, "flush_n", "flush_n"),
                             ("input", ONE, "fifo_full", "fifo_full"), ("output", "out_width", "data_out", "data_out")]
                          + [("output", ONE, p, p) for p in ("inbuf_full", "push_wd_n", "part_wd", "push_error")]),
    "CW_asymdata_outbuf": ("in_width=16, out_width=8, err_mode=0, byte_order=0",
                           "DW_asymdata_outbuf", _p(("in_width", "out_width", "err_mode", "byte_order")),
                           [("input", ONE, p, p) for p in ("clk_pop", "rst_pop_n", "init_pop_n", "pop_req_n")]
                           + [("input", "in_width", "data_in", "data_in"), ("input", ONE, "fifo_empty", "fifo_empty"),
                              ("output", ONE, "pop_wd_n", "pop_wd_n"), ("output", "out_width", "data_out", "data_out")]
                           + [("output", ONE, p, p) for p in ("part_wd", "pop_error")]),
    # _df: levels from ports (chisel-chipware: after data_in / rd_data)
    "CW_asymfifo_s1_df": ("data_in_width=4, data_out_width=16, depth=10, err_mode=2, rst_mode=1, byte_order=0",
                          "DW_asymfifo_s1_df", _p(_ASYM_DF_P),
                          _ASYM_IN + _LVL + [("output", ONE, p, p) for p in _FLAGS]
                          + [("output", "data_out_width", "data_out", "data_out")]),
    "CW_asymfifoctl_s1_df": ("data_in_width=4, data_out_width=16, depth=10, err_mode=2, rst_mode=1, byte_order=0",
                             "DW_asymfifoctl_s1_df", _p(_ASYM_DF_P),
                             _ASYM_IN + [("input", _MAXW, "rd_data", "rd_data")] + _LVL
                             + [("output", ONE, "we_n", "we_n")] + [("output", ONE, p, p) for p in _FLAGS]
                             + [("output", _MAXW, "wr_data", "wr_data"), ("output", AW, "wr_addr", "wr_addr"),
                                ("output", AW, "rd_addr", "rd_addr"),
                                ("output", "data_out_width", "data_out", "data_out")]),
    "CW_data_sync_1c": ("width=8, f_sync_type=2, filt_size=1, tst_mode=0, verif_en=1", "DW_data_sync_1c",
                        _p(("width", "f_sync_type", "filt_size", "tst_mode", "verif_en")),
                        [("input", "width", "data_s", "data_s")]
                        + [("input", ONE, p, p) for p in ("clk_d", "rst_d_n", "init_d_n")]
                        + [("input", "filt_size", "filt_d", "filt_d"), ("input", ONE, "test", "test"),
                           ("output", ONE, "data_avail_d", "data_avail_d"), ("output", "width", "data_d", "data_d"),
                           ("output", "(filt_size+1)", "max_skew_d", "max_skew_d")]),
})
