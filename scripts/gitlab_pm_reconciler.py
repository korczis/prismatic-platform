#!/usr/bin/env python3
"""
Prismatic Platform - GitLab Project Management Reconciler & Control Plane
========================================================================
Doctrine: GITL v1.4.0 · NMND · ZERO · PERF · SCTX
Version: 1.0.0
Author: ARCHER SUPREME (COSMIC CLEARANCE)

Capabilities:
- Idempotent configuration reconciliation (Boards, Lists, Labels)
- Graceful degradation across GitLab plans (Free/Premium/Ultimate)
- Flow, Delivery, Quality, and Traceability metrics calculation
- Real-time situational awareness dashboard (Human & JSON)
- Modes: --check, --plan, --apply, --status, --metrics, --json
"""

import argparse
import datetime
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

# --- YAML / JSON Configuration Parser (Zero-dependency) ---

def parse_simple_yaml(text):
    """
    Deterministic recursive YAML parser for dicts, lists, and scalars without external dependencies.
    """
    lines = text.splitlines()
    cleaned = []
    for line in lines:
        c_pos = line.find('#')
        if c_pos != -1:
            in_q = False
            q_c = None
            buf = []
            for ch in line:
                if ch in ('"', "'"):
                    if not in_q:
                        in_q = True
                        q_c = ch
                    elif ch == q_c:
                        in_q = False
                        q_c = None
                elif ch == '#' and not in_q:
                    break
                buf.append(ch)
            line = ''.join(buf)
        if line.strip():
            indent = len(line) - len(line.lstrip(' '))
            cleaned.append((indent, line.strip()))
    
    def parse_val(v):
        if v is None or v == '':
            return None
        v = v.strip()
        if (v.startswith('"') and v.endswith('"')) or (v.startswith("'") and v.endswith("'")):
            return v[1:-1]
        if v.lower() == 'true':
            return True
        if v.lower() == 'false':
            return False
        if v.lower() == 'null':
            return None
        if re.match(r'^-?\d+$', v):
            return int(v)
        if re.match(r'^-?\d+\.\d+$', v):
            return float(v)
        if v.startswith('[') and v.endswith(']'):
            raw_items = [i.strip() for i in v[1:-1].split(',') if i.strip()]
            return [parse_val(i) for i in raw_items]
        return v

    def parse_block(idx, current_indent):
        if idx >= len(cleaned):
            return None, idx
        
        is_list = cleaned[idx][1].startswith('- ')
        
        if is_list:
            res = []
            while idx < len(cleaned):
                ind, text = cleaned[idx]
                if ind < current_indent:
                    break
                if ind > current_indent and not text.startswith('- '):
                    break
                if text.startswith('- '):
                    sub_text = text[2:].strip()
                    if ':' in sub_text and not (sub_text.startswith('"') or sub_text.startswith("'")):
                        k, v = sub_text.split(':', 1)
                        k, v = k.strip(), v.strip()
                        obj = {}
                        if v:
                            obj[k] = parse_val(v)
                        else:
                            sub_block, idx_next = parse_block(idx + 1, ind + 2)
                            obj[k] = sub_block
                            idx = idx_next - 1
                        
                        # Consume additional properties of this list object
                        while idx + 1 < len(cleaned):
                            next_ind, next_text = cleaned[idx + 1]
                            if next_ind <= ind or next_text.startswith('- '):
                                break
                            if ':' in next_text:
                                nk, nv = next_text.split(':', 1)
                                nk, nv = nk.strip(), nv.strip()
                                if nv:
                                    obj[nk] = parse_val(nv)
                                    idx += 1
                                else:
                                    sub_block, idx_next = parse_block(idx + 2, next_ind + 2)
                                    obj[nk] = sub_block
                                    idx = idx_next - 1
                            else:
                                break
                        res.append(obj)
                        idx += 1
                    else:
                        res.append(parse_val(sub_text))
                        idx += 1
                else:
                    break
            return res, idx
        else:
            res = {}
            while idx < len(cleaned):
                ind, text = cleaned[idx]
                if ind < current_indent:
                    break
                if ':' in text:
                    k, v = text.split(':', 1)
                    k, v = k.strip(), v.strip()
                    if v:
                        res[k] = parse_val(v)
                        idx += 1
                    else:
                        if idx + 1 < len(cleaned):
                            next_ind = cleaned[idx + 1][0]
                            if next_ind > ind:
                                sub_block, idx_next = parse_block(idx + 1, next_ind)
                                res[k] = sub_block
                                idx = idx_next
                            else:
                                res[k] = None
                                idx += 1
                        else:
                            res[k] = None
                            idx += 1
                else:
                    idx += 1
            return res, idx

    res, _ = parse_block(0, 0)
    return res or {}


