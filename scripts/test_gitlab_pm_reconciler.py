#!/usr/bin/env python3
"""
Unit and Integration Tests for Prismatic GitLab PM Reconciler
============================================================
Doctrine: TACH · ZERO · NMND · SEAL
Version: 1.0.0
Author: ARCHER SUPREME (COSMIC CLEARANCE)
"""

import json
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

from gitlab_pm_reconciler import GitLabClient, PMAnalytics, PMReconciler, parse_simple_yaml


class TestSimpleYAMLParser(unittest.TestCase):
    def test_scalar_parsing(self):
        yaml_text = """
        key_str: "hello world"
        key_int: 42
        key_float: 3.14
        key_bool: true
        key_null: null
        """
        res = parse_simple_yaml(yaml_text)
        self.assertEqual(res["key_str"], "hello world")
        self.assertEqual(res["key_int"], 42)
        self.assertEqual(res["key_float"], 3.14)
        self.assertTrue(res["key_bool"])
        self.assertIsNone(res["key_null"])

    def test_nested_dicts_and_lists(self):
        yaml_text = """
        schema_version: "1.0.0"
        boards:
          - key: flow
            name: "01 · Flow"
            lists:
              - type: label
                label: "status/todo"
              - type: label
                label: "status/in-progress"
          - key: priorities
            name: "02 · Priorities"
            lists:
              - type: label
                label: "priority/P0"
        """
        res = parse_simple_yaml(yaml_text)
        self.assertEqual(res["schema_version"], "1.0.0")
        self.assertEqual(len(res["boards"]), 2)
        self.assertEqual(res["boards"][0]["key"], "flow")
        self.assertEqual(len(res["boards"][0]["lists"]), 2)
        self.assertEqual(res["boards"][0]["lists"][0]["label"], "status/todo")
        self.assertEqual(res["boards"][1]["key"], "priorities")


class TestPMReconcilerPlan(unittest.TestCase):
    def setUp(self):
        self.client_mock = MagicMock()
        self.client_mock.project_path = "korczis/prismatic-platform"
        self.client_mock.project_id = 74495585
        self.client_mock.tier = "free"
        self.client_mock.project_api_path = "projects/74495585"

        self.repo_root = Path(__file__).resolve().parent.parent
        self.config_dir = self.repo_root / "config/gitlab/project-management"
        self.reconciler = PMReconciler(self.client_mock, self.config_dir)

    def test_zero_drift_when_remote_matches(self):
        # Build synthetic remote state matching desired spec
        desired_boards = self.reconciler.boards_spec["boards"]
        remote_boards = []
        board_id_counter = 100
        list_id_counter = 1000

        for b in desired_boards:
            b_obj = {
                "id": board_id_counter,
                "name": b["name"],
                "lists": []
            }
            for dl in b.get("lists", []):
                if dl.get("type") == "label":
                    b_obj["lists"].append({
                        "id": list_id_counter,
                        "label": {"name": dl["label"]}
                    })
                    list_id_counter += 1
            remote_boards.append(b_obj)
            board_id_counter += 1

        remote_labels = []
        for tax in self.reconciler.labels_spec["taxonomies"]:
            for l in tax["labels"]:
                remote_labels.append({
                    "id": 500,
                    "name": l["name"],
                    "color": l.get("color", "#6699cc")
                })

        remote_state = {
            "boards": remote_boards,
            "labels": remote_labels,
            "milestones": []
        }

        plan = self.reconciler.generate_plan(remote_state)
        self.assertEqual(len(plan["labels_to_create"]), 0)
        self.assertEqual(len(plan["labels_to_update"]), 0)
        self.assertEqual(len(plan["boards_to_create"]), 0)
        self.assertEqual(len(plan["boards_to_delete"]), 0)
        self.assertEqual(len(plan["lists_to_create"]), 0)
        self.assertEqual(len(plan["lists_to_delete"]), 0)

    def test_detects_legacy_boards_to_delete(self):
        remote_state = {
            "boards": [
                {"id": 999, "name": "Obsolete Legacy Board", "lists": []}
            ],
            "labels": [],
            "milestones": []
        }
        plan = self.reconciler.generate_plan(remote_state)
        self.assertEqual(len(plan["boards_to_delete"]), 1)
        self.assertEqual(plan["boards_to_delete"][0]["name"], "Obsolete Legacy Board")


