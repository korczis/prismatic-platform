#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# Trinity Hooks Manager - Runtime Management

case "${1:-}" in
    "status")
        echo "🏆 TRINITY HOOKS STATUS"
        echo "======================"

        hooks_dir="$(git rev-parse --show-toplevel)/.git/hooks"
        total_hooks=0
        active_hooks=0

        for hook in pre-commit prepare-commit-msg commit-msg post-commit pre-push post-push pre-receive post-receive update pre-rebase post-rewrite post-merge post-checkout pre-applypatch post-applypatch; do
            total_hooks=$((total_hooks + 1))
            if [[ -x "$hooks_dir/$hook" ]]; then
                active_hooks=$((active_hooks + 1))
                echo "✅ $hook"
            else
                echo "❌ $hook (not installed)"
            fi
        done

        echo ""
        echo "Active hooks: $active_hooks/$total_hooks"
        echo "Rigidity score: $((active_hooks * 10 / total_hooks))/10"
        ;;

    "enable-all")
        echo "🔄 Enabling all Trinity hooks..."
        "$(git rev-parse --show-toplevel)/scripts/trinity-git-hooks-installer.sh"
        ;;

    "disable-all")
        echo "🔄 Disabling all Trinity hooks..."
        hooks_dir="$(git rev-parse --show-toplevel)/.git/hooks"
        for hook in "$hooks_dir"/*; do
            if [[ -f "$hook" && -x "$hook" ]]; then
                mv "$hook" "$hook.disabled"
                echo "Disabled: $(basename "$hook")"
            fi
        done
        ;;

    "logs")
        tail -f "$(git rev-parse --show-toplevel)/.trinity-hooks.log"
        ;;

    *)
        echo "Trinity Hooks Manager"
        echo ""
        echo "Usage: $0 {status|enable-all|disable-all|logs}"
        echo ""
        echo "Commands:"
        echo "  status      - Show hooks status and rigidity score"
        echo "  enable-all  - Install all Trinity hooks"
        echo "  disable-all - Disable all hooks"
        echo "  logs        - Show Trinity hooks log"
        ;;
esac
