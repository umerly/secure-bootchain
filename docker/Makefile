IMAGE_NAME := yocto-ubuntu22
DOCKERFILE := Dockerfile

USER_ID := $(shell id -u)
GROUP_ID := $(shell id -g)

# Check if docker is available, otherwise use podman
CONTAINER_CMD := $(if $(shell command -v docker 2>/dev/null),docker,podman)

.PHONY: docker clean help

docker:
	$(CONTAINER_CMD) build \
		--build-arg USER_ID=$(USER_ID) \
		--build-arg GROUP_ID=$(GROUP_ID) \
		--tag $(IMAGE_NAME) \
		--file $(DOCKERFILE) .

clean:
	$(CONTAINER_CMD) rmi $(IMAGE_NAME)

help:
	@echo "make docker  - Build the container image"
	@echo "make clean   - Remove the container image"
	@echo
	@echo "Builds and shells are run from the top-level Makefile."
