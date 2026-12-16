# Shared by guard-commit.sh: the layer of a path, for the "one layer per
# commit" convention (AGENTS.md, Conventions).
#
# layer_of <path relative to the repository root>
# Prints the layer, or nothing for a file that goes with any layer
# (lockfiles, manifests, changelog, root tool configs).
layer_of() {
  case "$1" in
    CHANGELOG.md | package.json | yarn.lock | example/yarn.lock | example/package.json) ;;
    android/*) echo android ;;
    src/*) echo js ;;
    example/*) echo example ;;
    .github/* | scripts/*) echo ci ;;
    .claude/* | CLAUDE.md | AGENTS.md | .mcp.json | .worktreeinclude) echo claude ;;
    *.md) echo docs ;;
    *) ;;
  esac
}

# mixed_layers <layer…>: prints the layers if they break the convention,
# nothing otherwise. docs go with any one layer (the docs of the change).
mixed_layers() {
  local uniq
  uniq=$(printf '%s\n' "$@" | grep -vx 'docs' | grep -v '^$' | sort -u | tr '\n' ' ')
  uniq="${uniq% }"
  case "$uniq" in
    "" | android | js | example | ci | claude) ;;
    *) echo "$uniq" ;;
  esac
}
