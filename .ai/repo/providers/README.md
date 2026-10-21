---
schema: context/v1
id: ai.repo.providers
kind: context
title: Provider template overrides
description: Repository-owned provider templates that replace the distribution's defaults for the CLAUDE.md and AGENTS.md regions.
status: active
scope: subtree
providers: ["*"]
audience: [human, agent]
composition: extend
order: 100
---

# Provider template overrides

A `<provider>.tmpl` here replaces the distribution's template of the same name when
`majordomus update` renders that provider's projection. Prismatic overrides `claude-code` and
`agents` to preserve Prismatic's operating contract: the v0.6.0 defaults state Majordomus's own `-wt` worktree topology
and a pre-commit refusal this repository does not have, while Prismatic uses its Worktree OS
(`just wt-new`, `../prismatic-worktrees/`). See `docs/adrs/ADR-0114-majordomus-supervisory-control-layer.md`.
Both templates also require explicit server startup and a mesh status check before
loading context, so clients without a session-start hook follow the same startup sequence,
and both route every completed step of a task through `../workflows/mesh-coordination.md`
(rule `project.mesh-consulted-every-step`, #2177).

When upgrading Majordomus, diff these files against
`~/.local/share/majordomus/versions/<version>/share/providers/` and carry forward anything
new except the worktree paragraph. Edit here, then `majordomus update`; never edit the
generated region.