class TestPMAnalytics(unittest.TestCase):
    def setUp(self):
        self.client_mock = MagicMock()
        self.client_mock.project_path = "korczis/prismatic-platform"
        self.client_mock.project_id = 74495585
        self.client_mock.tier = "free"
        self.client_mock.project_api_path = "projects/74495585"
        self.analytics = PMAnalytics(self.client_mock)

    def test_status_calculation(self):
        fake_issues = [
            {
                "id": 1,
                "state": "opened",
                "milestone": {"title": "v1.0.0-rc1"},
                "assignee": {"username": "korczis"},
                "labels": ["status/in-progress", "priority/P0", "scope/core", "type/feat"]
            },
            {
                "id": 2,
                "state": "opened",
                "milestone": {"title": "v1.0.0-rc1"},
                "assignee": {"username": "korczis"},
                "labels": ["status/todo", "priority/P1", "scope/web", "type/fix"]
            },
            {
                "id": 3,
                "state": "closed",
                "milestone": {"title": "v1.0.0-rc1"},
                "assignee": {"username": "korczis"},
                "created_at": "2026-08-01T10:00:00Z",
                "closed_at": "2026-08-02T10:00:00Z",
                "labels": ["status/done", "priority/P2", "scope/osint", "type/test"]
            }
        ]
        fake_milestones = [{"iid": 1, "title": "v1.0.0-rc1", "state": "active", "due_date": "2026-09-30"}]
        fake_mrs = [{"iid": 1, "state": "merged"}]

        self.client_mock.api_get_paginated.side_effect = [fake_issues, fake_milestones, fake_mrs]

        report = self.analytics.collect_status()
        self.assertEqual(report["inventory"]["total_issues"], 3)
        self.assertEqual(report["inventory"]["open_issues"], 2)
        self.assertEqual(report["inventory"]["closed_issues"], 1)
        self.assertEqual(report["flow"]["wip_active"], 1)
        self.assertEqual(report["priorities"]["P0"], 1)
        self.assertEqual(report["priorities"]["P1"], 1)
        self.assertEqual(report["traceability"]["milestone_coverage_pct"], 100.0)
        self.assertEqual(report["traceability"]["assignee_coverage_pct"], 100.0)


class TestSubprocessSurface(unittest.TestCase):
    """Adversarial coverage of the former shell-injection surface.

    run_cmd() used shell=True with f-string interpolation of config-supplied
    values; these tests prove the argv contract is closed and stays closed.
    """

    def _client(self):
        return GitLabClient(project_path="group/proj")

    def test_run_cmd_rejects_shell_strings(self):
        c = self._client()
        with self.assertRaises(TypeError):
            c.run_cmd('glab api "projects" -X POST -F "name=x"')

    def test_run_cmd_rejects_non_string_argv_elements(self):
        c = self._client()
        with self.assertRaises(TypeError):
            c.run_cmd(["glab", "api", None])

    @patch("gitlab_pm_reconciler.subprocess.run")
    def test_api_post_passes_adversarial_values_as_single_argv_element(self, mock_run):
        mock_run.return_value = MagicMock(returncode=0, stdout="{}", stderr="")
        c = self._client()
        evil = 'pwn"; touch /tmp/pwned; echo "$(whoami) `id` $HOME'
        c.api_post("projects/1/labels", {"name": evil, "color": "#ffffff"})
        argv = mock_run.call_args[0][0]
        self.assertIsInstance(argv, list)
        self.assertIn(f"name={evil}", argv)  # verbatim, one element, unquoted
        self.assertFalse(mock_run.call_args.kwargs.get("shell", False))

    @patch("gitlab_pm_reconciler.subprocess.run")
    def test_api_put_booleans_lowercase_and_argv(self, mock_run):
        mock_run.return_value = MagicMock(returncode=0, stdout="{}", stderr="")
        c = self._client()
        c.api_put("projects/1/boards/2", {"hide_backlog_list": True})
        argv = mock_run.call_args[0][0]
        self.assertIn("hide_backlog_list=true", argv)
        self.assertFalse(mock_run.call_args.kwargs.get("shell", False))

    @patch("gitlab_pm_reconciler.subprocess.run")
    def test_paginated_concatenated_pages_parse(self, mock_run):
        mock_run.return_value = MagicMock(
            returncode=0, stdout='[{"id": 1}]\n[{"id": 2}]', stderr=""
        )
        items = self._client().api_get_paginated("projects/1/labels")
        self.assertEqual([i["id"] for i in items], [1, 2])

    @patch("gitlab_pm_reconciler.subprocess.run")
    def test_paginated_garbage_raises_instead_of_truncating(self, mock_run):
        mock_run.return_value = MagicMock(
            returncode=0, stdout='[{"id": 1}] NOT-JSON-TAIL', stderr=""
        )
        with self.assertRaises(RuntimeError):
            self._client().api_get_paginated("projects/1/labels")

    @patch("gitlab_pm_reconciler.subprocess.run")
    def test_paginated_api_failure_raises_instead_of_empty(self, mock_run):
        mock_run.return_value = MagicMock(returncode=1, stdout="", stderr="401 Unauthorized")
        with self.assertRaises(RuntimeError):
            self._client().api_get_paginated("projects/1/labels")

    def test_bootstrap_uses_path_lookup_not_hardcoded_id(self):
        c = self._client()
        calls = []

        def fake_api_get(endpoint):
            calls.append(endpoint)
            return {"id": 7, "namespace": {}}

        c.api_get = fake_api_get
        c.bootstrap()
        self.assertEqual(calls[0], "projects/group%2Fproj")
        self.assertFalse(any("74495585" in e for e in calls))
        self.assertEqual(c.project_id, 7)


class TestApplyPlanPartialFailure(unittest.TestCase):
    def test_apply_plan_raises_on_failed_mutation(self):
        client = MagicMock()
        client.project_api_path = "projects/7"
        client.api_post.return_value = (None, "403 Forbidden")
        client.api_get_paginated.return_value = []
        rec = PMReconciler.__new__(PMReconciler)
        rec.client = client
        plan = {
            "labels_to_create": [{"name": "x", "color": "#fff", "description": ""}],
            "labels_to_update": [],
            "boards_to_delete": [],
            "boards_to_create": [],
            "lists_to_delete": [],
            "lists_to_create": [],
        }
        with self.assertRaises(RuntimeError):
            rec.apply_plan(plan, {"milestones": []})


if __name__ == "__main__":
    unittest.main()
