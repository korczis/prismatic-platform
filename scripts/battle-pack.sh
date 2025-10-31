#! /usr/bin/env bash
set -euo pipefail

# =========================
# PRISMATIC "ULTRA BATTLE" PACKER
# =========================
# Vytvoří:
#  - archives/prismatic-platform-<ts>-src.zip (+ SHA256, manifest, integrity test)
#  - volitelně archives/prismatic-platform-<ts>-rel.zip (pokud je _build/prod/rel nebo --build-release)
#
# Přepínače:
#   --src                 Vytvoř jen source ZIP (default, pokud není zadáno nic jiného)
#   --rel                 Vytvoř i release ZIP (pokud existuje _build/prod/rel/, nebo s --build-release)
#   --build-release       Před balením zkusí vyrobit release (mix do env prod)
#   --no-git-check        Nepožaduje čistý git working tree
#   --no-data             Vynechá složku data/ úplně (jinak se balí bez geonames *.zip)
#   --with-static         Přibalí priv/static i do source ZIPu (default: ne)
#   --outdir <path>       Cílová složka (default: archives)
#   --dry-run             Jen ukáže co by zabalil
#   --tag                 Vytvoří git tag v0-<ts>-pack
#   -v / --verbose        Upovídaný výstup
#   -h / --help           Tahle nápověda
#
# Předpoklady: zip, shasum, find, sed, awk, du, stat, grep
# Volitelně: git, mix

# ---------- CONFIG ----------
OUTDIR="archives"
DO_SRC=1
DO_REL=0
BUILD_REL=0
CHECK_GIT=1
INCLUDE_DATA=1
INCLUDE_STATIC_IN_SRC=0
DRY_RUN=0
MAKE_GIT_TAG=0
VERBOSE=0

# Co určitě zahrnout (kořenové položky + složky se zdrojáky)
INCLUDE_DIRS=(
  "AGENTS.md"
  "ALPHA_SQUAD_MISSION_COMPLETE.md"
  "ARCHER_SUPREME_*"
  "ARCHITECTURE_*.md"
  "BLACKBOARD_*.md"
  "CHANGELOG.md"
  "EMERGENCY_PROCEDURES.md"
  "ENFORCEMENT_DOCUMENTATION.md"
  "IMPLEMENTATION_SUMMARY*.md"
  "INTELLIGENCE_NAV_FIX.md"
  "justfile"
  "Dockerfile"
  "Dockerfile.*"
  "docker-compose*.yml"
  "apps"
  "bin"
  "cheetah"
  "config"
  "deploy"
  "docker"
  "docs"
  "escript"
  "examples"
  "lib"
  "scripts"
  "test"
)

# Přípony / typy souborů, které ve source ZIPu bereme
INCLUDE_GLOBS=(
  "*.ex" "*.exs" "*.heex" "*.leex" "*.eex"
  "*.md" "*.txt" "*.json" "*.yaml" "*.yml" "*.toml" "*.lock"
  "*.sh" "*.py" "*.sql" "*.cypher" "*.graphql"
  "*.js" "*.ts" "*.tsx" "*.css" "*.html" "*.svg"
)

# Vyloučení všeobecných bordelů
EXCLUDE_PATTERNS=(
  "*/_build/*"
  "*/deps/*"
  "*/cover/*"
  "*/logs/*"
  "*/tmp/*"
  "archives/*" "*/archives/*"
  "*/node_modules/*"
  "*.dump" "erl_crash.dump"
  "*/.DS_Store" "*/.git/*" "*/.idea/*" "*~" "*.swp"
)

# Speciální vyloučení pro data/
EXCLUDE_DATA_PATTERNS=(
  "data/geonames/*.zip"
  "data/geonames/fc_files/*"
)

