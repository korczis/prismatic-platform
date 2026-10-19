#!/usr/bin/env python3
"""
scripts/ci/check_runner_coverage.py — can any online runner take the jobs CI defines?

A pipeline whose jobs require a tag no online runner holds does not fail: it sits
in `pending` forever and no merge request gets a verdict (GitLab #2090, where the
only runner holding `prismatic-linux-amd64` went stale for three weeks unnoticed).
This check reads the effective tags of every runnable job — resolved by
check_ci_routing.py, so `include:` precedence, `extends:` chains and `default:`
apply exactly as they do for the routing policy — and asks the project's runners
which of them can take each distinct tag set right now.

A runner can take a job when it is online, not paused and holds every tag the job
requires; an untagged job also needs `run_untagged`. A tag set no such runner holds is
UNCOVERED. A tag set only protected-refs runners hold is COVERED-PROTECTED: jobs on
protected refs run, jobs on any other ref (merge request pipelines on topic branches)
wait forever. It FAILS when an awaited job of that set can run on an unprotected ref
(#2106); it passes when every awaited job is restricted to protected refs by its rules,
and for a FAIL_CLOSED tag, whose runner is protected-refs only by design.
Trigger (bridge) jobs need no runner and are not counted; a tag that is a CI variable
cannot be resolved offline and is reported, not judged. Jobs that only ever run on request
(`when: manual` on the job, or every rule `manual`/`never`) are reported but never
fail the check: nothing waits on them. A tag listed in FAIL_CLOSED is uncovered on
purpose (the production deploy boundary) and is reported as such.

`include: template:` entries cannot be read offline. GitLab's templates set no tags,
so their jobs run on the `default:` tags, and that tag set is counted as awaited on
their behalf. Any other include that cannot be read (remote, project, component)
leaves jobs unknown, and the check refuses to call that healthy.

Usage:
  python3 scripts/ci/check_runner_coverage.py [--root DIR] [--project PATH]
                                              [--runners-json FILE]

  --runners-json  read the runners from a file instead of the GitLab API: a JSON
                  list of runner objects as `glab api runners/<id>` returns them
                  (id, description, status or online, paused, run_untagged,
                  access_level, tag_list)

The live path reads project runners only (`type=project_type`): this project has no
group and shared runners are disabled (docs/ci/LOCAL_RUNNER.md). A runner whose detail
call answers 403 is skipped as a non-taker and named in a NOTE; more than MAX_DETAIL
listed runners is unknown rather than thousands of API calls.

Exit codes: 0 every awaited tag set is covered or fail-closed · 1 an awaited tag set is
            uncovered, or held only by protected-refs runners while one of its awaited
            jobs can run on an unprotected ref · 2 the configuration or the runners
            could not be read, or the check itself failed (unknown, never healthy)
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import quote

sys.path.insert(0, str(Path(__file__).resolve().parent))

try:
    import yaml
    from check_ci_routing import (
        RESERVED_KEYS,
        effective_tags,
        is_disabled_stub,
        merge_config,
        resolve_job,
    )
except ImportError as exc:  # pragma: no cover - PyYAML missing is a usage error
    print(f"check_runner_coverage: cannot import the routing resolver: {exc}", file=sys.stderr)
    sys.exit(2)

DEFAULT_PROJECT = "korczis/prismatic-platform"
API_TIMEOUT_S = 20
PAGE_SIZE = 100
MAX_PAGES = 50
# Upper bound on per-runner detail calls. The listing carries no tags, so every listed
# runner costs one call; past this many the answer is unknown, not a slow crawl.
MAX_DETAIL = 200

# Tags that are uncovered on purpose. A job carrying one waits until the runner it names
# is registered, and that wait is the control, not a failure (docs/ci/LOCAL_RUNNER.md §3).
FAIL_CLOSED = {
    "prismatic-local-deploy": "privileged/production boundary, fail-closed until a dedicated "
    "locked deploy runner is registered (docs/ci/LOCAL_RUNNER.md §3d)",
}


class Unknown(Exception):
    """The answer cannot be known: report it as exit 2, never as a verdict."""


class Forbidden(Unknown):
    """The API answered 403 for this path: the caller may not read that object."""


# glab renders an HTTP error as "glab: 403 Forbidden (HTTP 403)"; either half is enough.
FORBIDDEN_RE = re.compile(r"\bHTTP 403\b|\b403 Forbidden\b")

# An `if:` disjunct holding one of these can only be true on a protected ref. The default
# branch counts; tags do not, because a tag is protected only when a protected-tag rule
# says so, and nothing offline can see those rules.
PROTECTED_REF_PREDICATES = (
    re.compile(r"\$CI_COMMIT_(?:BRANCH|REF_NAME)\s*==\s*\$CI_DEFAULT_BRANCH\b"),
    re.compile(r"\$CI_DEFAULT_BRANCH\s*==\s*\$CI_COMMIT_(?:BRANCH|REF_NAME)\b"),
    re.compile(r"\$CI_COMMIT_REF_PROTECTED\s*==\s*[\"']true[\"']"),
)
DEFAULT_BRANCH_NAMES = {"main", "master"}


def if_requires_protected_ref(expr: object) -> bool:
    """True when every `||` branch of an `if:` expression requires a protected ref.

    Conservative: parentheses or a negation make the structure unreadable here, and an
    unreadable expression is treated as able to run anywhere.
    """
    if not isinstance(expr, str) or "(" in expr or "!" in expr.replace("!=", ""):
        return False
    return all(
        any(p.search(disjunct) for p in PROTECTED_REF_PREDICATES)
        for disjunct in expr.split("||")
    )


def may_run_on_unprotected_ref(job: dict) -> bool:
    """False only when the job's rules (or legacy `only:`) confine it to protected refs.

    GitLab takes the first matching rule, so a job is confined when every rule that can
    start it carries an `if:` that requires a protected ref. A rule without `if:` matches
    everywhere. Workflow rules and `when: never` exclusions in front of an unconditional
    rule are not modelled: such a job is reported as able to run anywhere, which errs
    toward a failing check, never toward a silent pass.
    """
    rules = job.get("rules")
    if isinstance(rules, list) and rules:
        starters = [r for r in rules if not (isinstance(r, dict) and r.get("when") == "never")]
        return not starters or not all(
            isinstance(r, dict) and if_requires_protected_ref(r.get("if")) for r in starters
        )
    only = job.get("only")
    refs = only.get("refs") if isinstance(only, dict) else only
    if isinstance(refs, list) and refs:
        return not all(str(ref) in DEFAULT_BRANCH_NAMES for ref in refs)
    return True


def is_on_request_only(job: dict) -> bool:
    """True when the job can only start on request, so no pipeline waits on it."""
    if job.get("when") == "manual":
        return True
    rules = job.get("rules")
    if not isinstance(rules, list) or not rules:
        return False
    whens = [r.get("when") if isinstance(r, dict) else None for r in rules]
    return all(w in ("manual", "never") for w in whens)


def job_tag_sets(root_dir: Path) -> tuple[dict[frozenset, dict[str, list[str]]], list[str]]:
    """Distinct effective tag sets -> {"awaited": [jobs], "manual": [jobs]}, plus notes."""
    merged, _origin, unresolved = merge_config(root_dir)
    default_block = merged.get("default") if isinstance(merged.get("default"), dict) else {}
    default_tags = default_block.get("tags") or []
    sets: dict[frozenset, dict[str, list[str]]] = {}
    variable_jobs: list[str] = []

    def add(tags: list, name: str, on_request: bool, exposed: bool = True) -> None:
        key = frozenset(str(t) for t in tags)
        bucket = sets.setdefault(key, {"awaited": [], "manual": [], "exposed": []})
        bucket["manual" if on_request else "awaited"].append(name)
        # Awaited jobs that can run on an unprotected ref: the ones a protected-refs
        # runner would leave pending.
        if exposed and not on_request:
            bucket["exposed"].append(name)

    for name, node in merged.items():
        if name in RESERVED_KEYS or name.startswith(".") or not isinstance(node, dict):
            continue
        job, _source = resolve_job(merged, name)
        # A trigger (bridge) job starts a downstream pipeline and never needs a runner.
        if "script" not in job and "run" not in job:
            continue
        if is_disabled_stub(job):
            continue
        tags = effective_tags(job, default_tags)
        if tags is None:
            tags = []
        tags = tags if isinstance(tags, list) else [tags]
        if any("$" in str(t) for t in tags):
            variable_jobs.append(name)
            continue
        add(tags, name, is_on_request_only(job), may_run_on_unprotected_ref(job))

    notes: list[str] = []
    if variable_jobs:
        notes.append("tags set from CI variables are not judged offline: "
                     + ", ".join(sorted(variable_jobs)[:10]))
    unknown = [u for u in unresolved if not str(u).startswith("template:")]
    if unknown:
        raise Unknown("includes that cannot be read offline define jobs of unknown tags: "
                      + "; ".join(map(str, unknown)))
    for entry in unresolved:
        add(default_tags, f"<jobs of {entry}>", False)
        notes.append(f"{entry}: its jobs run on the default: tags")
    return sets, notes


def glab_json(path: str) -> object:
    try:
        out = subprocess.run(["glab", "api", path], capture_output=True, text=True,
                             timeout=API_TIMEOUT_S)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise Unknown(f"glab api {path}: {exc}") from exc
    if out.returncode != 0:
        detail = out.stderr.strip() or out.stdout.strip()
        if FORBIDDEN_RE.search(detail):
            raise Forbidden(f"glab api {path}: {detail}")
        raise Unknown(f"glab api {path}: {detail}")
    try:
        return json.loads(out.stdout)
    except ValueError as exc:
        raise Unknown(f"glab api {path}: not JSON") from exc


def fetch_runners(project: str) -> tuple[list[dict], list[str]]:
    """The project's runners with their tags, plus notes; the list carries no tags.

    A 403 on the listing itself stays Unknown (exit 2): without the listing nothing is
    known. A 403 on one runner's detail skips that runner as a non-taker and names it.
    """
    listing: list = []
    page = 1
    while page <= MAX_PAGES:
        chunk = glab_json(f"projects/{quote(project, safe='')}/runners"
                          f"?type=project_type&per_page={PAGE_SIZE}&page={page}")
        if not isinstance(chunk, list):
            raise Unknown("the runner listing is not a list")
        listing.extend(chunk)
        if len(chunk) < PAGE_SIZE:
            break
        page += 1
    else:
        raise Unknown(f"the runner listing did not end within {MAX_PAGES} pages")
    ids = [r.get("id") for r in listing if isinstance(r, dict)]
    if len(ids) > MAX_DETAIL:
        raise Unknown(f"{len(ids)} runners listed; refusing more than {MAX_DETAIL} "
                      "detail calls")

    def detail(rid: object) -> dict | None:
        # Caught inside the pool callable: pool.map re-raises the first exception while
        # results are iterated, so a try/except around the map would abort every runner.
        try:
            return glab_json(f"runners/{rid}")
        except Forbidden:
            return None

    with ThreadPoolExecutor(max_workers=8) as pool:
        details = list(pool.map(detail, ids))
    runners = [d for d in details if d is not None]
    skipped = [str(rid) for rid, d in zip(ids, details) if d is None]
    notes = []
    if skipped:
        notes.append("runner detail forbidden (403), skipped as non-takers: "
                     + ", ".join(skipped))
    notes.append("project runners only (type=project_type); group and instance runners "
                 "are not read")
    return runners, notes


def validate_runners(runners: object) -> list[dict]:
    if not isinstance(runners, list):
        raise Unknown("runners must be a JSON list of runner objects")
    for r in runners:
        if not isinstance(r, dict) or "id" not in r or not isinstance(r.get("tag_list", []), list):
            raise Unknown(f"malformed runner record: {str(r)[:120]}")
        if "status" not in r and "online" not in r:
            raise Unknown(f"runner {r['id']} says neither status nor online")
    return runners


def is_online(runner: dict) -> bool:
    # `online` is deprecated in the API; `status` is authoritative when present.
    if "status" in runner:
        return runner["status"] == "online"
    return bool(runner.get("online"))


def is_protected_only(runner: dict) -> bool:
    return runner.get("access_level") == "ref_protected"


def can_take(runner: dict, tags: frozenset) -> bool:
    if not is_online(runner) or runner.get("paused"):
        return False
    if not tags and not runner.get("run_untagged"):
        return False
    return tags <= set(runner.get("tag_list") or [])


def report(sets: dict, notes: list[str], runners: list[dict]) -> int:
    uncovered = 0
    protected_only = 0
    for tags in sorted(sets, key=lambda s: sorted(s)):
        jobs = sets[tags]
        takers = [r for r in runners if can_take(r, tags)]
        label = ",".join(sorted(tags)) or "(untagged)"
        counts = f"{len(jobs['awaited'])} awaited, {len(jobs['manual'])} on-request job(s)"
        names = ", ".join(f"{r['id']} {r.get('description') or ''}".strip() for r in takers)
        if any(not is_protected_only(r) for r in takers):
            print(f"COVERED    {label} — {counts} — {names}")
        elif takers:
            # Jobs on protected refs run; jobs on any other ref wait. That is only harmless
            # when nothing awaited runs anywhere else (#2106).
            exposed = jobs.get("exposed", [])
            if tags & FAIL_CLOSED.keys():
                print(f"COVERED-PROTECTED {label} — {counts} — {names}; protected refs only, "
                      "by design for the deploy boundary")
            elif exposed:
                protected_only += 1
                print(f"COVERED-PROTECTED {label} — {counts} — {names}; protected refs only, "
                      "and awaited jobs can run on unprotected refs: their MR pipelines "
                      "stay pending")
                print(f"           e.g. {', '.join(sorted(exposed)[:5])}")
            else:
                print(f"COVERED-PROTECTED {label} — {counts} — {names}; protected refs only, "
                      "and every awaited job runs on protected refs only")
        elif tags & FAIL_CLOSED.keys():
            reason = "; ".join(FAIL_CLOSED[t] for t in sorted(tags & FAIL_CLOSED.keys()))
            print(f"FAIL-CLOSED {label} — {counts}; {reason}")
        elif jobs["awaited"]:
            uncovered += 1
            print(f"UNCOVERED  {label} — {counts}; no online, unpaused, unprotected runner "
                  "holds these tags")
            print(f"           e.g. {', '.join(sorted(jobs['awaited'])[:5])}")
        else:
            print(f"IDLE       {label} — {counts}; uncovered, but nothing waits on it")
    for note in notes:
        print(f"NOTE       {note}")
    if uncovered:
        print(f"check_runner_coverage: {uncovered} awaited tag set(s) have no runner; "
              "pipelines needing them stay pending (see docs/ci/LOCAL_RUNNER.md)")
    if protected_only:
        print(f"check_runner_coverage: {protected_only} awaited tag set(s) are held only by "
              "protected-refs runners; MR pipelines on unprotected branches stay pending")
    if uncovered or protected_only:
        return 1
    print(f"check_runner_coverage: every awaited tag set has an online runner or is fail-closed "
          f"({len(runners)} runner(s) read)")
    return 0


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    ap.add_argument("--root", default=".", help="repository root containing .gitlab-ci.yml")
    ap.add_argument("--project", default=os.environ.get("CI_PROJECT_PATH", DEFAULT_PROJECT))
    ap.add_argument("--runners-json", default=None, help="read runners from this file, not the API")
    args = ap.parse_args(argv)

    try:
        sets, notes = job_tag_sets(Path(args.root).resolve())
        if args.runners_json:
            try:
                raw = json.loads(Path(args.runners_json).read_text())
            except (OSError, ValueError) as exc:
                raise Unknown(f"cannot read {args.runners_json}: {exc}") from exc
        else:
            raw, fetch_notes = fetch_runners(args.project)
            notes = notes + fetch_notes
        return report(sets, notes, validate_runners(raw))
    except (FileNotFoundError, yaml.YAMLError) as exc:
        print(f"check_runner_coverage: cannot read the CI configuration: {exc}", file=sys.stderr)
        return 2
    except Unknown as exc:
        print(f"check_runner_coverage: {exc}; coverage NOT verified", file=sys.stderr)
        return 2
    except Exception as exc:  # noqa: BLE001 - a crash must read as unknown, never as an outage
        print(f"check_runner_coverage: internal error {type(exc).__name__}: {exc}; "
              "coverage NOT verified", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
