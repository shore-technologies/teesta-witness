SHELL := /usr/bin/env bash

# The teesta binary that builds the images. Download a release from
# https://github.com/shore-technologies/teesta/releases or build it from source.
TEESTA ?= teesta
ARMORED_WITNESS := extensions/armored-witness

.PHONY: help list smoke lint

help:
	@printf '%s\n' \
	  'make list    list the targets of this repository' \
	  'make smoke   check the family extensions without Docker or network access' \
	  'make lint    check the shell syntax of the scripts'

list:
	@$(TEESTA) list --extension $(ARMORED_WITNESS)

smoke:
	@TEESTA_BIN="$(TEESTA)" bash tests/smoke.sh

lint:
	@for script in $(ARMORED_WITNESS)/*.sh tests/*.sh; do bash -n "$$script" || exit 1; done
	@printf 'shell syntax is valid\n'
