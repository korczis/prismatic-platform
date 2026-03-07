#!/usr/bin/env bash
set -euo pipefail
# Claude Code Shell Aliases
# Source this file in your .zshrc or .bashrc:
#   source ~/dev/prismatic-platform/scripts/claude-aliases.sh

# =============================================================================
# CORE ALIASES - Print Mode (TTY-safe)
# =============================================================================

# Primary print mode alias
alias cp='claude --print'
alias claude-p='claude --print'

# With JSON output
alias cpj='claude --print --output-format json'

# Continue session in print mode
alias cpc='claude --print --continue'

# Model-specific aliases
alias cp-sonnet='claude --print --model sonnet'
alias cp-opus='claude --print --model opus'
alias cp-haiku='claude --print --model haiku'

# =============================================================================
# INTERACTIVE MODE (with TTY workaround)
# =============================================================================

# Force interactive mode via script command (TTY wrapper)
alias claude-i='script -q /dev/null claude'

# =============================================================================
# CONVENIENCE FUNCTIONS
# =============================================================================

# Quick code review
cr() {
    if [[ -f "$1" ]]; then
        cat "$1" | claude --print "Review this code for bugs, security issues, and improvements:"
    else
        echo "Usage: cr <file>"
    fi
}

# Quick explanation
explain() {
    if [[ -f "$1" ]]; then
        cat "$1" | claude --print "Explain this code concisely:"
    else
        echo "$@" | claude --print "Explain this:"
    fi
}

# Quick fix suggestion
fix() {
    if [[ -f "$1" ]]; then
        cat "$1" | claude --print "Identify and fix issues in this code:"
    else
        claude --print "How do I fix: $*"
    fi
}

# Git commit message generator
gcm() {
    git diff --cached | claude --print "Generate a concise conventional commit message for these staged changes. Format: type(scope): subject"
}

# Shell command helper
how() {
    claude --print "Give me the shell command to: $*. Just the command, no explanation."
}

# =============================================================================
# PRISMATIC PLATFORM SPECIFIC
# =============================================================================

# Mix task helper
mix-help() {
    claude --print "In the Prismatic Platform Elixir project, explain the mix task: $*"
}

# Agent lookup
agent() {
    claude --print "In Prismatic Platform, describe the agent: $*"
}

# Command lookup
cmd() {
    claude --print "In Prismatic Platform, explain the /$* command"
}

# =============================================================================
# EXPORT PATH (if using wrapper script)
# =============================================================================

export PATH="$HOME/dev/prismatic-platform/scripts:$PATH"

echo "Claude aliases loaded. Use 'cp' for print mode, 'claude-i' for interactive."
