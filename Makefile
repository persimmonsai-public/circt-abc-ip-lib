# circt-abc-ip-lib -- common entry points. See README.md.
J ?= 24
.PHONY: libs regress controls summary cw
libs:      ; tech/fetch_libs.sh
cw:        ; python3 rtl/cw/gen_cw.py
regress:   ; python3 flow/regress.py -j $(J)
summary:   ; python3 flow/regress.py --summary-only
controls:  ; python3 flow/controls.py