# --- GitLab API Client ---

class GitLabClient:
    def __init__(self, project_path=None):
        self.project_path = project_path or self._detect_project()
        self.project_id = None
        self.project_data = None
        self.headers = {}
        self.tier = "unknown"

    def _detect_project(self):
        env_proj = os.getenv("GITLAB_PROJECT") or os.getenv("GITLAB_PROJECT_PATH")
        if env_proj:
            return env_proj
        # Auto-detect from git remote
        try:
            res = subprocess.run(["git", "remote", "get-url", "origin"], capture_output=True, text=True)
            if res.returncode == 0:
                url = res.stdout.strip()
                match = re.search(r'[:/]([\w\-]+/[\w\-]+)(?:\.git)?$', url)
                if match:
                    return match.group(1)
        except Exception:
            pass
        return "korczis/prismatic-platform"

    def run_cmd(self, cmd, max_retries=5):
        # Argv-only by contract. The original accepted a shell string built by
        # f-string interpolation of config-supplied values (label names,
        # descriptions, colors) and ran it with shell=True — a shell-injection
        # surface. Values in an argv list reach glab verbatim as single
        # arguments, so quoting is not the caller's problem. Fail fast on a
        # string rather than quietly re-opening the hole.
        if not isinstance(cmd, (list, tuple)) or not all(isinstance(a, str) for a in cmd):
            raise TypeError("run_cmd expects an argv list of strings, never a shell string")
        for attempt in range(max_retries):
            res = subprocess.run(list(cmd), capture_output=True, text=True)
            if res.returncode == 0:
                return res.stdout, None, 0
            
            # Check for 429 rate limit or transient network error
            err_msg = res.stderr or res.stdout
            if "429" in err_msg or "Too many requests" in err_msg or "rate limit" in err_msg.lower():
                wait_secs = (attempt + 1) * 3
                print(f"[!] GitLab rate limit encountered (429). Backing off for {wait_secs}s (attempt {attempt+1}/{max_retries})...", file=sys.stderr)
                time.sleep(wait_secs)
                continue
            
            # Non-rate-limit error
            return res.stdout, res.stderr, res.returncode
        return "", "Max retries exceeded on 429", 1

    @staticmethod
    def _form_args(data):
        args = []
        if data:
            for k, v in data.items():
                if v is not None:
                    if isinstance(v, bool):
                        v = str(v).lower()
                    args += ["-F", f"{k}={v}"]
        return args

    def api_get(self, endpoint):
        out, err, code = self.run_cmd(["glab", "api", endpoint])
        if code != 0 or not out.strip():
            return None
        try:
            return json.loads(out)
        except Exception:
            return None

    def api_get_paginated(self, endpoint):
        out, err, code = self.run_cmd(["glab", "api", endpoint, "--paginate"])
        if code != 0:
            # An empty list here would read as "no items" downstream (drift,
            # apply, metrics) and silently pass as reality. Fail loudly.
            raise RuntimeError(
                f"glab api --paginate failed for '{endpoint}': {(err or out or '').strip()}"
            )
        if not out.strip():
            return []
        decoder = json.JSONDecoder()
        pos = 0
        items = []
        raw = out.strip()
        while pos < len(raw):
            while pos < len(raw) and raw[pos].isspace():
                pos += 1
            if pos >= len(raw):
                break
            try:
                obj, idx = decoder.raw_decode(raw[pos:])
            except ValueError as exc:
                # Format drift in glab's paginated output must be an error,
                # not a truncated result that downstream reads as "no items".
                raise RuntimeError(
                    f"Unparseable page in glab --paginate output for '{endpoint}'"
                    f" at offset {pos}: {exc}"
                ) from exc
            pos += idx
            if isinstance(obj, list):
                items.extend(obj)
            elif isinstance(obj, dict):
                items.append(obj)
        return items

    def api_post(self, endpoint, data=None):
        out, err, code = self.run_cmd(
            ["glab", "api", endpoint, "-X", "POST", *self._form_args(data)]
        )
        if code != 0:
            return None, (err.strip() if err else "API error")
        try:
            return json.loads(out), None
        except Exception:
            return {"raw": out}, None

    def api_put(self, endpoint, data=None):
        out, err, code = self.run_cmd(
            ["glab", "api", endpoint, "-X", "PUT", *self._form_args(data)]
        )
        if code != 0:
            return None, (err.strip() if err else "API error")
        try:
            return json.loads(out), None
        except Exception:
            return {"raw": out}, None

    def api_delete(self, endpoint):
        out, err, code = self.run_cmd(["glab", "api", endpoint, "-X", "DELETE"])
        return code == 0, (err.strip() if err else "")

    def bootstrap(self):
        # Path-derived lookup only. A previous revision tried a hardcoded
        # numeric project ID first, which silently targeted the wrong project
        # when the tool ran against a fork or another environment.
        proj_encoded = self.project_path.replace("/", "%2F")
        self.project_data = self.api_get(f"projects/{proj_encoded}")
        if not self.project_data:
            raise RuntimeError(f"Could not resolve GitLab project '{self.project_path}'")
        self.project_id = self.project_data["id"]

        # Detect tier from namespace
        ns = self.project_data.get("namespace", {})
        ns_id = ns.get("id") or ns.get("path")
        if ns_id:
            ns_data = self.api_get(f"namespaces/{ns_id}")
            if ns_data and "plan" in ns_data:
                self.tier = ns_data["plan"]
            else:
                self.tier = "free"
        else:
            self.tier = "free"

    @property
    def project_api_path(self):
        return f"projects/{self.project_id}"