# ---------- LOG/UTIL ----------
c_info()  { printf "\033[1;36m[INFO]\033[0m %s\n" "$*"; }
c_ok()    { printf "\033[1;32m[ OK ]\033[0m %s\n" "$*"; }
c_warn()  { printf "\033[1;33m[WARN]\033[0m %s\n" "$*"; }
c_err()   { printf "\033[1;31m[ERR ]\033[0m %s\n" "$*" >&2; }
c_dbg()   { [[ $VERBOSE -eq 1 ]] && printf "\033[2;37m[DBG ] %s\033[0m\n" "$*"; }

die() { c_err "$1"; exit 1; }

need() { command -v "$1" >/dev/null 2>&1 || die "Missing required tool: $1"; }

ts() { date +%Y%m%d-%H%M; }

# GNU vs BSD stat wrapper
filesize() {
  local f="$1"
  if stat -f%z "$f" >/dev/null 2>&1; then stat -f%z "$f"; else stat -c%s "$f"; fi
}

# ---------- ARGS ----------
while [[ $# -gt 0 ]]; do
  case "$1" in
    --src) DO_SRC=1 ;;
    --rel) DO_REL=1 ;;
    --build-release) BUILD_REL=1; DO_REL=1 ;;
    --no-git-check) CHECK_GIT=0 ;;
    --no-data) INCLUDE_DATA=0 ;;
    --with-static) INCLUDE_STATIC_IN_SRC=1 ;;
    --outdir) OUTDIR="${2:-archives}"; shift ;;
    --dry-run) DRY_RUN=1 ;;
    --tag) MAKE_GIT_TAG=1 ;;
    -v|--verbose) VERBOSE=1 ;;
    -h|--help)
      grep -E '^#( |$)' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) die "Unknown option: $1" ;;
  esac
  shift
done

# ---------- CHECKS ----------
need zip
need shasum
need find
need sed
need awk
need du
need stat
need grep

[[ -d "$OUTDIR" ]] || mkdir -p "$OUTDIR"

if [[ $CHECK_GIT -eq 1 ]] && command -v git >/dev/null 2>&1; then
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    if [[ -n "$(git status --porcelain)" ]]; then
      die "Git working tree is not clean. Commit/stash or use --no-git-check."
    fi
    c_ok "Git tree clean."
  fi
fi

STAMP="$(ts)"
SRC_ZIP="$OUTDIR/prismatic-platform-${STAMP}-src.zip"
REL_ZIP="$OUTDIR/prismatic-platform-${STAMP}-rel.zip"
MANIFEST="$OUTDIR/manifest-${STAMP}.txt"

# ---------- MAKE SOURCELIST ----------
build_find_prune_args() {
  local prune=()
  # obecné pruny
  prune+=( -path './.git' -o -path './_build' -o -path './deps' -o -path './archives' )
  prune+=( -o -path './**/cover' -o -path './**/logs' -o -path './**/tmp' )
  prune+=( -o -path './**/node_modules' )
  # priv/static jen když chceme
  if [[ $INCLUDE_STATIC_IN_SRC -eq 0 ]]; then
    prune+=( -o -path './**/priv/static' )
  fi
  # data/ – buď celé ven, nebo jen speciální vyloučení
  if [[ $INCLUDE_DATA -eq 0 ]]; then
    prune+=( -o -path './data' )
  fi
  printf "%s " "${prune[@]}"
}

is_included_dir() {
  local path="$1"
  for inc in "${INCLUDE_DIRS[@]}"; do
    if [[ "$path" == $inc ]]; then return 0; fi
    # hvězdička v kořenových položkách
    if [[ "$inc" == *"*"* ]] && [[ "$path" == $inc ]]; then return 0; fi
  done
  return 1
}

