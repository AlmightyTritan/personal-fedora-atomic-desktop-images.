# This stage is responsible for holding onto
# your config without copying it directly into
# the final image
FROM scratch AS stage-files
COPY ./files /files

# Copy modules
# The default modules are inside blue-build/modules
# Custom modules overwrite defaults
FROM scratch AS stage-modules
COPY ./modules /modules

# Bins to install
# These are basic tools that are added to all images.
# Generally used for the build process. We use a multi
# stage process so that adding the bins into the image
# can be added to the ostree commits.
FROM scratch AS stage-bins
COPY --from=ghcr.io/sigstore/cosign/cosign:v2.6.1 /ko-app/cosign /bins/cosign
COPY --from=ghcr.io/blue-build/cli:latest-installer \
  /out/bluebuild /bins/bluebuild
# Keys for pre-verified images
# Used to copy the keys into the final image
# and perform an ostree commit.
#
# Currently only holds the current image's
# public key.
FROM scratch AS stage-keys
COPY cosign.pub /keys/fedora-silverblue-htpc.pub


# Main image
FROM registry.gitlab.com/almightytritan/personal-fedora-atomic-desktop-images/fedora-silverblue-nvidia-open@sha256:fc29f703d4ebfedc2abff4bbb17bb418a53b6106939ef87481b5fcf260e8e1b6 AS fedora-silverblue-htpc
ARG RECIPE=./recipes/recipe-htpc.yml
ARG IMAGE_REGISTRY=localhost
ARG BB_BUILD_FEATURES=""
ARG CONFIG_DIRECTORY="/tmp/files"
ARG MODULE_DIRECTORY="/tmp/modules"
ARG IMAGE_NAME="fedora-silverblue-htpc"
ARG BASE_IMAGE="registry.gitlab.com/almightytritan/personal-fedora-atomic-desktop-images/fedora-silverblue-nvidia-open"
ARG FORCE_COLOR=1
ARG CLICOLOR_FORCE=1
ARG RUST_LOG_STYLE=always
# Key RUN
RUN --mount=type=bind,from=stage-keys,src=/keys,dst=/tmp/keys \
  mkdir -p /etc/pki/containers/ \
  && cp /tmp/keys/* /etc/pki/containers/

# Bin RUN
RUN --mount=type=bind,from=stage-bins,src=/bins,dst=/tmp/bins \
  mkdir -p /usr/bin/ \
  && cp /tmp/bins/* /usr/bin/
RUN --mount=type=bind,from=ghcr.io/blue-build/nushell-image:default,src=/nu,dst=/tmp/nu \
  mkdir -p /usr/libexec/bluebuild/nu \
  && cp -r /tmp/nu/* /usr/libexec/bluebuild/nu/
RUN \
--mount=type=bind,src=.bluebuild-scripts_a3cd3a07,dst=/scripts/,Z \
  /scripts/pre_build.sh

# Module RUNs
RUN \
--mount=type=bind,from=stage-files,src=/files,dst=/tmp/files,rw \
--mount=type=bind,from=ghcr.io/blue-build/modules/files:latest,src=/modules,dst=/tmp/modules,rw \
--mount=type=bind,src=.bluebuild-scripts_a3cd3a07,dst=/tmp/scripts/,Z \
  --mount=type=cache,dst=/var/cache/rpm-ostree,id=rpm-ostree-cache-fedora-silverblue-htpc-43,sharing=locked \
  --mount=type=cache,dst=/var/cache/libdnf5,id=dnf-cache-fedora-silverblue-htpc-43,sharing=locked \
/tmp/scripts/run_module.sh 'files' '{"type":"files","files":[{"source":"htpc/system","destination":"/"}]}'
RUN \
--mount=type=bind,from=stage-files,src=/files,dst=/tmp/files,rw \
--mount=type=bind,from=ghcr.io/blue-build/modules/dnf:latest,src=/modules,dst=/tmp/modules,rw \
--mount=type=bind,src=.bluebuild-scripts_a3cd3a07,dst=/tmp/scripts/,Z \
  --mount=type=cache,dst=/var/cache/rpm-ostree,id=rpm-ostree-cache-fedora-silverblue-htpc-43,sharing=locked \
  --mount=type=cache,dst=/var/cache/libdnf5,id=dnf-cache-fedora-silverblue-htpc-43,sharing=locked \
/tmp/scripts/run_module.sh 'dnf' '{"type":"dnf","repos":{"files":["https://negativo17.org/repos/fedora-steam.repo"],"copr":[{"name":"atim/heroic-games-launcher","chroot":"fedora-43-x86_64"}],"nonfree":"rpmfusion"},"install":{"packages":["heroic-games-launcher-bin"]}}'
RUN \
--mount=type=bind,from=stage-files,src=/files,dst=/tmp/files,rw \
--mount=type=bind,from=ghcr.io/blue-build/modules/signing:latest,src=/modules,dst=/tmp/modules,rw \
--mount=type=bind,src=.bluebuild-scripts_a3cd3a07,dst=/tmp/scripts/,Z \
  --mount=type=cache,dst=/var/cache/rpm-ostree,id=rpm-ostree-cache-fedora-silverblue-htpc-43,sharing=locked \
  --mount=type=cache,dst=/var/cache/libdnf5,id=dnf-cache-fedora-silverblue-htpc-43,sharing=locked \
/tmp/scripts/run_module.sh 'signing' '{"type":"signing"}'

RUN \
--mount=type=bind,src=.bluebuild-scripts_a3cd3a07,dst=/scripts/,Z \
  /scripts/post_build.sh

# Labels are added last since they cause cache misses with buildah
LABEL org.blue-build.build-id="b1870fa8-d52a-481c-b6e6-31bba11524d6"
LABEL org.opencontainers.image.title="fedora-silverblue-htpc"
LABEL org.opencontainers.image.description="A personal variant of Fedora Silverblue built for my HTPC"
LABEL org.opencontainers.image.source=""
LABEL org.opencontainers.image.base.digest="sha256:fc29f703d4ebfedc2abff4bbb17bb418a53b6106939ef87481b5fcf260e8e1b6"
LABEL org.opencontainers.image.base.name="registry.gitlab.com/almightytritan/personal-fedora-atomic-desktop-images/fedora-silverblue-nvidia-open:43"
LABEL org.opencontainers.image.created="2025-11-12T01:28:31.811293969+00:00"
LABEL io.artifacthub.package.readme-url=https://raw.githubusercontent.com/blue-build/cli/main/README.md