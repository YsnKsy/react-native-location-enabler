#!/usr/bin/env bash
# PreToolUse hook (Bash): refuse a shell command that writes by hand into a
# file a tool regenerates (list in protected-paths.sh, shared with
# protect-generated.sh, which covers Edit/Write). Caught: in-place edits
# (sed -i, perl -i), redirections (> >>), tee, truncate, dd of=, and
# cp/mv/install/ln/rsync onto such a file. Still allowed: regenerating
# through the project scripts (yarn prepare, yarn install), git
# restore/checkout, rm.
# Word-based, not a shell parser: it catches the usual forms, not all.
set -uo pipefail
. "$(dirname "$0")/protected-paths.sh"

input=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$input")
[ -z "$cmd" ] && exit 0

# Project Bash scripts are allowed, but scripts under dependencies are not.
read -ra invocation <<<"${cmd}"
i=0
while [ "$i" -lt "${#invocation[@]}" ]; do
  case "${invocation[$i]}" in *=*|sudo|command|env) i=$((i + 1)) ;; *) break ;; esac
done
if [ "$i" -lt "${#invocation[@]}" ]; then
  executable="${invocation[$i]##*/}"
  argument="${invocation[$((i + 1))]:-}"
  case "$executable" in bash|sh)
    case "$argument" in node_modules/*.sh|*/node_modules/*.sh|./node_modules/*.sh)
      echo "Blocked: running scripts from node_modules is not allowed." >&2
      exit 2
      ;;
    esac
    ;;
  *)
    case "${invocation[$i]}" in node_modules/*.sh|*/node_modules/*.sh|./node_modules/*.sh)
      echo "Blocked: running scripts from node_modules is not allowed." >&2
      exit 2
      ;;
    esac
    ;;
  esac
fi
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cwd=$(jq -r '.cwd // empty' <<<"$input")
cwd="${cwd:-$root}"

normalize_path() {
  local p="$1" part out=""
  local absolute=0
  [[ "$p" = /* ]] && absolute=1
  local -a parts
  IFS='/' read -r -a parts <<< "$p"
  for part in "${parts[@]}"; do
    case "$part" in
      ""|.) ;;
      ..)
        if [[ "$out" = */* ]]; then out="${out%/*}"; else out=""; fi
        ;;
      *) out="${out:+$out/}$part" ;;
    esac
  done
  if (( absolute)); then
    printf '/%s' "$out"
  else
    printf '%s' "$out"
  fi
}

root=$(normalize_path "$root")
cwd=$(normalize_path "$cwd")
# The root, and its last component, as extended regexes, for the
# interpreter check below.
root_re=$(sed 's/[][\.*^$+?(){}|]/\\&/g' <<<"$root")
base="${root##*/}"
base_re=$(sed 's/[][\.*^$+?(){}|]/\\&/g' <<<"$base")
# A scripting interpreter, by name, path (`/usr/bin/python3`) or version
# (`python3.12`, `node22`), or run through npx (`tsx`, `ts-node`).
interp_re='(^|[[:space:];&|(/"'"'"'`$])(python[0-9.]*|pypy[0-9.]*|ruby[0-9.]*|perl[0-9.]*|node(js)?[0-9]*|bun|deno|php[0-9.]*|lua[0-9.]*|tsx|ts-node)([^A-Za-z0-9_.-]|$)'
# Protected paths as an interpreter names them (regexes), and how the path
# may go on (`lib/x`).
prot_res='lib yarn\.lock example/yarn\.lock example/android/app/debug\.keystore'
path_tail="(/[^[:space:]\"'\`;,)]*)?"
path_end='([^A-Za-z0-9_.-]|$)'
# Under the root: the absolute root, or the repository's name after a word
# start, quote, separator, `~` or `/` (`../<repo>/`, `~/…/<repo>/`).
rooted_re="(${root_re}/|(^|[/[:space:]\"'\`=(,:~])${base_re}/)"
# Relative to the working directory: after a word start, quote or
# separator, or a `/` after a computed prefix (`$PWD/`, `${…}/`,
# `cwd()+"/`), with an optional `./` or `../…`.
relative_ctx="(^|[[:space:]\"'\`=(,:]|[\"'\`+)}]/|\\\$[A-Za-z_][A-Za-z0-9_]*/)"

