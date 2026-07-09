#!/usr/bin/env python3
"""dev-catalog-render.py — render Zola content for the Dev Observatory.

Reads  sites/promo/data/dev_projects.json (+ relations) and writes deterministic
markdown into sites/promo/content/dev/ :
  _index.md                  landing dashboard      (template dev/section.html)
  projects/_index.md         full project matrix    (template dev/section.html)
  projects/<slug>.md         per-project dossier     (template dev/project.html)
  stacks/_index.md + <s>.md  per-stack views         (template dev/stack.html)
  systems/_index.md + <d>.md per-domain views        (template dev/section.html)
  health/_index.md           attention queues        (template dev/health.html)

No source code is copied. Front matter is valid TOML. Idempotent: clears + rewrites.
"""
from __future__ import annotations
import json, os, re, shutil, sys
from pathlib import Path

SELF = Path(__file__).resolve()
PROMO = SELF.parents[1]
DATA = PROMO / "data"
CONTENT = PROMO / "content" / "dev"


def load(name):
    return json.loads((DATA / name).read_text())


def tq(s) -> str:
    s = "" if s is None else str(s)
    s = re.sub(r"[\x00-\x1f\x7f]", " ", s)
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def tlist(xs):
    return "[" + ", ".join(tq(x) for x in xs) + "]"


def slugify(s):
    return re.sub(r"[^a-z0-9]+", "-", str(s).lower()).strip("-") or "x"


def write(path: Path, text: str):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def section_index(title, kind, weight, desc):
    return (f"+++\ntitle = {tq(title)}\ntemplate = \"dev/section.html\"\n"
            f"sort_by = \"title\"\nweight = {weight}\n"
            f"[extra]\nkind = {tq(kind)}\ndescription = {tq(desc)}\n+++\n")


def md_escape(s):
    return (s or "").replace("|", "\\|")


def project_page(p, related):
    g, s, c = p["git"], p["signals"], p["commands"]
    fm = ["+++",
          f"title = {tq(p['name'])}",
          "template = \"dev/project.html\"",
          f"[taxonomies]",
          f"tags = {tlist(p['stack'])}",
          "[extra]",
          f"slug = {tq(p['slug'])}",
          f"path_display = {tq(p['path_display'])}",
          f"namespace = {tq(p['namespace'])}",
          f"host = {tq(p['host'])}",
          f"domain = {tq(p['domain'])}",
          f"ptype = {tq(p['type'])}",
          f"stack = {tlist(p['stack'])}",
          f"status = {tq(p['status'])}",
          f"maturity = {tq(p['maturity'])}",
          f"exposure = {tq(p['exposure'])}",
          f"umbrella = {'true' if p['umbrella'] else 'false'}",
          f"branch = {tq(g['branch'])}",
          f"dirty = {'true' if g['dirty'] else 'false'}",
          f"last_commit_at = {tq(g['last_commit_at'])}",
          f"age_days = {g['age_days'] if g['age_days'] is not None else -1}",
          f"remote = {tq(g['remote'])}",
          f"src = {s['source_files']}",
          f"tests = {s['test_files']}",
          f"docs = {s['docs_files']}",
          f"cfg = {s['config_files']}",
          f"has_readme = {'true' if s['readme'] else 'false'}",
          f"has_license = {'true' if s['license'] else 'false'}",
          f"has_ci = {'true' if s['ci'] else 'false'}",
          f"has_docker = {'true' if s['docker'] else 'false'}",
          f"risk_flags = {tlist(p['risk_flags'])}",
          f"summary = {tq(p['summary'])}",
          "+++",
          ""]
    def cmd(k):
        v = c.get(k)
        return f"`{v}`" if v else "_n/a_"
    body = [
        "## Executive Summary", "", md_escape(p["summary"]), "",
        "## Classification", "",
        f"- **Domain:** {p['domain']}",
        f"- **Stack:** {', '.join(p['stack'])}",
        f"- **Type:** {p['type']}",
        f"- **Maturity:** {p['maturity']}",
        f"- **Status:** {p['status']}" + (f" ({g['age_days']}d since last commit)" if g['age_days'] is not None and g['age_days'] >= 0 else ""),
        f"- **Exposure:** {p['exposure']}",
        f"- **Owner:** korczis",
        "",
        "## Operational Commands", "",
        f"- **setup:** {cmd('setup')}",
        f"- **run:** {cmd('run')}",
        f"- **test:** {cmd('test')}",
        f"- **build:** {cmd('build')}",
        f"- **deploy:** {cmd('deploy')}",
        "",
        "## Architecture", "",
        f"- **Path:** `{p['path_display']}`",
        f"- **Umbrella platform:** {'yes' if p['umbrella'] else 'no'}",
        f"- **Primary stack:** {p['stack'][0] if p['stack'] else 'unknown'}",
        f"- **Persistence / infra signals:** {'Docker' if s['docker'] else '—'}, {'CI' if s['ci'] else 'no CI'}",
        f"- **Remote:** {('['+g['remote']+']('+g['remote']+')') if g['remote'] else '—'}",
        "",
        "## Documentation Surface", "",
        f"- **README:** {'present' if s['readme'] else 'MISSING'}",
        f"- **docs files:** {s['docs_files']}",
        f"- **License:** {'present' if s['license'] else 'MISSING'}",
        "",
        "## Codebase Signals", "",
        f"- **source files:** {s['source_files']}",
        f"- **tests:** {s['test_files']}",
        f"- **config files:** {s['config_files']}",
        f"- **CI:** {'yes' if s['ci'] else 'no'}",
        f"- **Docker:** {'yes' if s['docker'] else 'no'}",
        f"- **branch:** `{g['branch']}`",
        f"- **dirty:** {'yes' if g['dirty'] else 'no'}",
        f"- **last commit:** {g['last_commit_at'] or 'unknown'}",
        "",
        "## Risk / Cleanup Queue", "",
    ]
    if p["risk_flags"]:
        body += [f"- `{r}`" for r in p["risk_flags"]]
    else:
        body += ["- _no flags — clean_"]
    body += ["", "## Related Projects", ""]
    if related:
        body += [f"- [{r['name']}](@/dev/projects/{r['slug']}.md) "
                 f"<span class=\"do-rel-kind\">{r['kind']}</span>" for r in related]
    else:
        body += ["- _no detected relations_"]
    return "\n".join(fm) + "\n".join(body) + "\n"


