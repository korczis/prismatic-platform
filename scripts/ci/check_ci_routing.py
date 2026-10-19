#!/usr/bin/env python3
"""
scripts/ci/check_ci_routing.py — effective-configuration runner-routing policy.

Resolves the local GitLab CI configuration the way GitLab does — `include:`
files merged in order (a later include overrides a same-named key from an
earlier one) and the root `.gitlab-ci.yml` merged last on top of all of them,
`extends:` chains applied child-over-parent, `default:` filled in for jobs
that set nothing — and then validates every runnable job's EFFECTIVE tags
against the closed runner-tag vocabulary documented in docs/ci/LOCAL_RUNNER.md
§0/§3.

Policy:
  * the `default:` block must route to prismatic-linux-amd64 (lundra)
  * every runnable job's effective tags must be non-empty and a subset of
    ALLOWED_TAGS, unless the (job, tag) pair is allowlisted with a reason in
    scripts/ci/ci-routing-allowlist.tsv
  * hidden templates (`.name`) that literally set a tag outside ALLOWED_TAGS
    are violations too — they are the silent re-routing trap this exists for
  * config-only stubs (`rules: [{when: never}]`, e.g. GitLab's SAST template
    placeholders) are skipped: they can never run
  * `include: template|remote|project|component` entries cannot be resolved
    offline; their jobs inherit `default:` on GitLab's side, which is why the
    default block is asserted explicitly

Usage:
  python3 scripts/ci/check_ci_routing.py [--root DIR] [--inventory]

Exit codes: 0 compliant · 1 violations found · 2 usage / parse error.
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

try:
    import yaml
except ImportError:  # pragma: no cover - the lint wrapper degrades to a warning
    print("check_ci_routing: PyYAML is required (apk add py3-yaml / pip install pyyaml)", file=sys.stderr)
    sys.exit(2)

ALLOWED_TAGS = {
    # general lundra runner — every ordinary job
    "prismatic-linux-amd64",
    "prismatic-self-hosted",
    # privileged / production trust boundary (fail-closed until a dedicated
    # locked deploy runner is registered) — see LOCAL_RUNNER.md §3d
    "prismatic-local-deploy",
    # transitional: ci:local-mirror:quality:* only, retired with that chain
    "local-linux-amd64",
}

RESERVED_KEYS = {
    "stages", "default", "variables", "workflow", "include", "image", "services",
    "before_script", "after_script", "cache", "types",
}

ALLOWLIST_PATH = Path("scripts/ci/ci-routing-allowlist.tsv")


class _Loader(yaml.SafeLoader):
    """SafeLoader that tolerates GitLab's `!reference` tag (returned inert)."""


def _reference(loader: yaml.SafeLoader, node: yaml.Node):
    return {"__reference__": loader.construct_sequence(node)}


_Loader.add_constructor("!reference", _reference)