# --- Reconciler Core ---

class PMReconciler:
    def __init__(self, client: GitLabClient, config_dir: Path):
        self.client = client
        self.config_dir = config_dir
        self.boards_spec = {}
        self.labels_spec = {}
        self.workflow_spec = {}
        self.metrics_spec = {}
        self.load_specs()

    def load_specs(self):
        b_file = self.config_dir / "boards.yml"
        l_file = self.config_dir / "labels.yml"
        w_file = self.config_dir / "workflow.yml"
        m_file = self.config_dir / "metrics.yml"

        if b_file.exists():
            self.boards_spec = parse_simple_yaml(b_file.read_text())
        if l_file.exists():
            self.labels_spec = parse_simple_yaml(l_file.read_text())
        if w_file.exists():
            self.workflow_spec = parse_simple_yaml(w_file.read_text())
        if m_file.exists():
            self.metrics_spec = parse_simple_yaml(m_file.read_text())

    def audit_remote_state(self):
        print(f"[*] Auditing remote GitLab state for {self.client.project_path} (ID: {self.client.project_id}, Tier: {self.client.tier})...")
        remote_labels = self.client.api_get_paginated(f"{self.client.project_api_path}/labels?per_page=100")
        remote_boards = self.client.api_get(f"{self.client.project_api_path}/boards") or []
        remote_milestones = self.client.api_get_paginated(f"{self.client.project_api_path}/milestones?per_page=100")

        # Enrich boards with lists
        for b in remote_boards:
            b_lists = self.client.api_get(f"{self.client.project_api_path}/boards/{b['id']}/lists") or []
            b["lists"] = b_lists

        return {
            "labels": remote_labels,
            "boards": remote_boards,
            "milestones": remote_milestones
        }

    def generate_plan(self, remote_state):
        plan = {
            "labels_to_create": [],
            "labels_to_update": [],
            "boards_to_create": [],
            "boards_to_update": [],
            "boards_to_delete": [],
            "lists_to_create": [],
            "lists_to_delete": []
        }

        # 1. Labels Plan
        existing_labels = {l["name"]: l for l in remote_state["labels"]}
        for tax in self.labels_spec.get("taxonomies", []):
            for l_spec in tax.get("labels", []):
                name = l_spec["name"]
                color = l_spec.get("color", "#6699cc")
                desc = l_spec.get("description", "")

                if name not in existing_labels:
                    plan["labels_to_create"].append({"name": name, "color": color, "description": desc})
                else:
                    curr = existing_labels[name]
                    # Check color drift
                    if color.lower() != (curr.get("color") or "").lower():
                        plan["labels_to_update"].append({"id": curr["id"], "name": name, "color": color, "description": desc})

        # 2. Milestones lookup map
        milestones_by_title = {m["title"]: m for m in remote_state["milestones"]}

        # 3. Labels lookup map (post potential creation)
        label_id_by_name = {l["name"]: l["id"] for l in remote_state["labels"]}

        # 4. Boards Plan
        desired_boards = self.boards_spec.get("boards", [])
        existing_boards = {b["name"]: b for b in remote_state["boards"]}

        # Legacy boards detection (boards not in spec)
        desired_board_names = {b["name"] for b in desired_boards}
        for b in remote_state["boards"]:
            if b["name"] not in desired_board_names:
                plan["boards_to_delete"].append({"id": b["id"], "name": b["name"]})

        for b_spec in desired_boards:
            name = b_spec["name"]
            desired_lists = b_spec.get("lists", [])

            if name not in existing_boards:
                plan["boards_to_create"].append({
                    "name": name,
                    "hide_backlog_list": b_spec.get("hide_backlog_list", False),
                    "hide_closed_list": b_spec.get("hide_closed_list", False),
                    "desired_lists": desired_lists
                })
            else:
                curr_b = existing_boards[name]
                # Check lists inside board
                curr_lists = curr_b.get("lists", [])
                
                # Check existing list signatures
                existing_list_signatures = set()
                for l in curr_lists:
                    if l.get("label"):
                        existing_list_signatures.add(("label", l["label"]["name"]))
                    elif l.get("milestone"):
                        existing_list_signatures.add(("milestone", l["milestone"]["title"]))

                # Desired list signatures
                desired_list_signatures = set()
                for dl in desired_lists:
                    if dl.get("type") == "label":
                        desired_list_signatures.add(("label", dl.get("label")))
                    elif dl.get("type") == "milestone":
                        desired_list_signatures.add(("milestone", dl.get("milestone_title")))

                # Missing lists to create
                for dl in desired_lists:
                    sig = ("label", dl.get("label")) if dl.get("type") == "label" else ("milestone", dl.get("milestone_title"))
                    if sig not in existing_list_signatures:
                        plan["lists_to_create"].append({
                            "board_id": curr_b["id"],
                            "board_name": name,
                            "spec": dl
                        })

                # Extra lists to delete
                for l in curr_lists:
                    sig = None
                    if l.get("label"):
                        sig = ("label", l["label"]["name"])
                    elif l.get("milestone"):
                        sig = ("milestone", l["milestone"]["title"])
                    if sig and sig not in desired_list_signatures:
                        plan["lists_to_delete"].append({
                            "board_id": curr_b["id"],
                            "board_name": name,
                            "list_id": l["id"],
                            "signature": sig
                        })

        return plan

    def apply_plan(self, plan, remote_state):
        print("\n========================================================")
        print("EXECUTING RECONCILIATION PLAN (IDEMPOTENT APPLIER)")
        print("========================================================")

        # Partial failures must surface as a non-zero outcome: a printed
        # warning followed by "executed successfully" left the reconciler in a
        # silently non-idempotent state (label creation failed, board creation
        # proceeded and skipped its lists).
        failures = []

        # 1. Create Missing Labels
        if plan["labels_to_create"]:
            print(f"\n[*] Creating {len(plan['labels_to_create'])} missing labels...")
            for l in plan["labels_to_create"]:
                data = {"name": l["name"], "color": l["color"], "description": l["description"]}
                res, err = self.client.api_post(f"{self.client.project_api_path}/labels", data)
                if err:
                    print(f"  [-] Failed to create label {l['name']}: {err}")
                    failures.append(f"create label '{l['name']}': {err}")
                else:
                    print(f"  [+] Created label '{l['name']}' ({l['color']})")

        # 2. Update Labels
        if plan["labels_to_update"]:
            print(f"\n[*] Updating {len(plan['labels_to_update'])} labels...")
            for l in plan["labels_to_update"]:
                data = {"new_name": l["name"], "color": l["color"], "description": l["description"]}
                res, err = self.client.api_put(f"{self.client.project_api_path}/labels/{l['id']}", data)
                if err:
                    print(f"  [-] Failed to update label {l['name']}: {err}")
                    failures.append(f"update label '{l['name']}': {err}")
                else:
                    print(f"  [+] Updated label '{l['name']}' to color {l['color']}")

        # Re-fetch labels and milestones for ID resolution
        updated_labels = self.client.api_get_paginated(f"{self.client.project_api_path}/labels?per_page=100")
        label_map = {l["name"]: l["id"] for l in updated_labels}
        milestone_map = {m["title"]: m["id"] for m in remote_state["milestones"]}

        # 3. Delete Obsolete Legacy Boards
        if plan["boards_to_delete"]:
            print(f"\n[*] Deleting {len(plan['boards_to_delete'])} obsolete legacy boards...")
            for b in plan["boards_to_delete"]:
                ok, err = self.client.api_delete(f"{self.client.project_api_path}/boards/{b['id']}")
                if ok:
                    print(f"  [+] Deleted legacy board '{b['name']}' (ID: {b['id']})")
                else:
                    print(f"  [-] Failed to delete board '{b['name']}': {err}")
                    failures.append(f"delete board '{b['name']}': {err}")

        # 4. Create New Boards
        if plan["boards_to_create"]:
            print(f"\n[*] Creating {len(plan['boards_to_create'])} canonical boards...")
            for b in plan["boards_to_create"]:
                data = {
                    "name": b["name"],
                    "hide_backlog_list": b["hide_backlog_list"],
                    "hide_closed_list": b["hide_closed_list"]
                }
                res, err = self.client.api_post(f"{self.client.project_api_path}/boards", data)
                if err or not res:
                    print(f"  [-] Failed to create board '{b['name']}': {err}")
                    failures.append(f"create board '{b['name']}': {err}")
                    continue
                board_id = res["id"]
                print(f"  [+] Created board '{b['name']}' (ID: {board_id})")

                # Create lists for this newly created board
                for dl in b["desired_lists"]:
                    self._create_list(board_id, dl, label_map, milestone_map, failures)

        # 5. Delete Extra Lists from existing boards
        if plan["lists_to_delete"]:
            print(f"\n[*] Cleaning up {len(plan['lists_to_delete'])} mismatched lists...")
            for l in plan["lists_to_delete"]:
                ok, err = self.client.api_delete(f"{self.client.project_api_path}/boards/{l['board_id']}/lists/{l['list_id']}")
                if ok:
                    print(f"  [+] Removed list {l['signature']} from board '{l['board_name']}'")
                else:
                    print(f"  [-] Failed to remove list: {err}")
                    failures.append(f"remove list {l['signature']} from '{l['board_name']}': {err}")

        # 6. Add Missing Lists to existing boards
        if plan["lists_to_create"]:
            print(f"\n[*] Adding {len(plan['lists_to_create'])} missing lists to existing boards...")
            for item in plan["lists_to_create"]:
                self._create_list(item["board_id"], item["spec"], label_map, milestone_map, failures)

        if failures:
            print(f"\n[!] Reconciliation finished with {len(failures)} failed mutation(s):")
            for f in failures:
                print(f"    - {f}")
            raise RuntimeError(
                f"apply_plan: {len(failures)} mutation(s) failed; remote state is partial — "
                "re-run 'pm-plan' to see the remaining drift"
            )
        print("\n[✓] Reconciliation mutations executed successfully.")

    def _create_list(self, board_id, list_spec, label_map, milestone_map, failures):
        l_type = list_spec.get("type")
        if l_type == "label":
            label_name = list_spec.get("label")
            label_id = label_map.get(label_name)
            if not label_id:
                print(f"    [-] Cannot create list for label '{label_name}': Label not found in project")
                failures.append(f"list for label '{label_name}': label not found")
                return
            data = {"label_id": label_id}
            res, err = self.client.api_post(f"{self.client.project_api_path}/boards/{board_id}/lists", data)
            if err:
                print(f"    [-] Failed to create list for label '{label_name}': {err}")
                failures.append(f"list for label '{label_name}': {err}")
            else:
                print(f"    [+] Added label list '{label_name}' (ID: {res.get('id')}) to board {board_id}")

        elif l_type == "milestone":
            m_title = list_spec.get("milestone_title")
            m_id = milestone_map.get(m_title)
            if not m_id:
                print(f"    [-] Cannot create list for milestone '{m_title}': Milestone not found")
                failures.append(f"list for milestone '{m_title}': milestone not found")
                return
            data = {"milestone_id": m_id}
            res, err = self.client.api_post(f"{self.client.project_api_path}/boards/{board_id}/lists", data)
            if err:
                print(f"    [-] Failed to create list for milestone '{m_title}': {err}")
                failures.append(f"list for milestone '{m_title}': {err}")
            else:
                print(f"    [+] Added milestone list '{m_title}' (ID: {res.get('id')}) to board {board_id}")


