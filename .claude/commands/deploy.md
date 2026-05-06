
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/deploy`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /deploy [target]

Deploy the Prismatic Platform. Target determines what and where.

## Argument Parsing

- `/deploy` or `/deploy staging` -> Deploy to Fly.io staging (`prismatic-staging`)
- `/deploy production` or `/deploy prod` -> Deploy to Fly.io production (`prismatic-prod`) - ask confirmation
- `/deploy promo` -> Build and deploy Zola promo site to GitHub Pages
- `/deploy all` -> Fly.io production + promo site

## Fly.io Deploy

```bash
# 1. Pre-flight
fly status --app <APP>
fly releases --app <APP> | head -5

# 2. Deploy
fly deploy --app <APP> --remote-only

# 3. Validate
fly status --app <APP>
just smoke-test <env>

# 4. If issues
fly logs --app <APP> | grep -i error | tail -20
```

**Apps**: `prismatic-prod` (production), `prismatic-staging` (staging)

## Promo Site Deploy (GitHub Pages)

```bash
# 1. Rebuild TailwindCSS (if templates changed)
cd sites/promo && npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify

# 2. Build
cd sites/promo && zola build   # ~238s for 2400+ pages

# 3. Deploy
cd /private/tmp/prismatic-promo-fresh
rm -rf *
cp -r /path/to/sites/promo/public/* .
git add -A && git commit -m "Deploy promo site" && git push -f origin main
```

## Decision Matrix

| Changed Files | Deploy To |
|--------------|-----------|
| `apps/*/lib/*.ex` | Fly.io |
| `sites/promo/content/*` | GitHub Pages (promo) |
| `sites/promo/templates/*` | GitHub Pages (rebuild tailwind first) |
| `.githooks/`, `scripts/`, `.aiad/` | No deploy needed |
| `justfile`, `mix.exs` | Fly.io (if runtime-relevant) |

## Rollback

```bash
fly releases --app prismatic-prod       # Find last good version
fly deploy --app prismatic-prod --image <PREV_IMAGE>
```
