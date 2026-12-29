VIMPROG ?= vim

.PHONY: test unit screen

test: unit screen

unit:
	$(VIMPROG) -u NONE -i NONE -N -es --cmd 'set rtp^=.' -S test/run.vim </dev/null

screen:
	VIMPROG=$(VIMPROG) test/screen.sh
