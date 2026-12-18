# Custom Icinga Web 2 image, build on top of the official icinga/icingaweb2
# image. This adds:
#   - A patched entrypoint that supports configuring keys with slashes
#     (by translating __ to / in the key name)
#   - Extra web modules not present in the upstream image
#   - some troubleshooting tools for when things aren't working (curl, ping,
#     less, etc.)
#
# This also includes a target that helps with further debugging with xdebug and
# sets the web files to be owned by www-data to allow live editing. The targets
# are as follows:
#   - release: image ready for production (default)
#   - debug: release, but with xdebug and permission changes for live edits
#
# If you build without specifying a target, it will build the release target.

# Build our custom entrypoint binary
# Ref: https://github.com/Icinga/docker-icingaweb2/issues/133
FROM golang:bookworm AS entrypoint

COPY entrypoint /entrypoint

WORKDIR /entrypoint
# Build as a static binary so we don't run into potential libc differences with
# the IcingaWeb2 image
RUN CGO_ENABLED=0 go build -o /out/entrypoint .

# Fetch the pinned Icinga Web 2 modules (see fetch-modules.sh)
FROM alpine:3.25 AS usr-share

RUN apk add --no-cache bash git

WORKDIR /usr-share
COPY fetch-modules.sh /
RUN /fetch-modules.sh

# Pull our base image in. This instance of the image will be the target to which
# we apply our modifications
FROM icinga/icingaweb2:2.14.1 AS base

# The base image switches to the www-data user, we need to switch to root to do
# our additions.
USER root

# Stop apt from prompting during the build
ARG DEBIAN_FRONTEND=noninteractive

# Upgrade the container packages and then add additional packages via apt.
# For new packages, keep package names in alphabetical order
RUN apt-get update &&\
	apt-get upgrade -y &&\
	apt-get install --no-install-recommends --no-install-suggests -y \
		curl iputils-ping less vim-tiny wget &&\
	apt-get clean &&\
	rm -vrf /var/lib/apt/lists/*

# Copy in our patched entrypoint binary.
COPY --from=entrypoint /out/entrypoint /entrypoint

# Copy our earlier downloaded updated modules into the base
COPY --from=usr-share /usr-share/. /usr/share/

# STAGE FOR DEBUGGING STUFF
FROM base AS debug

# Stop apt from prompting during the build (ARGs don't carry over between stages)
ARG DEBIAN_FRONTEND=noninteractive

# Additional packages installed via apt.
# Keep package names in alphabetical order
RUN apt-get update &&\
	apt-get install --no-install-recommends --no-install-suggests -y \
		php-xdebug &&\
	apt-get clean &&\
	rm -vrf /var/lib/apt/lists/*

# Enable XDebug Step Debugging and Develop modes
RUN echo "xdebug.mode=develop,debug\nxdebug.client_host=host.docker.internal" >> /etc/php/8.2/mods-available/xdebug.ini

# Xdebug Port
EXPOSE 9003

# Update the owner of the web files so we can edit them inside the container for debugging
RUN chown -R www-data:www-data /usr/share/icingaweb2

# Switch the user back to www-data so things run cleanly
USER www-data

# STAGE FOR RELEASED VERSION
# Keep this as the LAST stage.
# This ensures the default image is the release version, not debug.
FROM base AS release

# Switch the user back to www-data so things run cleanly
USER www-data