def load_yaml(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as fh:
        doc = yaml.load(fh, Loader=_Loader)  # noqa: S506 - custom SafeLoader subclass
    return doc if isinstance(doc, dict) else {}


def include_entries(doc: dict) -> list:
    inc = doc.get("include")
    if inc is None:
        return []
    if isinstance(inc, (str, dict)):
        return [inc]
    return list(inc)


def resolve_includes(root_dir: Path, path: Path, seen: set, unresolved: list) -> list[tuple[str, dict]]:
    """Depth-first, order-preserving list of (origin, doc) for local includes."""
    rel = str(path.relative_to(root_dir)) if path.is_absolute() else str(path)
    if rel in seen:
        return []
    seen.add(rel)
    doc = load_yaml(path)
    out: list[tuple[str, dict]] = []
    for entry in include_entries(doc):
        if isinstance(entry, str):
            entry = {"local": entry}
        if not isinstance(entry, dict):
            continue
        if "local" in entry:
            sub = root_dir / entry["local"].lstrip("/")
            if sub.exists():
                out.extend(resolve_includes(root_dir, sub, seen, unresolved))
            else:
                unresolved.append(f"missing local include: {entry['local']}")
        else:
            kind = next((k for k in ("template", "remote", "project", "component") if k in entry), "?")
            unresolved.append(f"{kind}: {entry.get(kind)}")
    out.append((rel, doc))
    return out


def merge_config(root_dir: Path) -> tuple[dict, dict, list]:
    root_path = root_dir / ".gitlab-ci.yml"
    if not root_path.exists():
        raise FileNotFoundError(root_path)
    unresolved: list = []
    ordered = resolve_includes(root_dir, root_path, set(), unresolved)
    # ordered ends with the root doc itself; GitLab merges includes first
    # (later include wins on a same-named key) and the root file last (root
    # wins). Job-level merge is shallow — arrays such as `tags` are replaced.
    merged: dict = {}
    origin: dict = {}
    for rel, doc in ordered:
        for key, value in doc.items():
            if key == "include":
                continue
            if isinstance(value, dict) and isinstance(merged.get(key), dict):
                merged[key] = {**merged[key], **value}
            else:
                merged[key] = value
            origin[key] = rel
    return merged, origin, unresolved


def extends_chain(merged: dict, name: str, seen: tuple = ()) -> list[str]:
    if name in seen:
        return []
    node = merged.get(name)
    if not isinstance(node, dict):
        return [name]
    ext = node.get("extends")
    parents = ext if isinstance(ext, list) else ([ext] if ext else [])
    chain: list[str] = []
    for parent in parents:
        chain.extend(extends_chain(merged, str(parent), seen + (name,)))
    chain.append(name)
    return chain


def deep_merge(base: dict, override: dict) -> dict:
    """GitLab's `extends:` merge: hashes merge key by key, recursively; any other
    value (arrays such as `tags` and `rules` included) is replaced by the child's.

    A shallow update got `inherit:` wrong (#2106): a parent with
    `inherit: {default: false}` and a child with `inherit: {variables: false}`
    resolved to the child's hash alone, which inherits `default:` again.
    """
    out = dict(base)
    for key, value in override.items():
        if isinstance(value, dict) and isinstance(out.get(key), dict):
            out[key] = deep_merge(out[key], value)
        else:
            out[key] = value
    return out


def resolve_job(merged: dict, name: str) -> tuple[dict, str | None]:
    """Effective job dict + the chain node that supplied `tags` (None = default:)."""
    resolved: dict = {}
    tag_source = None
    for node_name in extends_chain(merged, name):
        node = merged.get(node_name)
        if isinstance(node, dict):
            resolved = deep_merge(resolved, node)
            if "tags" in node:
                tag_source = node_name
    return resolved, tag_source


def inherits_default(job: dict, keyword: str) -> bool:
    """Whether a resolved job takes `keyword` from the `default:` block.

    `inherit: {default: false}` turns every default keyword off, and
    `inherit: {default: [image, ...]}` keeps only the listed ones. Any other
    shape GitLab rejects at lint time; it is read as the GitLab default (True).
    """
    inherit = job.get("inherit")
    if not isinstance(inherit, dict) or "default" not in inherit:
        return True
    value = inherit["default"]
    if isinstance(value, bool):
        return value
    if isinstance(value, list):
        return keyword in value
    return True


def effective_tags(job: dict, default_tags: object) -> object:
    """The tags GitLab applies to a resolved job, before any normalisation.

    A `tags` KEY on the job wins even when its value is empty or null: the job
    asked for exactly that, and falling back to the default tags would turn an
    explicitly untagged job into a tagged one. Without the key, the default tags
    apply only when `inherit:` keeps them. Shared by check_runner_coverage.py so
    the routing policy and the liveness check cannot drift apart.
    """
    if "tags" in job:
        return job["tags"]
    if inherits_default(job, "tags"):
        return default_tags
    return []


def is_disabled_stub(job: dict) -> bool:
    rules = job.get("rules")
    return (
        isinstance(rules, list)
        and len(rules) == 1
        and isinstance(rules[0], dict)
        and rules[0].get("when") == "never"
        and set(rules[0]) == {"when"}
    )


def load_allowlist(path: Path) -> tuple[dict[tuple[str, str], str], list[str]]:
    entries: dict[tuple[str, str], str] = {}
    errors: list[str] = []
    if not path.exists():
        return entries, errors
    for lineno, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = raw.rstrip("\n")
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) < 3 or not parts[2].strip():
            errors.append(f"{path}:{lineno}: expected '<job>\\t<tag>\\t<reason>' with a non-empty reason")
            continue
        entries[(parts[0].strip(), parts[1].strip())] = parts[2].strip()
    return entries, errors


