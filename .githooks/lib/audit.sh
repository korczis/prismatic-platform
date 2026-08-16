#!/usr/bin/env bash
# Canonical JSONL audit appender, shared by .githooks/pre-push and available to
# .githooks/pre-commit and .githooks/pre-merge-commit.
#
# 🇨🇿 Proč tenhle soubor vznikl: `.githooks/pre-push` ho sourcuje od chvíle, kdy
# byl napsaný, ale v repozitáři NIKDY neexistoval. Hook má pro ten případ
# degradaci na no-op:
#
#     if [ -f "$PROJECT_ROOT/.githooks/lib/audit.sh" ]; then
#         . "$PROJECT_ROOT/.githooks/lib/audit.sh"
#     else
#         audit_append() { :; }
#     fi
#
# Ta degradace je míněná pro částečný checkout. Jenže částečný checkout byl
# kanonický strom, takže `audit_append` byl no-op VŽDY a všechny čtyři zápisy
# v pre-push (prepush_bypass_switch_used, prepush_zola_lock_rejected,
# prepush_heavy_gates_skipped, prepush_gate_not_enforcing) mizely do prázdna —
# zatímco hook na obrazovku tiskl „recorded in .aiad/audit/bypass_attempts.jsonl".
# Brána tvrdila, že vede záznam, který nevedla. Nejstarší důkaz: poslední
# záznam v tom ledgeru byl z 2026-03-07, tedy pět měsíců starý.
#
# Sourcing MUSÍ zůstat bez vedlejších efektů — soubor jen definuje funkce.
#
# Schema is fixed by the existing ledger and must not be extended here:
#   {"timestamp":"…Z","type":"…","user":"…","hostname":"…","details":"…"}

# Repo root is derived from this file's own location, NOT from `git rev-parse`.
# A leaked GIT_DIR overrides repository discovery and survives `cd`, which in
# this repo has already redirected hook-side git calls at the shared repository.
# The path is structural: <root>/.githooks/lib/audit.sh.
#
# Resolved once, at source time, because BASH_SOURCE is only meaningful while
# this file is being read. `:-$0` keeps it defined under `set -u` in a shell
# without BASH_SOURCE, where it degrades to the reporting path below rather
# than aborting the caller.
__AUDIT_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd)"

__audit_root() {
    [ -n "${__AUDIT_LIB_DIR:-}" ] || return 1
    local here
    here="$(cd "$__AUDIT_LIB_DIR/../.." 2>/dev/null && pwd)" || return 1
    # Guard against resolving to "/" when the library was copied somewhere
    # shallow: writing an audit ledger to the filesystem root is never right.
    [ "$here" != "/" ] || return 1
    printf '%s' "$here"
}

# Escape a value for embedding in a JSON string.
#
# 🇨🇿 Proč ne prosté vložení: ledger už obsahuje řádek, kde neescapovaný
# uvozovkový obsah rozbil JSON. Zápis, který nejde strojově přečíst, je pro
# audit stejně bezcenný jako žádný zápis.
__audit_json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"      # backslash first, or it doubles the escapes below
    s="${s//\"/\\\"}"
    s="${s//$'\t'/\\t}"
    s="${s//$'\r'/\\r}"
    s="${s//$'\n'/\\n}"
    printf '%s' "$s"
}

# audit_append <ledger-file> <type> [details]
#
# Appends one JSONL record to .aiad/audit/<ledger-file>.
#
# ALWAYS returns 0. Callers run under `set -e` and every one of them decides its
# verdict BEFORE recording it, so a failed audit write must never turn into a
# lost or inverted verdict. A write that cannot happen is reported on stderr
# instead of being silently dropped — silence is what made the missing library
# invisible for five months in the first place.
audit_append() {
    local ledger="${1:-}"
    local type="${2:-}"
    local details="${3:-}"

    if [ -z "$ledger" ] || [ -z "$type" ]; then
        printf '[audit] refusing to append without ledger and type\n' >&2
        return 0
    fi

    local root
    if ! root="$(__audit_root)"; then
        printf '[audit] cannot resolve repository root; %s not recorded\n' "$type" >&2
        return 0
    fi

    local dir="$root/.aiad/audit"
    if ! mkdir -p "$dir" 2>/dev/null; then
        printf '[audit] cannot create %s; %s not recorded\n' "$dir" "$type" >&2
        return 0
    fi

    local ts user host
    ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    user="${USER:-$(id -un 2>/dev/null || printf 'unknown')}"
    host="$(hostname 2>/dev/null || printf 'unknown')"

    # Each ledger has its OWN established schema and its own consumers. Writing
    # one ledger's shape into another does not merely look untidy — it makes the
    # record invisible.
    #
    # 🇨🇿 Konkrétně: `.githooks/pre-commit` čte z enforcement-breach.jsonl pole
    # `"ts"` sedem (`s/.*"ts":"\([^"]*\)".*/\1/p`) a páruje podle času. Kdyby sem
    # tenhle appender zapsal `"timestamp"`, ten konzument by záznam TIŠE
    # přeskočil — tedy přesně ta vada, kterou má knihovna odstraňovat, jen o
    # patro níž. Naměřeno na existujícím ledgeru: 39 čitelných záznamů, 24 v
    # sedmipolém tvaru {ts,type,commit,branch,user,hostname,reason}, 15 v
    # pětipolém {ts,type,commit,user,hostname}. Ani jeden `timestamp`/`details`.
    #
    # `commit` and `branch` come from the caller via AUDIT_COMMIT / AUDIT_BRANCH
    # and default to empty. They are NOT derived here: resolving them would mean
    # calling git, and a leaked GIT_DIR would then stamp the record with another
    # repository's SHA. An empty field is honest; a wrong SHA is not.
    local ok=1
    case "$ledger" in
        enforcement-breach.jsonl)
            printf '{"ts":"%s","type":"%s","commit":"%s","branch":"%s","user":"%s","hostname":"%s","reason":"%s"}\n' \
                "$(__audit_json_escape "$ts")" \
                "$(__audit_json_escape "$type")" \
                "$(__audit_json_escape "${AUDIT_COMMIT:-}")" \
                "$(__audit_json_escape "${AUDIT_BRANCH:-}")" \
                "$(__audit_json_escape "$user")" \
                "$(__audit_json_escape "$host")" \
                "$(__audit_json_escape "$details")" \
                >> "$dir/$ledger" 2>/dev/null || ok=0
            ;;
        *)
            printf '{"timestamp":"%s","type":"%s","user":"%s","hostname":"%s","details":"%s"}\n' \
                "$(__audit_json_escape "$ts")" \
                "$(__audit_json_escape "$type")" \
                "$(__audit_json_escape "$user")" \
                "$(__audit_json_escape "$host")" \
                "$(__audit_json_escape "$details")" \
                >> "$dir/$ledger" 2>/dev/null || ok=0
            ;;
    esac

    if [ "$ok" -ne 1 ]; then
        printf '[audit] append to %s failed; %s not recorded\n' "$dir/$ledger" "$type" >&2
    fi

    return 0
}