def main():
    proj = load("dev_projects.json")
    rel = load("dev_relations.json")
    health = load("dev_health.json")
    projects = proj["projects"]
    by_slug = {p["slug"]: p for p in projects}

    # related map from clusters (cap per project)
    related_map = {}
    for cl in rel["clusters"]:
        for sl in cl["members"]:
            for other in cl["members"]:
                if other != sl and other in by_slug:
                    related_map.setdefault(sl, []).append(
                        {"slug": other, "name": by_slug[other]["name"], "kind": cl["type"]})
    for k in related_map:
        # de-dup + cap 12
        seen, out = set(), []
        for r in related_map[k]:
            if r["slug"] in seen: continue
            seen.add(r["slug"]); out.append(r)
        related_map[k] = out[:12]

    # clean + recreate (keep stacks/systems regenerated)
    for sub in ("projects", "stacks", "systems", "health"):
        d = CONTENT / sub
        if d.exists(): shutil.rmtree(d)

    # landing + section indexes
    write(CONTENT / "_index.md",
          section_index("Dev Observatory", "landing", 0,
                        f"Operator-grade topology of {len(projects)} projects under ~/dev."))
    write(CONTENT / "projects" / "_index.md",
          section_index("Project Matrix", "projects", 10,
                        "Dense, sortable inventory of every catalogued repository."))

    # project dossiers
    for p in projects:
        write(CONTENT / "projects" / f"{p['slug']}.md",
              project_page(p, related_map.get(p["slug"], [])))

    # stacks
    write(CONTENT / "stacks" / "_index.md",
          section_index("Stacks", "stacks", 20, "Projects grouped by detected technology stack."))
    for stack, n in health["stacks"].items():
        if n < 2 or stack == "unknown":
            continue
        write(CONTENT / "stacks" / f"{slugify(stack)}.md",
              f"+++\ntitle = {tq(stack.title())}\ntemplate = \"dev/stack.html\"\n"
              f"[extra]\nstack = {tq(stack)}\ncount = {n}\n+++\n")

    # systems (domains)
    write(CONTENT / "systems" / "_index.md",
          section_index("Systems", "systems", 30, "Projects grouped by problem domain."))
    for domain, n in health["domains"].items():
        # each domain is its own SECTION so section.html has a section context
        write(CONTENT / "systems" / slugify(domain) / "_index.md",
              f"+++\ntitle = {tq(domain.replace('-', ' ').title())}\ntemplate = \"dev/section.html\"\n"
              f"[extra]\nkind = \"system\"\ndomain = {tq(domain)}\ncount = {n}\n"
              f"description = {tq(f'{n} projects in the {domain} domain.')}\n+++\n")

    # health
    write(CONTENT / "health" / "_index.md",
          f"+++\ntitle = \"Health & Attention Queue\"\ntemplate = \"dev/health.html\"\n"
          f"weight = 40\n[extra]\nkind = \"health\"\n+++\n")

    print(f"rendered {len(projects)} dossiers + section/stack/system/health pages", file=sys.stderr)


if __name__ == "__main__":
    main()
