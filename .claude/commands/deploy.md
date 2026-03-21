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
