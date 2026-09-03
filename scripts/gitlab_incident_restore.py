#!/usr/bin/env python3
"""Restore GitLab issue state after an unauthorized bulk mutation.

Reconstructs each issue's prior state from GitLab's own immutable audit trail
(``resource_state_events`` and ``resource_label_events``) and reverts only the
changes attributable to the incident. It never infers completion, never closes
an issue, and never deletes evidence: the fabricated notes stay in place and a
retraction note is appended beside them.

Read-only by default. ``--apply`` is required for any mutation.

Incident of record: ``scripts/work_item_reconciliation_engine.py`` (removed;
git blob 1270e6200cf7838578d5a2f18dbc9208125e2b57) closed 118 issues on
2026-08-31T00:22Z with fabricated verification reports.
"""

import argparse
import json
import subprocess
import sys
import time
from datetime import datetime, timezone

PROJECT_ID = "74495585"
# The exact heading the unauthorized engine wrote. Issues without it are never touched.
INCIDENT_SIGNATURE = "Universal Reconciliation & Verification Report"


class ApiError(RuntimeError):
    """A GitLab call failed. Never silently degraded into an empty result.

    Throttling and transport errors must not read as "nothing to do": an empty
    plan derived from failed reads would make apply mode a silent no-op.
    """


def api(endpoint, method="GET", fields=None, retries=4):
    """Call the GitLab API through glab, retrying transient failures.

    Raises ApiError when the call cannot be completed. Callers that genuinely
    tolerate absence pass through `api_optional`.
    """
    cmd = ["glab", "api"]
    if method != "GET":
        cmd.extend(["-X", method])
    for key, value in (fields or {}).items():
        cmd.extend(["-f", f"{key}={value}"])
    cmd.append(endpoint)

    last = None
    for attempt in range(retries):
        result = subprocess.run(cmd, capture_output=True, text=True)
        if result.returncode == 0:
            try:
                return json.loads(result.stdout)
            except json.JSONDecodeError:
                return result.stdout
        last = (result.returncode, result.stderr.strip()[:200])
        time.sleep(2 ** attempt)
    raise ApiError(f"{method} {endpoint} failed after {retries} attempts: {last}")


def paged(endpoint_template, max_pages=25):
    """Collect every page. A failed page raises rather than truncating."""
    items = []
    for page in range(1, max_pages + 1):
        data = api(endpoint_template.format(page=page))
        if not isinstance(data, list):
            raise ApiError(f"expected a list from page {page}, got {type(data).__name__}")
        if not data:
            break
        items.extend(data)
    return items


def minute(timestamp):
    """Truncate an ISO timestamp to the minute, for correlating audit events."""
    return (timestamp or "")[:16]


def build_plan(window_prefix):
    """Derive the remediation plan. Pure observation - performs no mutation."""
    closed = paged(
        "projects/" + PROJECT_ID
        + "/issues?state=closed&per_page=100&page={page}&updated_after=2026-08-30T20:00:00Z"
    )
    candidates = [i for i in closed if (i.get("closed_at") or "").startswith(window_prefix)]

    plan = []
    for issue in candidates:
        iid = issue["iid"]
        notes = api(f"projects/{PROJECT_ID}/issues/{iid}/notes?per_page=100") or []
        fabricated = [n for n in notes if INCIDENT_SIGNATURE in (n.get("body") or "")]
        if not fabricated:
            continue  # Not attributable to the incident. Fail closed: leave it alone.

        stamp = minute(fabricated[0]["created_at"])
        label_events = api(
            f"projects/{PROJECT_ID}/issues/{iid}/resource_label_events?per_page=100"
        ) or []
        state_events = api(
            f"projects/{PROJECT_ID}/issues/{iid}/resource_state_events?per_page=100"
        ) or []

        at_incident = [e for e in label_events if minute(e.get("created_at")) == stamp]
        added = [(e.get("label") or {}).get("name") for e in at_incident if e.get("action") == "add"]
        removed = [
            (e.get("label") or {}).get("name") for e in at_incident if e.get("action") == "remove"
        ]

        closed_by_incident = any(
            e.get("state") == "closed" and minute(e.get("created_at")) == stamp
            for e in state_events
        )
        reopened_after = any(
            e.get("state") == "reopened"
            and (e.get("created_at") or "") > fabricated[0]["created_at"]
            for e in state_events
        )

        current = issue.get("labels", [])
        restored = [l for l in current if l not in added] + [l for l in removed if l]

        plan.append({
            "iid": iid,
            "title": issue["title"],
            "prior_state": {
                "state": "opened" if closed_by_incident else "closed",
                "labels": sorted(restored),
            },
            "observed_state": {"state": issue.get("state"), "labels": sorted(current)},
            "mutations": {
                # Only reopen what the incident itself closed. An issue that was
                # already closed beforehand stays closed.
                "reopen": closed_by_incident and not reopened_after,
                "labels": sorted(restored) if (added or removed) else None,
                "retraction_note": True,
            },
            "reason": "state changed by unauthorized bulk mutation without evidence",
            "evidence": {
                "fabricated_note_id": fabricated[0]["id"],
                "fabricated_note_at": fabricated[0]["created_at"],
                "labels_added_by_incident": [l for l in added if l],
                "labels_removed_by_incident": [l for l in removed if l],
                "closed_by_incident": closed_by_incident,
                "already_reopened": reopened_after,
            },
        })
    return sorted(plan, key=lambda r: r["iid"])


