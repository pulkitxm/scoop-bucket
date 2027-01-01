#!/usr/bin/env bash
set -euo pipefail

release_manifest() {
  local name=$1 dir="$RUNNER_TEMP/$1"
  if [[ $(gh release view --repo "pulkitxm/$name" --json assets --jq "any(.assets[]; .name == \"$name.json\")") != true ]]; then
    echo "::notice::the latest $name release has no $name.json yet"
    return
  fi
  gh release download --repo "pulkitxm/$name" --dir "$dir" --pattern "$name.json" --pattern SHA256SUMS
  (cd "$dir" && grep " $name.json\$" SHA256SUMS | sha256sum -c - >/dev/null)
  jq -e '.version and ([.architecture[].hash] | length > 0 and all)' "$dir/$name.json" >/dev/null
  cp "$dir/$name.json" "bucket/$name.json"
}

quinjet_manifest() {
  local dir="$RUNNER_TEMP/quinjet" archive=quinjet-windows-x86_64.zip tag hash url
  tag="$(gh release view --repo pulkitxm/quinjet --json tagName --jq .tagName)"
  gh release download "$tag" --repo pulkitxm/quinjet --dir "$dir" --pattern SHA256SUMS
  hash="$(awk -v name="$archive" '$2 == name || $2 == "*" name { print $1 }' "$dir/SHA256SUMS")"
  [[ $hash =~ ^[0-9a-f]{64}$ ]]
  url="https://github.com/pulkitxm/quinjet/releases/download/$tag/$archive"
  jq --arg version "${tag#v}" --arg url "$url" --arg hash "$hash" \
    '.version = $version | .architecture."64bit".url = $url | .architecture."64bit".hash = $hash' \
    bucket/quinjet.json >"$dir/quinjet.json"
  cp "$dir/quinjet.json" bucket/quinjet.json
}

case ${1:-} in
quinjet) quinjet_manifest ;;
kimoyo | rasp | orbweave) release_manifest "$1" ;;
"")
  failed=""
  for name in kimoyo quinjet rasp orbweave; do
    bash "$0" "$name" || failed="$failed $name"
  done
  {
    echo "failed=$failed"
    echo "changed=$(git diff --name-only -- bucket | xargs)"
  } >>"$GITHUB_OUTPUT"
  ;;
*)
  echo "unknown project $1" >&2
  exit 1
  ;;
esac
