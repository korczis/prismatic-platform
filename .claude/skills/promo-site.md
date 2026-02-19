# Promo Site Skill

Knowledge for working with the Prismatic Platform promotional website built with Zola.

## Location and Build

- Source: `sites/promo/`
- Generator: Zola 0.22.1 (local) / 0.19.2 (CI)
- Build: `cd sites/promo && zola build` (~6-10s for 1,040+ pages)
- Serve: `cd sites/promo && zola serve` (http://127.0.0.1:1111)
- Deploy: GitHub Pages at https://korczis.github.io/prismatic-promo

## Content Structure

- 1,873+ markdown files across 18 sections
- Sections: agents, commands, glossary, osint, apps, technologies, capabilities, architecture, teams, registry, faq, dd, lab, academy, and more

## Zola Frontmatter Rules (CRITICAL)

### For _index.md (section index files):
- **NO** `[taxonomies]` block -- use `[extra]` instead
- **NO** `date` or `updated` fields in root frontmatter -- use `[extra].date_created`
- Template: `section.html` is auto-resolved

### For page files (non-index):
- CAN use `date`, `[taxonomies]`, full Zola frontmatter
- `@/path/file.md` links MUST point to existing files (build fails otherwise)

## Template Rules

- ALL section list templates use `<div class="prose prose-invert prose-lg ...">` wrapper
- NEVER wrap `{{ section.content | safe }}` in `<p>` tags (breaks rendering)
- Templates location: `sites/promo/templates/*/list.html`

## TailwindCSS Rebuild (CRITICAL)

After ANY template changes, MUST rebuild:
```bash
cd sites/promo && npx tailwindcss -i static/css/tailwind-input.css -o static/css/tailwind.css --minify
```

Forgetting this causes invisible text due to missing CSS classes.

## Dark Mode

- Forced `class="dark"` on `<html>` in `base.html`
- Always dark, no toggle
- Use direct dark classes: `bg-gray-950`, `text-white`, `text-gray-400`
- NO `dark:` conditionals on frontpage

## Content Quality Standards

| Criterion | Threshold | Points |
|-----------|-----------|--------|
| Word count | 1,500+ words | 50/100 |
| Section structure | 8+ `##` sections | 25/100 |
| Frontmatter `[extra]` | 5+ keys | 15/100 |
| Cross-references | 3+ `@/` links | 10/100 |
| PASS threshold | 75/100 | |

## Deployment

```bash
# Build locally
cd sites/promo && zola build

# Deploy dir (may need git reinit)
/private/tmp/prismatic-promo-fresh

# If .git is lost:
cd /private/tmp/prismatic-promo-fresh
git init
git remote add origin git@github.com:korczis/prismatic-promo.git
```

## Validation Scripts

```bash
scripts/validate-promo-templates.sh    # Template validation
scripts/validate-design-consistency.sh  # Design consistency
```
