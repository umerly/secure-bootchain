# Top-level Makefile: thin wrapper around scripts/build.sh, which builds Yocto
# images inside the yocto-ubuntu22 container. Each target runs the command of
# the same name in the script.
#
# Variables set on the command line are exported to the script, e.g.
#   make build IMAGE=volcano-image-dev MACHINE=stm32mp21-disco
# Run 'make help' for the list of targets and variables.

SCRIPT  := $(CURDIR)/scripts/build.sh
TARGETS := help docker-image init build shell clean-image clean

.DEFAULT_GOAL := help
.PHONY: $(TARGETS)

$(TARGETS):
	@"$(SCRIPT)" $@
