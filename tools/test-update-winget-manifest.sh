#!/usr/bin/env bash
#
# Checks `update-winget-manifest.sh` against a release that is not a release.
#
# The point of the update script is that it does nothing when there is nothing
# to do: no release, a release without the executable the manifest installs. A
# script that opens a pull request for nothing trains everyone to ignore its
# pull requests.
#
# The release is served over a directory that holds the files a release would
# hold, and the GitHub API is served by `tools/fake-curl.sh`, which
# answers the endpoints the script calls and refuses the ones that can only be
# used once — as GitHub does. A path that is not there is a 404, which is what
# the GitHub API answers for a repository without a release.

set -euo pipefail

here="$(cd "$(dirname "${0}")" && pwd)"
root="$(dirname "${here}")"

work="$(mktemp -d)"
cleanup() {
  rm -rf "${work}"
}
trap cleanup EXIT

failures=0
check() {
  if [[ "${2}" == "${3}" ]]
  then
    echo "  ok: ${1}"
  else
    echo "  FAILED: ${1}"
    echo "    expected: ${3}"
    echo "    got:      ${2}"
    failures=$((failures + 1))
  fi
}

# The number of lines of the given text that match the given pattern.
count_of() {
  printf '%s\n' "${1}" | grep -c -- "${2}" || true
}

# "failed" when the exit status is not zero, "passed" when it is.
outcome_of() {
  if [[ "${1}" -ne 0 ]]
  then
    echo "failed"
  else
    echo "passed"
  fi
}

api="https://api.github.test"
www="${work}/www"
mkdir -p "${www}/assets" "${work}/bin"

# The GitHub the script is run against is a `curl` that answers from a
# directory, on the path in place of the real one. The release's assets are
# files, and are given to the script as `file://` URLs.
cp "${root}/tools/fake-curl.sh" "${work}/bin/curl"
chmod +x "${work}/bin/curl"
export PATH="${work}/bin:${PATH}"
export FIXTURE_STATE="${work}/state"
export GITHUB_TOKEN=fixture-read
export GITHUB_OUTPUT="${work}/outputs"
unset WINGET_TOKEN MDOFFICE_WINGET_SUBMIT

export MDOFFICE_API="${api}"
export MDOFFICE_REPO="markdown-office/mdoffice"
export MDOFFICE_WINGET_OUTPUT="${work}/manifests"
export MDOFFICE_WINGET_BASE="microsoft/winget-pkgs"
export MDOFFICE_WINGET_FORK="markdown-office/winget-pkgs"

manifests="${work}/manifests"
directory="${manifests}/m/markdown-office/mdoffice"

