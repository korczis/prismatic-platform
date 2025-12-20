#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════════════════
# 📦 pack-sources.sh - Shell Completion Script
# ═══════════════════════════════════════════════════════════════════════════════
#
# Installation:
#   Bash: source scripts/pack-sources-completion.bash
#   Zsh:  source scripts/pack-sources-completion.bash
#
# Or add to your shell profile:
#   echo 'source /path/to/pack-sources-completion.bash' >> ~/.bashrc
#   echo 'source /path/to/pack-sources-completion.bash' >> ~/.zshrc
#
# ═══════════════════════════════════════════════════════════════════════════════

_pack_sources_completions() {
    local cur prev opts
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"

    # All available options
    opts="--fast --full --no-git --include-archives --depth --no-docs --verbose -v --dry-run --help -h --upload --output-dir --list --parallel --manifest --split --split-size --estimate --compress --garden --session --no-session --mycelial --osint --focus"

    # Focus mode values
    local focus_modes="source docs agents osint architecture"

    # Handle option arguments
    case "${prev}" in
        --depth|--parallel|--split-size|--compress)
            # Numeric values - suggest common values
            case "${prev}" in
                --depth)
                    COMPREPLY=( $(compgen -W "50 100 200 500 1000 5000" -- "${cur}") )
                    ;;
                --parallel)
                    COMPREPLY=( $(compgen -W "1 2 4 8 16" -- "${cur}") )
                    ;;
                --split-size)
                    COMPREPLY=( $(compgen -W "100 200 300 400 450 500" -- "${cur}") )
                    ;;
                --compress)
                    COMPREPLY=( $(compgen -W "0 1 2 3 4 5 6 7 8 9" -- "${cur}") )
                    ;;
            esac
            return 0
            ;;
        --output-dir)
            # Directory completion
            COMPREPLY=( $(compgen -d -- "${cur}") )
            return 0
            ;;
        --focus)
            # Focus mode completion
            COMPREPLY=( $(compgen -W "${focus_modes}" -- "${cur}") )
            return 0
            ;;
    esac

    # Complete options
    if [[ ${cur} == -* ]]; then
        COMPREPLY=( $(compgen -W "${opts}" -- "${cur}") )
        return 0
    fi
}

# Register completion for the script
complete -F _pack_sources_completions pack-sources.sh
complete -F _pack_sources_completions ./scripts/pack-sources.sh

# Zsh compatibility
if [[ -n "${ZSH_VERSION:-}" ]]; then
    autoload -U +X bashcompinit && bashcompinit
    complete -F _pack_sources_completions pack-sources.sh
    complete -F _pack_sources_completions ./scripts/pack-sources.sh
fi

echo "pack-sources.sh completions loaded"
