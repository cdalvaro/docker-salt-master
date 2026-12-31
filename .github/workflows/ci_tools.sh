#!/usr/bin/env bash

set -o errexit
set -o pipefail
set -o nounset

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
  elif [[ "${RELEASE_NAME,,}" =~ sts$ ]]; then
    IMAGE_TAGS+=('sts')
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
  if echo "$LABELS" | jq -e 'any(.[]; .name == "sts")' > /dev/null; then
    TYPE='sts'
  elif echo "$LABELS" | jq -e 'any(.[]; .name == "lts")' > /dev/null; then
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
  elif [[ "${RELEASE_NAME,,}" =~ sts$ ]]; then
    VERSION_FILE="VERSION_STS"
  fi

  local SALT_VERSION
  SALT_VERSION=$(cat ${VERSION_FILE})

  echo "Salt version: ${SALT_VERSION}"

  echo "${OUTPUT_ID}=${SALT_VERSION}" >> "${GITHUB_OUTPUT}"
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
  changed_version_files=$(git diff --name-only --diff-filter=d "${BASE_REF}...${HEAD_REF}" -- VERSION VERSION_STS VERSION_LTS)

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
  changed_version_files=$(git diff --name-only --diff-filter=d "${BASE_REF}...${HEAD_REF}" -- VERSION VERSION_STS VERSION_LTS)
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
