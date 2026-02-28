---
name: garden-sync
description: Synchronize garden submodules to their latest commits from remote repositories
---

Synchronize garden submodules to their latest commits from remote repositories

## Parameters

- $1: Repository name or 'all' (default: status check only)

## Task

Manage garden submodule synchronization.

### Available Repositories

```
garden/platform         - git@gitlab.com:korczis/platform.git
garden/prismatic        - git@gitlab.com:korczis/prismatic.git
garden/prismatic-legacy - git@gitlab.com:korczis/prismatic-legacy.git
garden/code-weaver      - git@gitlab.com:korczis/code-weaver.git
garden/crisstal         - git@gitlab.com:korczis/crisstal.git
garden/prismatic-scrapper - git@gitlab.com:korczis/prismatic-scrapper.git
garden/comtesse         - git@gitlab.com:korczis/comtesse.git
garden/GHT              - git@gitlab.com:korczis/GHT.git
garden/sig              - git@gitlab.com:korczis/sig.git
garden/hydra            - git@gitlab.com:korczis/hydra.git
garden/simple_geocoder  - git@gitlab.com:korczis/simple_geocoder.git
```

### Operations

**Status Check (default)**:

```bash
git submodule status garden/
```

**Fetch Updates**:

```bash
git submodule update --remote garden/$1
```

**Sync All**:

```bash
git submodule update --remote --merge garden/
```

### Workflow

1. Check current status of all garden submodules
1. Show which repos are behind remote
1. If $1 is specified and not empty:
  - If "all": Update all submodules
  - If specific repo: Update that repo only
1. Report changes pulled

### Safety

- Never force-push or reset
- Warn if local changes exist
- Show commit hashes before/after

Execute for: "$1"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
