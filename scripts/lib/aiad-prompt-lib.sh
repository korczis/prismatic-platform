#!/usr/bin/env bash
# Shared discovery/resolution contract for the AIAD prompt toolchain.
#
# Contract: docs/architecture/adr/ADR-025-aiad-prompt-artifact-contract.md
#   - artifact  = *.prompt.md directly in the canonical root (flat, no symlinks)
#   - id        = filename without the .prompt.md suffix
#   - registry  = PROMPT_REGISTRY.md manifest table between the
#                 aiad-prompt-manifest:begin/end markers
#
# Sourced by: aiad-prompt-list.sh, aiad-prompt-render.sh,
#             aiad-prompt-validate.sh, validate-prompt-registry-integration.sh
#
# Every function here is read-only. Test overrides:
#   AIAD_PROMPT_REPO_ROOT  — repository root (default: git rev-parse)
#   AIAD_PROMPT_ROOT       — canonical prompt root (default: <repo>/.aiad/prompts)

[[ -n "${AIAD_PROMPT_LIB_LOADED:-}" ]] && return 0
AIAD_PROMPT_LIB_LOADED=1

aiad_prompt_repo_root() {
  if [[ -n "${AIAD_PROMPT_REPO_ROOT:-}" ]]; then
    printf '%s\n' "${AIAD_PROMPT_REPO_ROOT}"
    return 0
  fi
  local root
  if root="$(git rev-parse --show-toplevel 2>/dev/null)" && [[ -d "${root}" ]]; then
    printf '%s\n' "${root}"
    return 0
  fi
  return 1
}

aiad_prompt_root() {
  if [[ -n "${AIAD_PROMPT_ROOT:-}" ]]; then
    printf '%s\n' "${AIAD_PROMPT_ROOT}"
    return 0
  fi
  local repo
  repo="$(aiad_prompt_repo_root)" || return 1
  printf '%s/.aiad/prompts\n' "${repo}"
}

# Canonicalize a path without requiring GNU realpath (portable to macOS bash 3.2+).
# Resolves the PARENT directory physically; does not follow a final-component symlink
# (callers reject symlinks separately via -L).
aiad_prompt_canonical() {
  local path="$1" dir base
  dir="$(dirname -- "${path}")"
  base="$(basename -- "${path}")"
  dir="$(cd -- "${dir}" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s\n' "${dir}" "${base}"
}

# Print artifact paths, one per line, LC_ALL=C sorted (deterministic).
# Flat root only; regular files only (symlinks excluded by -type f).
aiad_prompt_discover() {
  local root
  root="$(aiad_prompt_root)" || return 1
  [[ -d "${root}" ]] || return 1
  find "${root}" -maxdepth 1 -type f -name '*.prompt.md' 2>/dev/null | LC_ALL=C sort
}

# id = basename without .prompt.md
aiad_prompt_id() {
  local base
  base="$(basename -- "$1")"
  printf '%s\n' "${base%.prompt.md}"
}

# Resolve a user-supplied identifier (id or filename) to an artifact path.
# stdout: resolved path. Return codes:
#   0 resolved   2 invalid input (traversal/absolute/slash/empty)
#   3 not found  4 not a regular file / symlink / outside root
aiad_prompt_resolve() {
  local input="$1" root canon_root candidate canon
  root="$(aiad_prompt_root)" || return 3
  canon_root="$(cd -- "${root}" 2>/dev/null && pwd -P)" || return 3

  [[ -n "${input}" ]] || return 2
  case "${input}" in
    /*) return 2 ;;          # absolute path
    *..*) return 2 ;;        # traversal attempt
    */*) return 2 ;;         # nested paths are outside the flat contract
  esac

  if [[ "${input}" == *.prompt.md ]]; then
    candidate="${root}/${input}"
  else
    candidate="${root}/${input}.prompt.md"
  fi

  [[ -e "${candidate}" ]] || return 3
  [[ -L "${candidate}" ]] && return 4   # symlink (potential escape)
  [[ -f "${candidate}" ]] || return 4   # directory or special file

  canon="$(aiad_prompt_canonical "${candidate}")" || return 4
  [[ "$(dirname -- "${canon}")" == "${canon_root}" ]] || return 4

  printf '%s\n' "${canon}"
  return 0
}