gen_source_list() {
  local prune_args
  prune_args="$(build_find_prune_args)"
  c_dbg "Prune args: $prune_args"

  # Sestavíme seznam explicitně přes find + filtry na přípony
  # Navíc respektujeme INCLUDE_DIRS: pro kořenové wildcardy si je rozšíříme.
  local roots=()
  for r in "${INCLUDE_DIRS[@]}"; do
    # expand globs safely
    shopt -s nullglob
    local expanded=( $r )
    shopt -u nullglob
    if [[ ${#expanded[@]} -eq 0 ]]; then
      roots+=( "$r" )
    else
      roots+=( "${expanded[@]}" )
    fi
  done

  # Pokud kořen neexistuje, ignoruj (třeba ARCHER_SUPREME_* když není)
  local valid_roots=()
  for r in "${roots[@]}"; do
    if [[ -e "$r" ]]; then valid_roots+=( "$r" ); fi
  done
  printf "%s\n" "${valid_roots[@]}" | sed 's|^\./||' >"$OUTDIR/.roots-${STAMP}.lst"

  # Sestavíme find výčet
  {
    while read -r root; do
      if [[ -f "$root" ]]; then
        echo "$root"
        continue
      fi
      if [[ -d "$root" ]]; then
        # find s pruny
        find "$root" \
          \( $(build_find_prune_args) \) -prune -o \
          -type f -print
      fi
    done <"$OUTDIR/.roots-${STAMP}.lst"
  } | sed 's|^\./||' >"$OUTDIR/.all-${STAMP}.lst"

  # Aplikuj globy na přípony + všeobecné exclude + data/geonames exclude
  local grep_include="$(printf '%s\n' "${INCLUDE_GLOBS[@]}" | sed 's/\./\\./g; s/\*/.*/g' | awk '{printf "%s%s", (NR>1?"|":""), $0}')"
  local grep_exclude="$(printf '%s\n' "${EXCLUDE_PATTERNS[@]}" "${EXCLUDE_DATA_PATTERNS[@]}" | sed 's/\./\\./g; s/\*/.*/g' | awk '{printf "%s%s", (NR>1?"|":""), $0}')"

  if [[ $INCLUDE_DATA -eq 1 ]]; then
    # EXCLUDE_DATA_PATTERNS platí, ale data/ není celé pryč
    :
  else
    # když je --no-data, data/ je už odříznuté v prune
    :
  fi

  awk '{print}' "$OUTDIR/.all-${STAMP}.lst" \
    | grep -E "$grep_include" \
    | grep -Ev "$grep_exclude" \
    | sort -u >"$OUTDIR/.src-${STAMP}.lst"

  local count
  count=$(wc -l <"$OUTDIR/.src-${STAMP}.lst" | tr -d ' ')
  c_ok "Souborů pro source ZIP: $count"
}

# ---------- ZIP HELPERS ----------
zip_from_list() {
  local listfile="$1"
  local zipname="$2"

  if [[ $DRY_RUN -eq 1 ]]; then
    c_info "[DRY-RUN] Zabalil bych do $zipname tyto soubory:"
    head -n 30 "$listfile" || true
    local total
    total=$(wc -l <"$listfile" | tr -d ' ')
    [[ "$total" -gt 30 ]] && echo "... ($total celkem)"
    return 0
  fi

  # zip čte seznam souborů ze stdin pomocí -@
  (cd . && zip -q --symlinks -@ "$zipname") <"$listfile"
}

write_manifest() {
  local listfile="$1"
  local manifest="$2"
  if [[ $DRY_RUN -eq 1 ]]; then
    c_info "[DRY-RUN] Vygeneroval bych manifest $manifest"
    return 0
  fi
  {
    echo "# Manifest for $listfile"
    echo "# Generated: $(date -Iseconds)"
    echo "# PWD: $(pwd)"
    echo
    echo "## Files:"
    cat "$listfile"
    echo
    echo "## Checksums (sha256):"
    # Opatrně: velké množství souborů => děláme po dávkách
    while IFS= read -r f; do
      if [[ -f "$f" ]]; then
        printf "%s  %s\n" "$(shasum -a 256 "$f" | awk '{print $1}')" "$f"
      fi
    done <"$listfile"
  } >"$manifest"
}

zip_integrity() {
  local zipname="$1"
  [[ $DRY_RUN -eq 1 ]] && return 0
  unzip -tq "$zipname" >/dev/null
}

zip_checksum() {
  local zipname="$1"
  [[ $DRY_RUN -eq 1 ]] && return 0
  shasum -a 256 "$zipname" | tee "${zipname}.sha256"
}

size_report() {
  local zipname="$1"
  [[ $DRY_RUN -eq 1 ]] && return 0
  local bytes
  bytes=$(filesize "$zipname")
  local human
  human=$(du -h "$zipname" | awk '{print $1}')
  c_ok "ZIP: $zipname ($human, ${bytes}B)"
  # žluté varování, když přes 150 MB
  if [[ "$bytes" -gt $((150*1024*1024)) ]]; then
    c_warn "Velký balík (>150MB). Zvaž --no-data nebo další exclude."
  fi
}

# ---------- RELEASE ----------
build_release() {
  command -v mix >/dev/null 2>&1 || die "mix not found, cannot build release. Use --rel only when release exists."
  c_info "Build release (prod)..."
  MIX_ENV=prod mix do deps.get, compile, release
  c_ok "Release build hotovo."
}

pack_release_zip() {
  local zipname="$1"

  if [[ $DRY_RUN -eq 1 ]]; then
    c_info "[DRY-RUN] Release ZIP bych vytvářel z _build/prod/rel a priv/static"
    return 0
  fi

  if [[ ! -d "_build/prod/rel" ]]; then
    c_warn "Nenalezen _build/prod/rel — release ZIP přeskočen."
    return 0
  fi

  # priv/static se bere z web appky, pokud existuje
  local static_dir="apps/prismatic_web/priv/static"
  if [[ -d "$static_dir" ]]; then
    zip -rq "$zipname" _build/prod/rel/ "$static_dir" \
      -x '*/logs/*' '*/tmp/*' '*.dump' 'erl_crash.dump'
  else
    zip -rq "$zipname" _build/prod/rel/ \
      -x '*/logs/*' '*/tmp/*' '*.dump' 'erl_crash.dump'
  fi

  zip_integrity "$zipname"
  zip_checksum "$zipname" >/dev/null
  size_report "$zipname"
}

# ---------- MAIN ----------
c_info "Prismatic Ultra Battle Packer @ $(pwd)"
c_info "Timestamp: $STAMP"
c_info "Outdir:    $OUTDIR"

gen_source_list

# Manifest pro audity
write_manifest "$OUTDIR/.src-${STAMP}.lst" "$MANIFEST"
c_ok "Manifest: $MANIFEST"

# Source ZIP
if [[ $DO_SRC -eq 1 ]]; then
  c_info "Balení SOURCE ZIP -> $SRC_ZIP"
  zip_from_list "$OUTDIR/.src-${STAMP}.lst" "$SRC_ZIP"
  if [[ $DRY_RUN -eq 0 ]]; then
    zip_integrity "$SRC_ZIP"
    zip_checksum "$SRC_ZIP" >/dev/null
    size_report "$SRC_ZIP"
  fi
fi

# Release ZIP (volitelné)
if [[ $DO_REL -eq 1 ]]; then
  if [[ $BUILD_REL -eq 1 ]]; then
    build_release
  fi
  c_info "Balení RELEASE ZIP -> $REL_ZIP"
  pack_release_zip "$REL_ZIP"
fi

# Git tag (volitelně)
if [[ $MAKE_GIT_TAG -eq 1 ]] && command -v git >/dev/null 2>&1; then
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    local_tag="v0-${STAMP}-pack"
    if [[ $DRY_RUN -eq 1 ]]; then
      c_info "[DRY-RUN] Vytvořil bych git tag ${local_tag}"
    else
      git tag -a "$local_tag" -m "Pack artifacts at ${STAMP}"
      c_ok "Git tag $local_tag vytvořen."
    fi
  fi
fi

c_ok "HOTOVO."

