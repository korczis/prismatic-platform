#!/bin/bash
# Promo site deploy-target resolution library.
# Single source of truth for BASE_URL per deploy target.
#
# Usage:
#   source "$(dirname "$0")/targets.sh"
#   BASE_URL=$(resolve_base_url "$TARGET")
#
# Targets:
#   github    - GitHub Pages subpath: https://prismatic-reality-com.github.io/prismatic-promo
#   canonical - Canonical domain root: https://prismatic-platform.com
#               (NOTE: DNS/cert currently broken; build only — no deploy until fixed)
#   fly       - Fly.dev /promo mount: https://prismatic-reality.fly.dev/promo
#               (NOTE: aspirational; no deploy infra yet)
#   gitlab    - GitLab Pages: https://korczis.gitlab.io/prismatic-platform
#   local     - Local preview: empty base (Zola serve default)

resolve_base_url() {
    local target="${1:-github}"
    case "$target" in
        github)
            echo "https://prismatic-reality-com.github.io/prismatic-promo"
            ;;
        canonical)
            echo "https://prismatic-platform.com"
            ;;
        fly)
            echo "https://prismatic-reality.fly.dev/promo"
            ;;
        gitlab)
            echo "https://korczis.gitlab.io/prismatic-platform"
            ;;
        local)
            echo ""
            ;;
        *)
            echo "ERROR: Unknown target '$target'. Valid: github, canonical, fly, gitlab, local" >&2
            return 1
            ;;
    esac
}

resolve_deploy_repo() {
    local target="${1:-github}"
    case "$target" in
        github)
            echo "git@github.com:prismatic-reality-com/prismatic-promo.git"
            ;;
        gitlab)
            echo "git@gitlab.com:korczis/prismatic-platform.git"
            ;;
        *)
            echo ""
            ;;
    esac
}

list_targets() {
    echo "Available deploy targets:"
    echo "  github    - https://prismatic-reality-com.github.io/prismatic-promo (PRIMARY, deployable)"
    echo "  canonical - https://prismatic-platform.com (DNS/cert broken)"
    echo "  fly       - https://prismatic-reality.fly.dev/promo (aspirational)"
    echo "  gitlab    - https://korczis.gitlab.io/prismatic-platform (mirror)"
    echo "  local     - empty (zola serve default)"
}
