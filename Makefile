VIM ?= vim

.PHONY: test unit screen

test: unit screen

unit:
	$(VIM) -u NONE -i NONE -N -es --cmd 'set rtp^=.' -S test/run.vim </dev/null

screen:
	test/screen.sh
