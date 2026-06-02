#!/usr/bin/env bash
# =============================================================================
# scripts/ci/local-ci-env.sh — Local CI Environment Setup Helper
# =============================================================================
#
# Exports common GitLab CI environment variables for local development.
# Simulates CI environment variables that gitlab-ci-local may not set.
#
# Usage (source, don't execute):
#   source scripts/ci/local-ci-env.sh
#   gitlab-ci-local --job quality:check
#
# WHY: gitlab-ci-local provides many CI_* variables but not all.
# Pre-setting these avoids cryptic "undefined variable" errors during execution.
# =============================================================================

# WHY NO `set -euo pipefail`: this file is meant to be SOURCED into the caller's
# shell (see usage above). Setting errexit/nounset/pipefail here would silently
# mutate the caller's shell options, making it exit on the next unset variable or
# failed command. Each command below is individually guarded (|| fallback,
# ${VAR:-default}), so strict mode is neither needed nor safe here.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# ==============================================================================
# Git-derived variables
# ==============================================================================

# CI_COMMIT_SHA: full commit hash
export CI_COMMIT_SHA="${CI_COMMIT_SHA:-$(git -C "$REPO_ROOT" rev-parse HEAD 2>/dev/null || echo "0000000")}"

# CI_COMMIT_SHORT_SHA: short hash
export CI_COMMIT_SHORT_SHA="${CI_COMMIT_SHORT_SHA:-${CI_COMMIT_SHA:0:8}}"

# CI_COMMIT_BRANCH: current branch name
export CI_COMMIT_BRANCH="${CI_COMMIT_BRANCH:-$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "HEAD")}"

# CI_COMMIT_REF_NAME: branch or tag name
export CI_COMMIT_REF_NAME="${CI_COMMIT_REF_NAME:-$CI_COMMIT_BRANCH}"

# CI_COMMIT_MESSAGE: latest commit message
export CI_COMMIT_MESSAGE="${CI_COMMIT_MESSAGE:-$(git -C "$REPO_ROOT" log -1 --format=%B 2>/dev/null || echo 'Local commit')}"

# ==============================================================================
# Repository variables
# ==============================================================================

# CI_PROJECT_PATH: path within GitLab (korczis/prismatic-platform)
export CI_PROJECT_PATH="${CI_PROJECT_PATH:-$(git -C "$REPO_ROOT" config --get remote.origin.url 2>/dev/null | sed -E 's|.*[:/]([^/]+)/([^/]+?)(.git)?$|\1/\2|' || echo 'unknown/unknown')}"

# CI_PROJECT_NAME: project name
export CI_PROJECT_NAME="${CI_PROJECT_NAME:-$(basename "$REPO_ROOT")}"

# CI_PROJECT_DIR: absolute path to project
export CI_PROJECT_DIR="${CI_PROJECT_DIR:-$REPO_ROOT}"

# ==============================================================================
# Pipeline variables
# =============================================================================

# CI_PIPELINE_ID: local pseudo-ID (timestamp-based)
export CI_PIPELINE_ID="${CI_PIPELINE_ID:-$(date +%s)}"

# CI_JOB_ID: local pseudo-ID for job
# WHY: `date +%s%N` (nanoseconds) is a GNU coreutils extension. macOS/BSD `date`
# does not support %N and emits the literal string "%N", producing a malformed ID.
# Build a portable ~millisecond-resolution pseudo-ID from epoch seconds plus the
# PID modulo 1000 — unique enough for local runs and works on both BSD and GNU.
export CI_JOB_ID="${CI_JOB_ID:-$(( $(date +%s) * 1000 + $$ % 1000 ))}"

# CI_PIPELINE_SOURCE: type of pipeline
# local == manual execution
export CI_PIPELINE_SOURCE="${CI_PIPELINE_SOURCE:-local}"

# ==============================================================================
# Environment variables (sensible defaults for local)
# ==============================================================================

# CI_ENVIRONMENT_NAME: empty for local runs
export CI_ENVIRONMENT_NAME="${CI_ENVIRONMENT_NAME:-local}"

# CI_ENVIRONMENT_SLUG: empty for local runs
export CI_ENVIRONMENT_SLUG="${CI_ENVIRONMENT_SLUG:-local}"

# ==============================================================================
# Service ports (customize if conflicts)
# ==============================================================================

export POSTGRES_HOST="${POSTGRES_HOST:-localhost}"
export POSTGRES_PORT="${POSTGRES_PORT:-5432}"
export POSTGRES_USER="${POSTGRES_USER:-postgres}"
export POSTGRES_PASSWORD="${POSTGRES_PASSWORD:-postgres}"
export POSTGRES_DB="${POSTGRES_DB:-prismatic_test}"

export MEILISEARCH_HOST="${MEILISEARCH_HOST:-localhost}"
export MEILISEARCH_PORT="${MEILISEARCH_PORT:-7700}"

# NOTE: no REDIS_* exports. Platform doctrine forbids Redis at every layer
# ("NO Redis ever"); caching/persistence uses ETS -> DETS -> Mnesia/Memento ->
# Cachex. Exporting REDIS_HOST/REDIS_PORT here could silently activate a
# conditional Redis code path. Do not re-add.

# ==============================================================================
# Elixir/Phoenix variables
# ==============================================================================

export MIX_ENV="${MIX_ENV:-test}"
export ELIXIR_VERSION="${ELIXIR_VERSION:-1.16.0}"
export OTP_VERSION="${OTP_VERSION:-26.2}"

# ==============================================================================
# Output summary
# ==============================================================================

cat <<EOF
✅ Local CI environment loaded:
   CI_COMMIT_SHA:       $CI_COMMIT_SHA
   CI_COMMIT_BRANCH:    $CI_COMMIT_BRANCH
   CI_PROJECT_PATH:     $CI_PROJECT_PATH
   CI_PIPELINE_ID:      $CI_PIPELINE_ID
   MIX_ENV:             $MIX_ENV

To use with gitlab-ci-local:
   gitlab-ci-local --job quality:check
EOF