# check <path as written in the command>: exit 2 if it is protected.
check() {
  local p="$1" abs rel reason
  p="${p#[\"\']}"
  p="${p%[\"\']}"
  case "$p" in "" | -* | /dev/* | \&*) return 0 ;; esac
  case "$p" in /*) abs="$p" ;; *) abs="$cwd/${p#./}" ;; esac
  abs=$(normalize_path "$abs")
  case "$abs" in "$root"/*) ;; *) return 0 ;; esac
  rel="${abs#"$root"/}"
  reason=$(protected_reason "$rel")
  if [ -n "$reason" ]; then
    echo "Command blocked: it writes to $rel, which is $reason" >&2
    exit 2
  fi
}

# check_named <path an interpreter names>: the path, and the path as a
# directory (`--out lib`).
check_named() {
  local p
  p=$(sed -E 's#[^A-Za-z0-9_./-]$##' <<<"$1")
  check "$p"
  check "${p%/}/__guard__"
}

# Paths an interpreter command names under a protected name. When an
# interpreter (`python3`, `node`, `npx tsx`…) appears anywhere, the whole
# command is read, heredoc text, piped code and other commands included
# (`python3 x.py && ls lib` is refused too). Absolute paths and
# paths through the repository's name resolve from the root. A relative
# path resolves from the working directory; when it climbs (`../lib`,
# `src/../lib`) or the command changes directory (`cd`, `pushd`), the
# protected name it ends in is also checked from the root. Word-based: a
# name built at run time (`'l'+'ib'`, `join('l', 'ib')`) still
# goes through, and a protected name that is only read (`node lib/x.js`)
# or only mentioned is refused too. Not covered: a path written relative
# to a protected directory or its parent (`cd example && … 'yarn.lock'`,
# `os.chdir`), case variants on a case-insensitive disk (`LIB/`),
# interpreters it does not name (`bash -c`, `awk`, `osascript`).
names_re='(lib|yarn\.lock|debug\.keystore)'
scan=""
# A backslash-newline joins the words around it (`i\⏎os`).
bs_nl=$'\\\n'
joined="${cmd//"$bs_nl"/}"
if [[ $joined =~ $interp_re ]]; then
  scan="$joined"
  [[ $scan =~ $names_re ]] || scan=""
fi
if [ -n "$scan" ]; then
  moves=""
  [[ $cmd =~ (^|[^A-Za-z0-9_])(cd|pushd)([[:space:]]|$) ]] && moves=1
  climb='([A-Za-z0-9_.-]*/)*'
  for prot_re in $prot_res; do
    body="${prot_re}${path_tail}"
    while IFS= read -r m; do
      [ -n "$m" ] || continue
      case "$m" in
        *"$root/"*) p="${m#*"$root"/}" ;;
        *) p="${m#*"$base"/}" ;;
      esac
      check_named "$root/$p"
    done < <(grep -oE "${rooted_re}${climb}${body}${path_end}" <<<"$scan")
    while IFS= read -r m; do
      [ -n "$m" ] || continue
      m=$(sed -E "s#^${relative_ctx}##" <<<"$m")
      check_named "$m"
      case "/$m" in
        */../* | */./*) climbs=1 ;;
        *) climbs="" ;;
      esac
      if [ -n "$moves$climbs" ]; then
        check_named "$root/$(grep -oE "(^|/)${body}${path_end}\$" <<<"$m" | sed 's#^/##')"
      fi
    done < <(grep -oE "${relative_ctx}${climb}${body}${path_end}" <<<"$scan")
  done
fi

# One segment per simple command.
segs="${cmd//&&/$'\n'}"
segs="${segs//||/$'\n'}"
segs="${segs//;/$'\n'}"
segs="${segs//|/$'\n'}"

while IFS= read -r seg; do
  # Redirections: `> f`, `>> f`, `2> f` (not `2>&1`).
  while IFS= read -r redir; do
    [ -n "$redir" ] && check "$(sed -E 's/^[0-9]*>>?[[:space:]]*//' <<<"$redir")"
  done < <(grep -oE '[0-9]*>>?[[:space:]]*[^[:space:]<>&|;]+' <<<"$seg")

  read -ra toks <<<"$seg"
  i=0
  # Skip `VAR=value` prefixes and wrappers.
  while [ "$i" -lt "${#toks[@]}" ]; do
    case "${toks[$i]}" in *=* | sudo | command | env | xargs) i=$((i + 1)) ;; *) break ;; esac
  done
  [ "$i" -ge "${#toks[@]}" ] && continue
  word="${toks[$i]##*/}"
  args=("${toks[@]:$((i + 1))}")
  [ "${#args[@]}" -eq 0 ] && continue

  case "$word" in
    sed | gsed | perl)
      inplace=""
      for t in "${args[@]}"; do
        case "$t" in --in-place* | -[a-zA-Z]*i* | -i*) inplace=1 ;; esac
      done
      if [ -n "$inplace" ]; then
        for t in "${args[@]}"; do check "$t"; done
      fi
      ;;
    tee | truncate)
      for t in "${args[@]}"; do check "$t"; done
      ;;
    dd)
      for t in "${args[@]}"; do
        case "$t" in of=*) check "${t#of=}" ;; esac
      done
      ;;
    cp | mv | install | ln | rsync)
      check "${args[$((${#args[@]} - 1))]}"
      ;;
  esac
done <<<"$segs"
exit 0
