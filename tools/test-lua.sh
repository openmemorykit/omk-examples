#!/bin/sh
# Lua checks for the Lua example: syntax of every shipped file, then busted.
# Needs Docker only (no Lua on the host). Run from anywhere.
set -eu

worktree=$(cd "$(dirname "$0")/.." && pwd)
repository=$(dirname "$(cd "$worktree" && git rev-parse --path-format=absolute --git-common-dir)")
image=omk-examples-lua-test

fixtures=node_modules/@openmemorykit/ui/fixtures/vocabularies.json
if [ ! -f "$worktree/$fixtures" ]; then
  echo "tools/test-lua.sh: $fixtures is missing: run npm ci first (the kit ships the fixtures the fake OmkUi is compared to)." >&2
  exit 1
fi

docker build -q -t "$image" -f "$worktree/tools/lua-test.Dockerfile" "$worktree/tools" > /dev/null

# A linked worktree keeps its git data in the main repository: mount both at
# their host paths. In the main repository itself there is only one mount.
mounts="-v $worktree:$worktree:ro"
if [ "$repository" != "$worktree" ]; then mounts="$mounts -v $repository:$repository:ro"; fi

run_in_image() {
  # shellcheck disable=SC2086
  docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp $mounts -w "$worktree" "$image" "$@"
}

run_in_image sh -c 'find omk_example_lua -name "*.lua" -print0 | xargs -0 -r -n1 luac5.4 -p'
run_in_image busted --lpath='./?.lua' --pattern=_spec test/omk_example_lua test/support