# --- Reporting & Analytics Engine ---

class PMAnalytics:
    def __init__(self, client: GitLabClient):
        self.client = client

    def collect_status(self):
        issues = self.client.api_get_paginated(f"{self.client.project_api_path}/issues?per_page=100&scope=all")
        milestones = self.client.api_get_paginated(f"{self.client.project_api_path}/milestones?per_page=100")
        mrs = self.client.api_get_paginated(f"{self.client.project_api_path}/merge_requests?per_page=100&scope=all")

        open_issues = [i for i in issues if i.get("state") == "opened"]
        closed_issues = [i for i in issues if i.get("state") == "closed"]

        # Status breakdown
        status_counts = {"todo": 0, "in_progress": 0, "review": 0, "verification": 0, "done": 0, "unclassified": 0}
        priority_counts = {"P0": 0, "P1": 0, "P2": 0, "P3": 0, "unassigned": 0}
        scope_counts = {}
        type_counts = {}

        for i in open_issues:
            labels = i.get("labels", [])
            st_found = False
            for l in labels:
                if l in ("status/todo", "status::todo", "status::backlog", "status::ready"):
                    status_counts["todo"] += 1
                    st_found = True
                elif l in ("status/in-progress", "status::in-progress"):
                    status_counts["in_progress"] += 1
                    st_found = True
                elif l in ("status/review", "status::review", "status/in-review"):
                    status_counts["review"] += 1
                    st_found = True
                elif l in ("status/ready-for-verification", "status::needs-verification"):
                    status_counts["verification"] += 1
                    st_found = True
                elif l in ("status/done", "status::done", "status/done-evidence-found"):
                    status_counts["done"] += 1
                    st_found = True
            if not st_found:
                status_counts["unclassified"] += 1

            p_found = False
            for l in labels:
                if l.startswith("priority/P0") or l == "priority::critical":
                    priority_counts["P0"] += 1
                    p_found = True
                elif l.startswith("priority/P1") or l == "priority::high":
                    priority_counts["P1"] += 1
                    p_found = True
                elif l.startswith("priority/P2") or l == "priority::medium":
                    priority_counts["P2"] += 1
                    p_found = True
                elif l.startswith("priority/P3") or l == "priority::low":
                    priority_counts["P3"] += 1
                    p_found = True
            if not p_found:
                priority_counts["unassigned"] += 1

            for l in labels:
                if l.startswith("scope/"):
                    s_name = l.split("/", 1)[1]
                    scope_counts[s_name] = scope_counts.get(s_name, 0) + 1
                elif l.startswith("type/"):
                    t_name = l.split("/", 1)[1]
                    type_counts[t_name] = type_counts.get(t_name, 0) + 1

        # Calculate Flow Metrics
        lead_times = []
        now = datetime.datetime.now(datetime.timezone.utc)
        for i in closed_issues:
            c_at = i.get("created_at")
            cl_at = i.get("closed_at")
            if c_at and cl_at:
                try:
                    t_c = datetime.datetime.fromisoformat(c_at.replace("Z", "+00:00"))
                    t_cl = datetime.datetime.fromisoformat(cl_at.replace("Z", "+00:00"))
                    lead_times.append((t_cl - t_c).total_seconds() / 3600.0)
                except Exception:
                    pass

        median_lead_time = sorted(lead_times)[len(lead_times) // 2] if lead_times else 0.0

        # Throughput in last 7 days
        recent_closed = 0
        seven_days_ago = now - datetime.timedelta(days=7)
        for i in closed_issues:
            cl_at = i.get("closed_at")
            if cl_at:
                try:
                    t_cl = datetime.datetime.fromisoformat(cl_at.replace("Z", "+00:00"))
                    if t_cl >= seven_days_ago:
                        recent_closed += 1
                except Exception:
                    pass

        # Traceability coverage
        with_milestone = sum(1 for i in issues if i.get("milestone"))
        with_assignee = sum(1 for i in issues if i.get("assignee") or i.get("assignees"))
        with_priority = sum(1 for i in issues if any(l.startswith("priority/") for l in i.get("labels", [])))

        active_milestones = [m for m in milestones if m.get("state") == "active"]

        return {
            "timestamp": now.isoformat(),
            "project": {
                "id": self.client.project_id,
                "path": self.client.project_path,
                "tier": self.client.tier
            },
            "inventory": {
                "total_issues": len(issues),
                "open_issues": len(open_issues),
                "closed_issues": len(closed_issues),
                "total_mrs": len(mrs),
                "active_milestones": len(active_milestones)
            },
            "flow": {
                "wip_active": status_counts["in_progress"] + status_counts["review"] + status_counts["verification"],
                "status_breakdown": status_counts,
                "median_lead_time_hours": round(median_lead_time, 1),
                "throughput_7d": recent_closed
            },
            "priorities": priority_counts,
            "top_scopes": sorted(scope_counts.items(), key=lambda x: x[1], reverse=True)[:6],
            "top_types": sorted(type_counts.items(), key=lambda x: x[1], reverse=True)[:6],
            "traceability": {
                "milestone_coverage_pct": round((with_milestone / len(issues) * 100), 1) if issues else 100.0,
                "assignee_coverage_pct": round((with_assignee / len(issues) * 100), 1) if issues else 100.0,
                "priority_coverage_pct": round((with_priority / len(issues) * 100), 1) if issues else 100.0
            },
            "milestones": [
                {
                    "iid": m.get("iid"),
                    "title": m.get("title"),
                    "due_date": m.get("due_date"),
                    "state": m.get("state"),
                    "web_url": m.get("web_url")
                }
                for m in active_milestones
            ]
        }

    def print_dashboard(self, report):
        p = report["project"]
        inv = report["inventory"]
        fl = report["flow"]
        pr = report["priorities"]
        tr = report["traceability"]

        print("\n" + "═" * 70)
        print(f"  PRISMATIC PLATFORM · GITLAB PROJECT MANAGEMENT CONTROL PLANE")
        print(f"  Project: {p['path']} (ID: {p['id']} · Plan: {p['tier'].upper()})")
        print(f"  Generated: {report['timestamp']}")
        print("═" * 70)

        print("\n[1] STRATEGIC MILESTONES (ACTIVE RELEASE WAVES)")
        for m in report["milestones"]:
            due = f"Due: {m['due_date']}" if m.get("due_date") else "No deadline"
            print(f"  • #{m['iid']}: \"{m['title']}\" [{due}]")

        print("\n[2] REAL-TIME WORKFLOW & FLOW METRICS")
        print(f"  • Total Issues: {inv['total_issues']} (Open: {inv['open_issues']}, Closed: {inv['closed_issues']})")
        print(f"  • Active WIP (In-Progress + Review + Verification): {fl['wip_active']} issues")
        print(f"    ├── Todo / Backlog:        {fl['status_breakdown']['todo']}")
        print(f"    ├── In Progress:           {fl['status_breakdown']['in_progress']}")
        print(f"    ├── Review:                {fl['status_breakdown']['review']}")
        print(f"    ├── Verification:          {fl['status_breakdown']['verification']}")
        print(f"    └── Completed (Closed):    {inv['closed_issues']}")
        print(f"  • Median Lead Time:          {fl['median_lead_time_hours']} hours")
        print(f"  • Weekly Throughput (7d):    {fl['throughput_7d']} issues closed")

        print("\n[3] COMMAND & PRIORITY TRIAGE (OPEN ISSUES)")
        print(f"  • P0 (Critical Release Blockers): {pr['P0']}")
        print(f"  • P1 (High Sprint Commitments):   {pr['P1']}")
        print(f"  • P2 (Medium Planned Backlog):    {pr['P2']}")
        print(f"  • P3 (Low Nice-to-Have):          {pr['P3']}")

        print("\n[4] ARCHITECTURAL DOMAIN DISTRIBUTION (TOP SCOPES)")
        for scope, count in report["top_scopes"]:
            bar = "█" * (count // 10 + 1)
            print(f"  • scope/{scope:<16} {count:>3} {bar}")

        print("\n[5] DOCTRINE TRACEABILITY & METADATA COVERAGE")
        print(f"  • Milestone Coverage: {tr['milestone_coverage_pct']}% (Target: 100%)")
        print(f"  • Assignee Coverage:  {tr['assignee_coverage_pct']}% (Target: 100%)")
        print(f"  • Priority Coverage:  {tr['priority_coverage_pct']}% (Target: 100%)")
        print("═" * 70 + "\n")


# --- Main CLI Router ---

def main():
    parser = argparse.ArgumentParser(description="Prismatic GitLab Project Management Reconciler & Control Plane")
    parser.add_argument("--project", help="GitLab project path (default: auto-detected)")
    parser.add_argument("--config-dir", default="config/gitlab/project-management", help="Path to PM config dir")
    parser.add_argument("--check", action="store_true", help="Check mode: exit 1 if drift detected, 0 if clean")
    parser.add_argument("--plan", action="store_true", help="Plan mode: show intended mutations without writing")
    parser.add_argument("--apply", action="store_true", help="Apply mode: execute mutations idempotently")
    parser.add_argument("--status", action="store_true", help="Status mode: print project management dashboard")
    parser.add_argument("--metrics", action="store_true", help="Metrics mode: calculate and display flow metrics")
    parser.add_argument("--json", action="store_true", help="Emit raw JSON output for CI / automation")

    args = parser.parse_args()

    # Locate repo root
    repo_root = Path(__file__).resolve().parent.parent
    config_path = repo_root / args.config_dir

    client = GitLabClient(project_path=args.project)
    try:
        client.bootstrap()
    except Exception as e:
        print(f"[-] Error initializing GitLab client: {e}", file=sys.stderr)
        sys.exit(1)

    reconciler = PMReconciler(client, config_path)
    analytics = PMAnalytics(client)

    if args.status or args.metrics:
        report = analytics.collect_status()
        if args.json:
            print(json.dumps(report, indent=2))
        else:
            analytics.print_dashboard(report)
        return

    # Default flow: audit & plan
    remote_state = reconciler.audit_remote_state()
    plan = reconciler.generate_plan(remote_state)

    total_mutations = (
        len(plan["labels_to_create"]) +
        len(plan["labels_to_update"]) +
        len(plan["boards_to_create"]) +
        len(plan["boards_to_update"]) +
        len(plan["boards_to_delete"]) +
        len(plan["lists_to_create"]) +
        len(plan["lists_to_delete"])
    )

    if args.check:
        if total_mutations > 0:
            print(f"[!] DRIFT DETECTED: {total_mutations} mutations required to achieve desired state.")
            sys.exit(1)
        else:
            print("[✓] CLEAN: GitLab state matches configuration perfectly (0 drift).")
            sys.exit(0)

    if args.plan or not args.apply:
        print("\n========================================================")
        print(f"PROJECT MANAGEMENT RECONCILIATION PLAN ({total_mutations} MUTATIONS)")
        print("========================================================")
        print(f"Labels to Create: {len(plan['labels_to_create'])}")
        for l in plan["labels_to_create"]:
            print(f"  [+] Create label '{l['name']}' ({l['color']}) - {l['description']}")

        print(f"Labels to Update: {len(plan['labels_to_update'])}")
        for l in plan["labels_to_update"]:
            print(f"  [~] Update label '{l['name']}' -> color {l['color']}")

        print(f"Boards to Delete (Legacy Mismatched): {len(plan['boards_to_delete'])}")
        for b in plan["boards_to_delete"]:
            print(f"  [-] Delete board '{b['name']}' (ID: {b['id']})")

        print(f"Boards to Create (Canonical): {len(plan['boards_to_create'])}")
        for b in plan["boards_to_create"]:
            print(f"  [+] Create board '{b['name']}' with {len(b['desired_lists'])} lists")

        print(f"Lists to Create on Existing Boards: {len(plan['lists_to_create'])}")
        for l in plan["lists_to_create"]:
            print(f"  [+] Add list to board '{l['board_name']}': {l['spec']}")

        print(f"Lists to Delete from Existing Boards: {len(plan['lists_to_delete'])}")
        for l in plan["lists_to_delete"]:
            print(f"  [-] Remove list from board '{l['board_name']}': {l['signature']}")

        if not args.apply:
            print("\nRun with `--apply` to execute these changes.")
            return

    if args.apply:
        reconciler.apply_plan(plan, remote_state)

        # Verification step: re-audit and prove 0 drift
        print("\n[*] Re-verifying remote state post-application...")
        new_remote_state = reconciler.audit_remote_state()
        new_plan = reconciler.generate_plan(new_remote_state)
        remaining = (
            len(new_plan["labels_to_create"]) +
            len(new_plan["labels_to_update"]) +
            len(new_plan["boards_to_create"]) +
            len(new_plan["boards_to_update"]) +
            len(new_plan["boards_to_delete"]) +
            len(new_plan["lists_to_create"]) +
            len(new_plan["lists_to_delete"])
        )

        if remaining == 0:
            print("[✓] IDEMPOTENCY VERIFIED: Post-apply drift is 0. System is fully converged!")
        else:
            print(f"[!] Warning: {remaining} mutations still reported in second pass.", file=sys.stderr)


if __name__ == "__main__":
    main()