echo "no release"
status=0
output="$("${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
count="$(count_of "${output}" 'No release')"
check "exits without an error" "${status}" "0"
check "says there is no release" "${count}" "1"
check "writes nothing" "$([[ -d "${directory}" ]] && echo yes || echo no)" "no"

echo "a release"
printf 'the windows binary\n' >"${www}/assets/mdoffice-1.2.3-windows-x64.exe"
sum="$(shasum -a 256 "${www}/assets/mdoffice-1.2.3-windows-x64.exe" | cut -d' ' -f1 | tr '[:lower:]' '[:upper:]')"

cat >"${FIXTURE_STATE}/release.json" <<JSON
{
  "tag_name": "v1.2.3",
  "published_at": "2026-10-20T10:00:00Z",
  "assets": [
    { "name": "mdoffice-1.2.3-windows-x64.exe", "browser_download_url": "file://${www}/assets/mdoffice-1.2.3-windows-x64.exe" }
  ]
}
JSON

status=0
output="$("${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
check "exits without an error" "${status}" "0"

version_manifest="${directory}/1.2.3/markdown-office.mdoffice.yaml"
installer_manifest="${directory}/1.2.3/markdown-office.mdoffice.installer.yaml"
locale_manifest="${directory}/1.2.3/markdown-office.mdoffice.locale.en-US.yaml"

check "writes the version manifest" "$([[ -f "${version_manifest}" ]] && echo yes || echo no)" "yes"
check "writes the installer manifest" "$([[ -f "${installer_manifest}" ]] && echo yes || echo no)" "yes"
check "writes the locale manifest" "$([[ -f "${locale_manifest}" ]] && echo yes || echo no)" "yes"

version_text="$(cat "${version_manifest}")"
check "names the package" "$(count_of "${version_text}" 'PackageIdentifier: markdown-office.mdoffice')" "1"
check "names the version" "$(count_of "${version_text}" 'PackageVersion: 1.2.3')" "1"
check "is a version manifest" "$(count_of "${version_text}" 'ManifestType: version')" "1"

installer_text="$(cat "${installer_manifest}")"
check "installs a portable command" "$(count_of "${installer_text}" 'InstallerType: portable')" "1"
check "names the command" "$(count_of "${installer_text}" '^- mdoffice$')" "1"
check "writes the url" "$(count_of "${installer_text}" 'assets/mdoffice-1.2.3-windows-x64.exe')" "1"
check "writes the checksum" "$(count_of "${installer_text}" "InstallerSha256: ${sum}")" "1"
check "writes the release date" "$(count_of "${installer_text}" 'ReleaseDate: 2026-10-20')" "1"
check "is an installer manifest" "$(count_of "${installer_text}" 'ManifestType: installer')" "1"

locale_text="$(cat "${locale_manifest}")"
check "names the package" "$(count_of "${locale_text}" 'PackageIdentifier: markdown-office.mdoffice')" "1"
check "is a locale manifest" "$(count_of "${locale_text}" 'ManifestType: defaultLocale')" "1"

check_schema() {
  local file="$1" kind="$2"
  local header="# yaml-language-server: \$schema=https://aka.ms/winget-manifest.${kind}.1.28.0.schema.json"
  check "${kind} uses the 1.28 schema" "$(head -n 1 "${file}")" "${header}"
  check "${kind} declares 1.28" "$(grep -Fx -c 'ManifestVersion: 1.28.0' "${file}" || true)" "1"
}

check_schema "${version_manifest}" version
check_schema "${installer_manifest}" installer
check_schema "${locale_manifest}" defaultLocale

echo "a release without the windows asset"
cat >"${FIXTURE_STATE}/release.json" <<JSON
{
  "tag_name": "v1.2.3",
  "published_at": "2026-10-20T10:00:00Z",
  "assets": [
    { "name": "mdoffice-1.2.3-macos-arm64", "browser_download_url": "file://${www}/assets/mdoffice-1.2.3-macos-arm64" }
  ]
}
JSON

status=0
output="$("${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
outcome="$(outcome_of "${status}")"
count="$(count_of "${output}" 'no asset named mdoffice-1.2.3-windows-x64.exe')"
check "fails" "${outcome}" "failed"
check "says which asset is missing" "${count}" "1"

# The workflow runs every day and the release does not change every day, so the
# second run for a version is the ordinary case rather than an accident. It has
# to succeed: the branch is there already and the pull request is open already,
# and GitHub refuses both a reference that exists and a second pull request for
# the same branch.
echo "the same release, twice, with the pull request open"
cat >"${FIXTURE_STATE}/release.json" <<JSON
{
  "tag_name": "v1.2.3",
  "published_at": "2026-10-20T10:00:00Z",
  "assets": [
    { "name": "mdoffice-1.2.3-windows-x64.exe", "browser_download_url": "file://${www}/assets/mdoffice-1.2.3-windows-x64.exe" }
  ]
}
JSON

export MDOFFICE_WINGET_SUBMIT="true"

echo "Microsoft already has the release"
status=0
output="$(FIXTURE_UPSTREAM_STATUS=200 "${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
check "succeeds without write access" "${status}" "0"
check "recognises the published manifest" "$(count_of "${output}" 'already published')" "1"
check "leaves the fork alone" "$([[ -e "${FIXTURE_STATE}/writes" ]] && echo no || echo yes)" "yes"

echo "the upstream check fails"
status=0
output="$(FIXTURE_UPSTREAM_STATUS=403 "${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
check "refuses an upstream API failure" "$(outcome_of "${status}")" "failed"
check "reports the upstream status" "$(count_of "${output}" '403')" "1"
check "no writes after a failed check" "$([[ -e "${FIXTURE_STATE}/writes" ]] && echo no || echo yes)" "yes"

echo "fork PR lookup unavailable"
status=0
output="$(FIXTURE_PULLS_STATUS=403 MDOFFICE_WINGET_OUTPUT="${work}/lookup" "${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
check "reports a failed PR lookup" "$(outcome_of "${status}")" "failed"
check "leaves all files available for upload" "$(find "${work}/lookup" -name '*.yaml' | grep -c yaml)" "3"

echo "a new release without a fork token"
status=0
output="$(MDOFFICE_WINGET_OUTPUT="${work}/fallback" "${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
check "succeeds with a manual submission" "${status}" "0"
check "warns that a pull request was not opened" "$(count_of "${output}" '::warning::')" "1"
check "requests an artifact only for a new version" "$(cat "${GITHUB_OUTPUT}")" "upload=true"
check "prepares all three manifests" "$(find "${work}/fallback" -name '*.yaml' | grep -c yaml)" "3"
check "never uses the read token to write" "$([[ -e "${FIXTURE_STATE}/writes" ]] && echo no || echo yes)" "yes"

export WINGET_TOKEN=fixture-write
echo "a fork with unrelated changes"
status=0
output="$(FIXTURE_COMPARISON=diverged "${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
check "refuses to submit unrelated changes" "$(outcome_of "${status}")" "failed"
check "leaves a divergent fork alone" "$([[ -e "${FIXTURE_STATE}/writes" ]] && echo no || echo yes)" "yes"

status=0
output="$("${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
check "the first run exits without an error" "${status}" "0"
count="$(count_of "${output}" 'The pull request is')"
check "the first run opens the pull request" "${count}" "1"
before="$(cat "${FIXTURE_STATE}/writes")"
: >"${GITHUB_OUTPUT}"

status=0
output="$("${root}/tools/update-winget-manifest.sh" 2>&1)" || status=$?
check "the second run exits without an error" "${status}" "0"
count="$(count_of "${output}" 'is already open')"
check "the second run says the pull request is open" "${count}" "1"
check "does not write again for an open PR" "$(cat "${FIXTURE_STATE}/writes")" "${before}"

check "no artifact for a current PR" "$(cat "${GITHUB_OUTPUT}")" ""
printf 'updated executable\n' >"${www}/assets/mdoffice-1.2.3-windows-x64.exe"
output="$("${root}/tools/update-winget-manifest.sh" 2>&1)"
check "flags an outdated checksum" "$(count_of "${output}" 'Manifest differs')" "1"
check "offers corrected files" "$(cat "${GITHUB_OUTPUT}")" "upload=true"
check "preserves the reviewed branch" "$(cat "${FIXTURE_STATE}/writes")" "${before}"

# Where the files are written in the repository, which is not where they are
# written on the disk. A manifest lives under `manifests/` in `winget-pkgs`, and
# the two paths are the same until one of them is wrong — which is what the
# version directory in the working directory looks like, and what made the path
# in the repository wrong without anything saying so.
written="$(cat "${FIXTURE_STATE}/files")"
for name in markdown-office.mdoffice.yaml markdown-office.mdoffice.installer.yaml markdown-office.mdoffice.locale.en-US.yaml
do
  # "at least once" rather than a count: the scenario above runs the script
  # twice, and what is being asked is where the file is written, not how often.
  check "writes ${name} under manifests/" \
    "$([[ "${written}" == *"manifests/m/markdown-office/mdoffice/1.2.3/${name}"* ]] && echo yes || echo no)" "yes"
done
check "writes nothing outside manifests/" \
  "$(count_of "${written}" '^m/markdown-office')" "0"

# The name of the branch, which is load-bearing: it ends up as the head of a
# pull request against another repository, and a head is named by a path in the
# API, where a component that is a version with dots in it cannot be read.
branch_name="$(awk '{print $1}' "${FIXTURE_STATE}/refs" | head -1)"
check "names the branch for the package and the version" \
  "${branch_name}" "mdoffice-1.2.3"
check "names the branch with no directory in it" \
  "$([[ "${branch_name}" == */* ]] && echo yes || echo no)" "no"

branch_sha="$(awk '{print $2}' "${FIXTURE_STATE}/refs" | head -1)"
check "starts at the verified common ancestor" "${branch_sha}" "the-head-of-the-fork"
check "never updates master" "$(count_of "${before}" 'heads/master')" "0"

if [[ "${failures}" -ne 0 ]]
then
  echo "${failures} check(s) failed."
  exit 1
fi
echo "all checks passed."
