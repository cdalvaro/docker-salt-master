#!/usr/bin/env bash

set -o errexit
set -o pipefail
set -o nounset

# Files that decide the content or the tags of the published images.
# Keep it in sync with the paths of the push event in publish.yml.
IMAGE_PATHS=(
  Dockerfile
  Dockerfile.gui
  .dockerignore
  entrypoint.sh
  assets
  VERSION
  VERSION_LTS
  .github/workflows/publish.yml
  .github/workflows/ci_tools.sh
)

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  export_image_tags
#   DESCRIPTION:  Prepare the tags for the Docker images.
#     ARGUMENTS:
#             1:  The GitHub output variable name.
#             2:  The release name.
#             3:  The release tag.
#             4:  The tag suffix.
#----------------------------------------------------------------------------------------------------------------------
function export_image_tags() {
  local TAG_NAME="${1:?GitHub output variable name required}"
  local RELEASE_NAME="${2:-Latest Release}"
  local RELEASE_TAG="${3:-latest}"
  local TAG_SUFFIX="$4"

  IMAGE_TAGS=("${RELEASE_TAG}")

  if [[ "${RELEASE_NAME,,}" =~ lts$ ]]; then
    IMAGE_TAGS+=('lts')
  fi
  echo "Tags: ${IMAGE_TAGS[*]}"

  TAGS=""
  for _IMAGE_TAG in "${IMAGE_TAGS[@]}"; do
    DOCKER_IMAGE="${IMAGE_NAME}:${_IMAGE_TAG}"
    [[ -n "${TAG_SUFFIX}" ]] && DOCKER_IMAGE="${DOCKER_IMAGE}-${TAG_SUFFIX}"
    echo "Docker Image: ${DOCKER_IMAGE}"

    [[ -z "${TAGS}" ]] && TAGS="${DOCKER_IMAGE}" || TAGS="${TAGS},${DOCKER_IMAGE}"
    for registry in ${EXTRA_REGISTRIES}; do
      TAGS="${TAGS},${registry}/${DOCKER_IMAGE}"
    done
  done

  echo "Images list: ${TAGS}"

  echo "${TAG_NAME}=${TAGS}" >>"${GITHUB_OUTPUT}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  export_release_type_from_labels
#   DESCRIPTION:  Get the release type from the PR labels and export it as a GitHub output variable.
#     ARGUMENTS:
#             1:  The GitHub output variable name.
#             2:  The PR labels in JSON format.
#----------------------------------------------------------------------------------------------------------------------
function export_release_type_from_labels() {
  local OUTPUT_ID="${1:?GitHub output variable name required}"
  local LABELS="$2"

  local TYPE='latest'
  if echo "$LABELS" | jq -e 'any(.[]; .name == "lts")' > /dev/null; then
    TYPE='lts'
  fi

  echo "Release type: ${TYPE}"

  echo "${OUTPUT_ID}=${TYPE}" >> "${GITHUB_OUTPUT}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  export_salt_version
#   DESCRIPTION:  Get the Salt version from the VERSION file and export it as a GitHub output variable.
#     ARGUMENTS:
#             1:  The GitHub output variable name.
#             2:  The release name.
#----------------------------------------------------------------------------------------------------------------------
function export_salt_version() {
  local OUTPUT_ID="${1:?GitHub output variable name required}"
  local RELEASE_NAME="${2:-Latest Release}"

  local VERSION_FILE="VERSION"
  if [[ "${RELEASE_NAME,,}" =~ lts$ ]]; then
    VERSION_FILE="VERSION_LTS"
  fi

  local SALT_VERSION
  SALT_VERSION=$(cat ${VERSION_FILE})

  echo "Salt version: ${SALT_VERSION}"

  echo "${OUTPUT_ID}=${SALT_VERSION}" >> "${GITHUB_OUTPUT}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  wait_for_main_build
#   DESCRIPTION:  Wait until the publish workflow has no build of a commit pushed to main left to finish,
#                 so a release of that commit can promote its images.
#                 It never fails: when the builds can not be read or they take too long, the release goes on,
#                 and it builds the images if it can not promote them.
#     ARGUMENTS:
#             1:  The commit sha.
#             2:  The maximum number of seconds to wait (default: 2700).
#             3:  The number of seconds between checks (default: 30).
#----------------------------------------------------------------------------------------------------------------------
function wait_for_main_build() {
  local COMMIT="${1:?commit sha required}"
  local TIMEOUT="${2:-2700}"
  local INTERVAL="${3:-30}"

  local unfinished elapsed=0
  while true; do
    if ! unfinished=$(gh api --method GET "repos/${GITHUB_REPOSITORY}/actions/workflows/publish.yml/runs" \
      -f head_sha="${COMMIT}" -f event=push --jq '[.workflow_runs[] | select(.status != "completed")] | length'); then
      echo "The builds of ${COMMIT} in main can not be read."
      return 0
    fi
    if [[ "${unfinished}" == 0 ]]; then
      echo "No build of ${COMMIT} in main is running."
      return 0
    fi
    if ((elapsed >= TIMEOUT)); then
      echo "The build of ${COMMIT} in main has not finished after ${elapsed} seconds."
      return 0
    fi
    echo "Waiting for the build of ${COMMIT} in main ..."
    sleep "${INTERVAL}"
    elapsed=$((elapsed + INTERVAL))
  done
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  find_image_to_promote
#   DESCRIPTION:  Look for the image published from main that is equivalent to the one of a release,
#                 so the release can reuse it instead of building it again.
#                 The image can be promoted when it is the same one in all the registries,
#                 it has the version of the release, and no file that produces the image has changed
#                 between the commit it was built from and the commit of the release.
#                 An image built on top of another one must also contain the layers of the one that is promoted:
#                 a build of main that fails after publishing the first image leaves the second one with the old base.
#                 Print its digest. Otherwise, explain the reason and return an error.
#     ARGUMENTS:
#             1:  The release tag.
#             2:  The tag suffix.
#             3:  The git ref/sha of the release (default: HEAD).
#             4:  The digest of the base image that is promoted, for an image built on top of it.
#----------------------------------------------------------------------------------------------------------------------
function find_image_to_promote() {
  local RELEASE_TAG="${1:?release tag required}"
  local TAG_SUFFIX="${2:-}"
  local HEAD_REF="${3:-HEAD}"
  local BASE_DIGEST="${4:-}"

  local SOURCE_TAG="latest${TAG_SUFFIX:+-${TAG_SUFFIX}}"

  local registry image digest DIGEST=""
  for registry in "" ${EXTRA_REGISTRIES}; do
    image="${registry:+${registry}/}${IMAGE_NAME}:${SOURCE_TAG}"
    if ! digest=$(docker buildx imagetools inspect "${image}" --format '{{json .Manifest}}' | jq -er '.digest'); then
      echo "${image} can not be read." >&2
      return 1
    fi
    if [[ -n "${DIGEST}" && "${digest}" != "${DIGEST}" ]]; then
      echo "${IMAGE_NAME}:${SOURCE_TAG} is not the same image in all the registries." >&2
      return 1
    fi
    DIGEST="${digest}"
  done

  # A multi-platform image has one configuration per platform: all of them must have the same labels
  local config labels
  if ! config=$(docker buildx imagetools inspect "${IMAGE_NAME}@${DIGEST}" --format '{{json .Image}}') ||
    ! labels=$(jq -ec '(if has("config") then [.] else [.[]] end)
      | map(.config.Labels | [."org.opencontainers.image.version", ."org.opencontainers.image.revision"])
      | unique | if length == 1 then .[0] else error("different labels") end' <<<"${config}"); then
    echo "The labels of ${IMAGE_NAME}:${SOURCE_TAG} can not be read." >&2
    return 1
  fi

  local version revision
  version=$(jq -r '.[0] // ""' <<<"${labels}")
  revision=$(jq -r '.[1] // ""' <<<"${labels}")

  if [[ "${version}" != "${RELEASE_TAG}" ]]; then
    echo "${IMAGE_NAME}:${SOURCE_TAG} has the version '${version}', not '${RELEASE_TAG}'." >&2
    return 1
  fi

  if [[ ! "${revision}" =~ ^[0-9a-f]{7,40}$ ]] || ! git rev-parse --verify --quiet "${revision}^{commit}" >/dev/null; then
    echo "${IMAGE_NAME}:${SOURCE_TAG} was built from an unknown commit: '${revision}'." >&2
    return 1
  fi

  if ! git diff --quiet "${revision}" "${HEAD_REF}" -- "${IMAGE_PATHS[@]}"; then
    echo "The files that produce the image have changed since ${IMAGE_NAME}:${SOURCE_TAG} was built (${revision})." >&2
    return 1
  fi

  # The layers of an image start with the ones of its base image, in the same order, on every platform
  if [[ -n "${BASE_DIGEST}" ]]; then
    local base_config
    if ! base_config=$(docker buildx imagetools inspect "${IMAGE_NAME}@${BASE_DIGEST}" --format '{{json .Image}}') ||
      ! jq -es 'def platforms: if has("config") then {"": .} else . end;
        (.[0] | platforms) as $base | (.[1] | platforms) as $image
        | all($base | keys[]; . as $platform
          | ($base[$platform].rootfs.diff_ids // []) as $layers
          | ($layers | length) > 0
            and ($image[$platform].rootfs.diff_ids // [])[:($layers | length)] == $layers)' \
        <<<"${base_config} ${config}" >/dev/null; then
      echo "${IMAGE_NAME}:${SOURCE_TAG} was not built on top of the base image that is promoted (${BASE_DIGEST})." >&2
      return 1
    fi
  fi

  echo "${IMAGE_NAME}:${SOURCE_TAG} (${DIGEST}) is version ${version}, built from ${revision}." >&2
  echo "${DIGEST}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  export_images_to_promote
#   DESCRIPTION:  Export, as the GitHub output variables 'base' and 'gui', the digests of the published images
#                 that a release can reuse. A value is empty when there is none, and that image has to be built.
#                 The SaltGUI image is only reused with the base image it was built on.
#     ARGUMENTS:
#             1:  The release tag.
#             2:  The git ref/sha of the release (default: HEAD).
#----------------------------------------------------------------------------------------------------------------------
function export_images_to_promote() {
  local RELEASE_TAG="${1:?release tag required}"
  local HEAD_REF="${2:-HEAD}"

  local BASE="" GUI=""
  if ! BASE=$(find_image_to_promote "${RELEASE_TAG}" "" "${HEAD_REF}"); then
    BASE=""
  elif ! GUI=$(find_image_to_promote "${RELEASE_TAG}" "gui" "${HEAD_REF}" "${BASE}"); then
    GUI=""
  fi

  echo "Base image to promote: ${BASE:-none, it has to be built}"
  echo "SaltGUI image to promote: ${GUI:-none, it has to be built}"

  echo "base=${BASE}" >>"${GITHUB_OUTPUT}"
  echo "gui=${GUI}" >>"${GITHUB_OUTPUT}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  promote_image
#   DESCRIPTION:  Add tags to an image that is already published, in each registry, without building it again.
#     ARGUMENTS:
#             1:  The digest of the image.
#             2:  The tags to add, as a comma-separated list of image references.
#----------------------------------------------------------------------------------------------------------------------
function promote_image() {
  local DIGEST="${1:?image digest required}"
  local TAGS="${2:?image tags required}"

  local tag
  for tag in ${TAGS//,/ }; do
    echo "Promoting ${tag%:*}@${DIGEST} to ${tag}"
    docker buildx imagetools create --tag "${tag}" "${tag%:*}@${DIGEST}"
  done
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  publish_image
#   DESCRIPTION:  Publish a multi-platform image from the images of each platform,
#                 which the build jobs have pushed by digest to the first registry.
#                 One image index is pushed with all the tags, so the image has the same digest in all the registries,
#                 as a release requires to promote it.
#     ARGUMENTS:
#             1:  The tags of the image, as a comma-separated list of image references.
#             2:  The image: base or gui.
#             3:  The directory with the digests: <directory>/digests-<architecture>/<image>.
#----------------------------------------------------------------------------------------------------------------------
function publish_image() {
  local TAGS="${1:?image tags required}"
  local IMAGE="${2:?image required}"
  local DIGESTS_DIR="${3:?digests directory required}"

  local args=() tag arch digest
  for tag in ${TAGS//,/ }; do
    args+=(--tag "${tag}")
  done
  for arch in ${ARCHITECTURES}; do
    if ! digest=$(cat "${DIGESTS_DIR}/digests-${arch}/${IMAGE}") || [[ ! "${digest}" =~ ^sha256:[0-9a-f]{64}$ ]]; then
      echo "The digest of the ${IMAGE} image for ${arch} is not valid: '${digest}'." >&2
      return 1
    fi
    echo "${IMAGE} image for ${arch}: ${IMAGE_NAME}@${digest}"
    args+=("${IMAGE_NAME}@${digest}")
  done

  docker buildx imagetools create \
    --annotation "index:org.opencontainers.image.description=https://github.com/${GITHUB_REPOSITORY}" "${args[@]}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  check_image_revision_reset
#   DESCRIPTION:  Ensure IMAGE_REVISION is reset to an empty string whenever a
#                 VERSION file is bumped. A Salt version bump starts a new image
#                 at revision 0; the IMAGE_REVISION suffix (_N) is only
#                 for re-releases of the same Salt version.
#     ARGUMENTS:
#             1:  The base git ref/sha to diff against.
#             2:  The head git ref/sha (default: HEAD).
#----------------------------------------------------------------------------------------------------------------------
function check_image_revision_reset() {
  local BASE_REF="${1:?base git ref required}"
  local HEAD_REF="${2:-HEAD}"

  local changed_version_files
  changed_version_files=$(git diff --name-only --diff-filter=d "${BASE_REF}...${HEAD_REF}" -- VERSION VERSION_LTS)

  if [[ -z "${changed_version_files}" ]]; then
    echo "No VERSION files changed; IMAGE_REVISION check not required."
    return 0
  fi

  echo "Changed VERSION file(s):"
  echo "${changed_version_files}"

  local image_revision
  image_revision=$(sed -n 's/^ENV IMAGE_REVISION="\(.*\)"/\1/p' Dockerfile)

  if [[ -n "${image_revision}" ]]; then
    echo "::error file=Dockerfile::A VERSION file was modified but IMAGE_REVISION is set to '${image_revision}'. Reset IMAGE_REVISION to \"\" when bumping a Salt version."
    return 1
  fi

  echo "OK: IMAGE_REVISION is reset to an empty string."
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  check_image_revision_changed
#   DESCRIPTION:  Ensure IMAGE_REVISION changes whenever image-producing code
#                 changes. Documentation, tests, and CI-only changes do not
#                 require a new image revision.
#     ARGUMENTS:
#             1:  The base git ref/sha to diff against.
#             2:  The head git ref/sha (default: HEAD).
#----------------------------------------------------------------------------------------------------------------------
function check_image_revision_changed() {
  local BASE_REF="${1:?base git ref required}"
  local HEAD_REF="${2:-HEAD}"

  local changed_version_files
  changed_version_files=$(git diff --name-only --diff-filter=d "${BASE_REF}...${HEAD_REF}" -- VERSION VERSION_LTS)
  if [[ -n "${changed_version_files}" ]]; then
    echo "Salt version changed; IMAGE_REVISION reset is checked separately."
    return 0
  fi

  local changed_image_files
  changed_image_files=$(git diff --name-only "${BASE_REF}...${HEAD_REF}" -- Dockerfile Dockerfile.gui entrypoint.sh assets)

  if [[ -z "${changed_image_files}" ]]; then
    echo "No image-producing files changed; IMAGE_REVISION change not required."
    return 0
  fi

  local base_image_revision head_image_revision
  base_image_revision=$(git show "${BASE_REF}:Dockerfile" | sed -n 's/^ENV IMAGE_REVISION="\(.*\)"/\1/p')
  head_image_revision=$(git show "${HEAD_REF}:Dockerfile" | sed -n 's/^ENV IMAGE_REVISION="\(.*\)"/\1/p')

  if [[ "${base_image_revision}" == "${head_image_revision}" ]]; then
    echo "::error file=Dockerfile::Image-producing files changed but IMAGE_REVISION remains '${head_image_revision}'. Increment IMAGE_REVISION."
    return 1
  fi

  echo "OK: IMAGE_REVISION changed from '${base_image_revision}' to '${head_image_revision}'."
}
