#!/bin/bash
# signing-verify-recent.sh — audit recent commits for signature status.
#
# Usage:
#   bash scripts/git/signing-verify-recent.sh [N] [ref]
#
#   N    number of commits to check (default: 20)
#   ref  starting ref (default: HEAD)
#
# Exit code is nonzero if any checked commit is unsigned or has a bad
# signature — usable as a CI/audit gate, not just a local report.

set -uo pipefail

N="${1:-20}"
REF="${2:-HEAD}"

RED=$'\e[0;31m'; YELLOW=$'\e[1;33m'; GREEN=$'\e[0;32m'; NC=$'\e[0m'

BAD=0
CHECKED=0

while IFS= read -r sha; do
    CHECKED=$((CHECKED + 1))
    status="$(git log -1 --format='%G?' "$sha")"
    subject="$(git log -1 --format='%s' "$sha" | cut -c1-60)"
    author="$(git log -1 --format='%an' "$sha")"

    case "$status" in
        G)
            echo "${GREEN}✓ signed  ${NC} ${sha:0:8}  ${author}: ${subject}"
            ;;
        U)
            echo "${YELLOW}~ unknown ${NC} ${sha:0:8}  ${author}: ${subject}  (signed but signer not in allowedSignersFile)"
            ;;
        E)
            echo "${YELLOW}~ unverif.${NC} ${sha:0:8}  ${author}: ${subject}  (signed but signature could not be checked, e.g. missing public key)"
            ;;
        N)
            echo "${RED}✗ unsigned${NC} ${sha:0:8}  ${author}: ${subject}"
            BAD=$((BAD + 1))
            ;;
        B|X|Y|R)
            echo "${RED}✗ bad(${status})${NC} ${sha:0:8}  ${author}: ${subject}"
            BAD=$((BAD + 1))
            ;;
        *)
            echo "${YELLOW}? ${status}${NC} ${sha:0:8}  ${author}: ${subject}"
            ;;
    esac
done < <(git log -n "$N" --format='%H' "$REF")

echo
echo "checked ${CHECKED} commit(s), ${BAD} unsigned/bad"
[ "$BAD" -eq 0 ]