RETRACTION = """## Retraction - automated closure was not evidence-based

This issue was closed by an unauthorized bulk script that closed **every open
issue** in the project without checking any evidence. Its verification report
above is void:

- the requirement verdicts were generated from the issue's own checkboxes, not from any check;
- the quoted test result was a hardcoded string and no test run produced it;
- the script had no code path that could leave an issue open.

The prior state has been restored from GitLab's audit trail. This says nothing
about whether the work is done - only that no evidence was produced either way.
The fabricated note is left in place as incident evidence."""


def apply_one(record, evidence_log):
    """Execute one record's mutations, appending an evidence entry per call."""
    iid = record["iid"]
    mutations = record["mutations"]

    api(f"projects/{PROJECT_ID}/issues/{iid}/notes", method="POST", fields={"body": RETRACTION})

    fields = {}
    if mutations["reopen"]:
        fields["state_event"] = "reopen"
    if mutations["labels"] is not None:
        fields["labels"] = ",".join(mutations["labels"])
    if not fields:
        return

    try:
        response = api(f"projects/{PROJECT_ID}/issues/{iid}", method="PUT", fields=fields)
    except ApiError as error:
        evidence_log.append({"iid": iid, "result": "FAILED", "requested": fields,
                             "error": str(error)})
        return

    evidence_log.append({
        "iid": iid,
        "requested": fields,
        "reason": record["reason"],
        "prior_state": record["prior_state"],
        "observed_before": record["observed_state"],
        "resulting_state": {"state": response.get("state"), "labels": response.get("labels")},
        "gitlab_identity": {
            "id": response.get("id"),
            "iid": response.get("iid"),
            "updated_at": response.get("updated_at"),
        },
        "source": "scripts/gitlab_incident_restore.py",
        "at": datetime.now(timezone.utc).isoformat(),
        "result": "OK",
    })


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true",
                        help="perform the mutations (default: report only)")
    parser.add_argument("--window", default="2026-08-31T00:2",
                        help="closed_at prefix identifying the incident window")
    parser.add_argument("--plan-out", help="write the plan as JSON to this path")
    parser.add_argument("--evidence-out", help="write the apply evidence log to this path")
    parser.add_argument("--expect", type=int,
                        help="required plan size; apply aborts if discovery finds a "
                             "different number than the one that was reviewed")
    args = parser.parse_args()

    try:
        plan = build_plan(args.window)
    except ApiError as error:
        print(f"discovery failed: {error}", file=sys.stderr)
        print("Refusing to continue: a failed read must not be read as an empty plan.",
              file=sys.stderr)
        return 2
    reopen = sum(1 for r in plan if r["mutations"]["reopen"])
    relabel = sum(1 for r in plan if r["mutations"]["labels"] is not None)

    print(f"incident window  : {args.window}")
    print(f"attributable     : {len(plan)} issues (fabricated note present)")
    print(f"to reopen        : {reopen}")
    print(f"labels to restore: {relabel}")
    print(f"mode             : {'APPLY' if args.apply else 'REPORT ONLY (no mutation)'}")

    if args.plan_out:
        with open(args.plan_out, "w") as handle:
            json.dump(plan, handle, indent=1)
        print(f"plan written     : {args.plan_out}")

    if not args.apply:
        print("\nNo mutation performed. Re-run with --apply to execute this plan.")
        return 0

    # Fail closed on a suspicious plan. An empty plan in apply mode is far more
    # likely to mean discovery broke than that the incident vanished, and a plan
    # that no longer matches the reviewed size must not be applied unreviewed.
    if not plan:
        print("Refusing to apply an empty plan - discovery found nothing to restore.",
              file=sys.stderr)
        return 2
    if args.expect is not None and len(plan) != args.expect:
        print(f"Refusing to apply: expected {args.expect} issues, discovery found {len(plan)}.",
              file=sys.stderr)
        return 2

    evidence_log = []
    for index, record in enumerate(plan, 1):
        apply_one(record, evidence_log)
        print(f"[{index}/{len(plan)}] #{record['iid']} restored")

    failures = [e for e in evidence_log if e["result"] == "FAILED"]
    if args.evidence_out:
        with open(args.evidence_out, "w") as handle:
            json.dump(evidence_log, handle, indent=1)
        print(f"evidence written : {args.evidence_out}")
    print(f"\nrestored: {len(evidence_log) - len(failures)}  failed: {len(failures)}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