# ---------------------------------------------------------------------------
# Variable grammar (ADR-025 §5)
# ---------------------------------------------------------------------------

# All {{...}} occurrences, one per line (may be empty; always returns 0).
aiad_prompt_raw_tokens() {
  grep -oE '\{\{[^}]*\}\}' -- "$1" 2>/dev/null || true
}

# True (0) if the token body is a Handlebars/Mustache control token we pass
# through: block open '#name [args]', block close '/name', or 'else'.
aiad_prompt_is_control_token() {
  local body="$1"
  case "${body}" in
    else) return 0 ;;
    '#'*)
      [[ "${body#\#}" =~ ^[a-z][a-z0-9_]*([[:space:]].*)?$ ]] && return 0
      return 1
      ;;
    '/'*)
      [[ "${body#/}" =~ ^[a-z][a-z0-9_]*$ ]] && return 0
      return 1
      ;;
    *) return 1 ;;
  esac
}

# Unique bare variable identifiers (control tokens excluded, defaults reduced
# to their identifier), LC_ALL=C sorted. Always returns 0.
aiad_prompt_extract_vars() {
  local file="$1" token body ident
  aiad_prompt_raw_tokens "${file}" | while IFS= read -r token; do
    body="${token:2:${#token}-4}"
    aiad_prompt_is_control_token "${body}" && continue
    ident="${body%%[[:space:]|]*}"
    [[ "${ident}" =~ ^[a-z][a-z0-9_]*$ ]] || continue
    printf '%s\n' "${ident}"
  done | LC_ALL=C sort -u
}

# Count of unique variables — always a single clean integer.
aiad_prompt_var_count() {
  local n
  n="$(aiad_prompt_extract_vars "$1" | grep -c . )" || n=0
  printf '%s\n' "${n}"
}

# ---------------------------------------------------------------------------
# Registry manifest (ADR-025 §7, Model B)
# ---------------------------------------------------------------------------

aiad_prompt_registry_file() {
  local root
  root="$(aiad_prompt_root)" || return 1
  printf '%s/PROMPT_REGISTRY.md\n' "${root}"
}

# Manifest rows as 'id|file|status|version|title' lines (always returns 0;
# empty output when no manifest block exists).
aiad_prompt_registry_rows() {
  local reg
  reg="$(aiad_prompt_registry_file)" || return 0
  [[ -f "${reg}" ]] || return 0
  awk '
    /<!-- aiad-prompt-manifest:begin -->/ { inside = 1; next }
    /<!-- aiad-prompt-manifest:end -->/   { inside = 0 }
    inside && /^\|/ {
      line = $0
      sub(/^\|[[:space:]]*/, "", line)
      sub(/[[:space:]]*\|[[:space:]]*$/, "", line)
      if (line ~ /^[-: |]+$/) next                # separator row
      n = split(line, cells, /[[:space:]]*\|[[:space:]]*/)
      if (n < 5) next
      if (cells[1] == "id" || cells[1] == "ID") next   # header row
      printf "%s|%s|%s|%s|%s\n", cells[1], cells[2], cells[3], cells[4], cells[5]
    }
  ' "${reg}"
}

# Status for an id from the manifest; prints status or nothing (return 1).
aiad_prompt_registry_status() {
  local id="$1" row
  while IFS='|' read -r rid _rfile rstatus _rversion _rtitle; do
    if [[ "${rid}" == "${id}" ]]; then
      printf '%s\n' "${rstatus}"
      return 0
    fi
  done < <(aiad_prompt_registry_rows)
  return 1
}

# Version for an id from the manifest; prints version or nothing (return 1).
aiad_prompt_registry_version() {
  local id="$1"
  while IFS='|' read -r rid _rfile _rstatus rversion _rtitle; do
    if [[ "${rid}" == "${id}" ]]; then
      printf '%s\n' "${rversion}"
      return 0
    fi
  done < <(aiad_prompt_registry_rows)
  return 1
}

aiad_prompt_status_is_valid() {
  case "$1" in
    active|experimental|historical|deprecated) return 0 ;;
    *) return 1 ;;
  esac
}

# First markdown H1 of a file (title-of-record fallback for display).
aiad_prompt_title() {
  local line
  line="$(grep -m1 '^# ' -- "$1" 2>/dev/null)" || true
  printf '%s\n' "${line#\# }"
}