def classify_tag(tag: str) -> str | None:
    if not isinstance(tag, str):
        return f"non-string tag {tag!r}"
    if tag in ALLOWED_TAGS:
        return None
    if tag.startswith("saas-linux"):
        return "GitLab-hosted SaaS runner tag (hosted runners are disabled for this project — would queue forever)"
    if tag == "docker":
        return "bare `docker` tag (lets any locally registered runner hijack the job)"
    if tag == "local-macos-arm64":
        return "Mac ARM runner tag (only ci:runner:diagnostics may use it, via the allowlist)"
    if "$" in tag:
        return "variable-derived tag (unresolvable statically — cannot prove routing)"
    return "tag outside the closed vocabulary"


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--root", default=".", help="repository root containing .gitlab-ci.yml")
    ap.add_argument("--inventory", action="store_true", help="print a TSV inventory of every runnable job")
    ap.add_argument("--allowlist", default=None, help=f"override allowlist path (default {ALLOWLIST_PATH})")
    args = ap.parse_args(argv)

    root_dir = Path(args.root).resolve()
    try:
        merged, origin, unresolved = merge_config(root_dir)
    except FileNotFoundError as exc:
        print(f"check_ci_routing: not found: {exc}", file=sys.stderr)
        return 2
    except yaml.YAMLError as exc:
        print(f"check_ci_routing: YAML parse error: {exc}", file=sys.stderr)
        return 2

    allowlist_path = Path(args.allowlist) if args.allowlist else (root_dir / ALLOWLIST_PATH)
    allowlist, allowlist_errors = load_allowlist(allowlist_path)

    violations: list[str] = list(allowlist_errors)
    default_block = merged.get("default") if isinstance(merged.get("default"), dict) else {}
    default_tags = default_block.get("tags") or []
    if default_tags != ["prismatic-linux-amd64"]:
        violations.append(f"default: tags must be exactly ['prismatic-linux-amd64'], found {default_tags!r}")

    inventory: list[tuple] = []
    skipped_stubs: list[str] = []
    for name, node in merged.items():
        if name in RESERVED_KEYS or not isinstance(node, dict):
            continue
        if name.startswith("."):
            for tag in node.get("tags") or []:
                why = classify_tag(tag)
                if why:
                    violations.append(f"hidden template {name} ({origin.get(name)}) sets forbidden tag {tag!r}: {why}")
            continue
        job, tag_source = resolve_job(merged, name)
        if "script" not in job and "trigger" not in job and "run" not in job:
            continue
        if is_disabled_stub(job):
            skipped_stubs.append(name)
            continue
        tags = effective_tags(job, default_tags)
        # `tags: null` is an untagged job, as check_runner_coverage.py reads
        # it; wrapping None would report a literal tag named "None".
        if tags is None:
            tags = []
        if not isinstance(tags, list):
            tags = [tags]
        inventory.append((name, job.get("stage", "test"), ",".join(map(str, tags)), tag_source or "default:", origin.get(name)))
        if not tags:
            violations.append(f"job {name} ({origin.get(name)}) has NO effective tags (untagged routing is forbidden)")
            continue
        for tag in tags:
            why = classify_tag(tag)
            if why and (name, str(tag)) not in allowlist:
                violations.append(
                    f"job {name} ({origin.get(name)}) effective tag {tag!r} via {tag_source or 'default:'}: {why}"
                )

    if args.inventory:
        print("job\tstage\teffective_tags\ttag_source\tdefined_in")
        for row in sorted(inventory):
            print("\t".join(map(str, row)))
        print(f"# runnable jobs: {len(inventory)}; config-only stubs skipped: {len(skipped_stubs)}")
        if unresolved:
            print("# not resolvable offline (jobs inherit default: on GitLab's side): " + "; ".join(unresolved))

    if violations:
        print("check_ci_routing: routing policy violations:")
        for v in violations:
            print(f"  - {v}")
        print(f"check_ci_routing: {len(violations)} violation(s); allowlist: {allowlist_path}")
        return 1

    used = sorted({t for row in inventory for t in row[2].split(",")})
    print(
        f"check_ci_routing: OK — {len(inventory)} runnable jobs, {len(skipped_stubs)} stubs skipped, "
        f"effective tags in use: {used}, allowlisted exceptions: {len(allowlist)}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
