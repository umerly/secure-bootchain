IMAGE_NAME := yocto-ubuntu22
DOCKERFILE := Dockerfile
CONTAINER_NAME := yocto-build

USER_ID := $(shell id -u)
GROUP_ID := $(shell id -g)

# Check if docker is available, otherwise use podman
CONTAINER_CMD := $(if $(shell command -v docker 2>/dev/null),docker,podman)

.PHONY: docker run shell clean help

docker:
	$(CONTAINER_CMD) build \
		--build-arg USER_ID=$(USER_ID) \
		--build-arg GROUP_ID=$(GROUP_ID) \
		--tag $(IMAGE_NAME) \
		--file $(DOCKERFILE) .

run:
	$(CONTAINER_CMD) run --rm -it \
		--name $(CONTAINER_NAME) \
		-v "$(CURDIR):/workspace" \
		$(IMAGE_NAME)

shell:
	$(CONTAINER_CMD) exec --interactive --tty $(CONTAINER_NAME) /bin/bash

clean:
	$(CONTAINER_CMD) rmi $(IMAGE_NAME)

help:
	@echo "make docker  - Build the container image"
	@echo "make run     - Start the Yocto build container"
	@echo "make shell   - Open another shell in the running container"
	@echo "make clean   - Remove the container image"