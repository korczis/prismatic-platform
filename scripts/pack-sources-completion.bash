#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════════════════
# pack-sources.sh — shell completion (bash + zsh via bashcompinit)
# ═══════════════════════════════════════════════════════════════════════════════
#
# Install (one-shot):
#   source scripts/pack-sources-completion.bash
#
# Persistent:
#   echo "source $(pwd)/scripts/pack-sources-completion.bash" >> ~/.bashrc
#   echo "source $(pwd)/scripts/pack-sources-completion.bash" >> ~/.zshrc
#
# Covers the canonical v6 flag surface. Run scripts/pack-sources.sh --help for the authoritative list.
# ═══════════════════════════════════════════════════════════════════════════════

_pack_sources_completions() {
    local cur prev opts profiles formats
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"

    opts="\
--help -h --version -v --verbose -q --quiet --debug \
--profile --format --compress --output-dir --outdir --parallel \
--manifest --no-manifest --list --print-list \
--dry-run --json --estimate \
--verify --diff-manifest \
--since --changed --recent-days --app \
--git --no-git --depth \
--source --no-source --tests --no-tests --docs --no-docs --aiad --no-aiad \
--claude-context --no-claude-context --session --no-session --infra --no-infra \
--include-lockfiles --include-vendor --include-generated --include-static --include-large-data --include-reports \
--max-file-mb --max-archive-mb --warn-large-files \
--include --exclude --sweep --llm-meta --no-llm-meta \
--snapshot --ci --name --intent --focus --prev-manifest \
--artifact-bundle --no-artifact-bundle --keep-root-outputs --allow-dirty --non-interactive \
--fast --brutal --full --llm --upload --garden --mycelial --osint --split --split-size \
--with-tests --with-docs --with-scripts --with-infra --with-lean --all"

    profiles="default balanced core claude chatgpt bugfix infra product dd promo analyst full llm-max forensic"
    formats="tar.gz tar.zst zip"

    case "${prev}" in
        --profile)
            COMPREPLY=( $(compgen -W "$profiles" -- "${cur}") ); return 0 ;;
        --format)
            COMPREPLY=( $(compgen -W "$formats" -- "${cur}") ); return 0 ;;
        --output-dir|--outdir|--prev-manifest|--diff-manifest|--verify)
            COMPREPLY=( $(compgen -f -- "${cur}") ); return 0 ;;
        --depth)
            COMPREPLY=( $(compgen -W "50 100 200 500 1000 5000" -- "${cur}") ); return 0 ;;
        --parallel)
            COMPREPLY=( $(compgen -W "1 2 4 8 16" -- "${cur}") ); return 0 ;;
        --compress)
            COMPREPLY=( $(compgen -W "1 2 3 4 5 6 7 8 9" -- "${cur}") ); return 0 ;;
        --max-file-mb|--max-archive-mb)
            COMPREPLY=( $(compgen -W "1 5 10 25 50 100 250 500 1024" -- "${cur}") ); return 0 ;;
        --since)
            local refs
            refs=$(git for-each-ref --format='%(refname:short)' --count=20 refs/heads refs/tags 2>/dev/null | tr '\n' ' ')
            COMPREPLY=( $(compgen -W "$refs HEAD HEAD~1 HEAD~5 HEAD~10 origin/main main" -- "${cur}") )
            return 0 ;;
        --app)
            local apps
            if [[ -d apps ]]; then
                apps=$(/bin/ls -1 apps 2>/dev/null | tr '\n' ' ')
            fi
            COMPREPLY=( $(compgen -W "$apps" -- "${cur}") ); return 0 ;;
        --recent-days)
            COMPREPLY=( $(compgen -W "1 3 7 14 30 60 90" -- "${cur}") ); return 0 ;;
    esac

    if [[ ${cur} == -* ]]; then
        COMPREPLY=( $(compgen -W "${opts}" -- "${cur}") )
        return 0
    fi
}

complete -F _pack_sources_completions pack-sources.sh
complete -F _pack_sources_completions ./scripts/pack-sources.sh

if [[ -n "${ZSH_VERSION:-}" ]]; then
    autoload -U +X bashcompinit && bashcompinit
    complete -F _pack_sources_completions pack-sources.sh
    complete -F _pack_sources_completions ./scripts/pack-sources.sh
fi
