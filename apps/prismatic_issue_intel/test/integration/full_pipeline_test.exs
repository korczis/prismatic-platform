defmodule PrismaticIssueIntel.Integration.FullPipelineTest do
  @moduledoc """
  End-to-end integration test exercising the full Issue Intelligence
  pipeline against a real source file in the platform.

  Pipeline under test:

      SourceGraph.from_files([path])
        |> BlastRadiusAnalyzer.analyze(modules, source_graph: graph)
        |> PrismaticIssueIntel.create/2

  Verifies:

    * `SourceGraph` returns a valid graph structure with the target
      module present.
    * `BlastRadiusAnalyzer` produces a populated `BlastRadius` struct.
    * `PrismaticIssueIntel.create/2` auto-fills the four hooks
      (`blast_radius`, `runtime_state`, `coordination`,
      `change_class_hints`) when those fields are nil in the input.
    * Final `Issue` scores ≥60 (decent quality after enrichment).
    * `Renderer.Default.to_markdown/2` returns markdown containing
      the title and blast-radius information.

  Target file: `apps/prismatic_api/lib/prismatic_api/security/api_auth_plug.ex`
  (a real production-path security module). If the file does not exist
  in this worktree, the test falls back to scanning `apps/*/lib/` for
  a suitable substitute.

  Phase 3.F integration test — final phase deliverable.
  """

  use ExUnit.Case, async: false

  alias PrismaticIssueIntel.BlastRadiusAnalyzer
  alias PrismaticIssueIntel.Issue
  alias PrismaticIssueIntel.Issue.BlastRadius
  alias PrismaticIssueIntel.Issue.Recovery
  alias PrismaticIssueIntel.Scorer
  alias PrismaticIssueIntel.SourceGraph

  @moduletag :integration

  @primary_target "apps/prismatic_api/lib/prismatic_api/security/api_auth_plug.ex"

  setup do
    graph_path =
      Path.join(
        System.tmp_dir!(),
        "integration_pipeline_#{:erlang.unique_integer([:positive])}.json"
      )

    on_exit(fn -> File.rm_rf!(graph_path) end)

    target = resolve_target_file()

    {:ok, graph_path: graph_path, target_file: target}
  end

  describe "full pipeline (SourceGraph → BlastRadiusAnalyzer → create/2)" do
    test "SourceGraph parses real production module", %{target_file: file} do
      repo_root = repo_root()
      abs_path = Path.join(repo_root, file)

      assert File.exists?(abs_path),
             "expected target file to exist under repo root: #{abs_path}"

      assert {:ok, graph} = SourceGraph.from_files([abs_path])
      assert is_map(graph)
      assert Map.has_key?(graph, :modules)
      assert Map.has_key?(graph, :skipped)

      assert SourceGraph.module_count(graph) >= 1,
             "expected at least one module in graph; got #{SourceGraph.module_count(graph)}"
    end

    test "BlastRadiusAnalyzer produces BlastRadius from real module", %{target_file: file} do
      module_name = derive_module_name_for(file)

      affected = [
        %{module: module_name, file: file <> ":1", confidence: :high}
      ]

      blast = BlastRadiusAnalyzer.analyze(affected, default_severity: :p1)

      assert %BlastRadius{} = blast
      assert is_list(blast.potentially_affected_systems)
      assert blast.potentially_affected_systems != []
      assert is_binary(blast.worst_case_scenario)

      assert byte_size(blast.worst_case_scenario) >= 40,
             "worst_case_scenario must be ≥40 chars (BlastRadius.validate/1); got #{byte_size(blast.worst_case_scenario)}"

      assert blast.transitive_module_count >= 1
    end

    test "create/2 auto-fills all four hooks from minimal input", %{
      graph_path: graph_path,
      target_file: file
    } do
      module_name = derive_module_name_for(file)

      input = %{
        title: "Integration test — auto-fill pipeline coverage",
        severity: :p2,
        issue_type: :bug,
        description: %{
          what: "Validating the full pipeline produces enrichment hooks on a real module.",
          why: "End-to-end integration coverage protects against regression in auto-fill chain.",
          current_behavior:
            "Pipeline must yield blast_radius + runtime_state + coordination + change_class_hints."
        },
        affected_modules: [
          %{module: module_name, file: file <> ":42", confidence: :high}
        ],
        test_plan: %{
          tests_to_add: ["apps/prismatic_issue_intel/test/integration/full_pipeline_test.exs"],
          regression_guarantee:
            "This very test fails if any auto-fill hook stops populating the corresponding Issue field."
        }
      }

      assert {:ok, %Issue{} = issue, markdown} =
               PrismaticIssueIntel.create(input,
                 graph_path: graph_path,
                 enrich?: false,
                 persist?: false
               )

      # Hook 1: BlastRadius auto-fill (severity p2 + affected_modules)
      assert %BlastRadius{} = issue.blast_radius,
             "blast_radius hook must auto-fill when affected_modules present"

      assert is_list(issue.blast_radius.potentially_affected_systems)

      # Hook 2: RuntimeState auto-fill (severity in [:p0, :p1, :p2])
      assert issue.runtime_state != nil,
             "runtime_state hook must auto-fill for severity p2 with affected_modules"

      # Hook 3: Coordination auto-fill (affected_modules present)
      assert issue.coordination != nil,
             "coordination hook must auto-fill when affected_modules present"

      # Hook 4: ChangeClassifier auto-fill (autonomous_execution + validation_commands)
      assert issue.autonomous_execution != nil,
             "autonomous_execution hook must auto-fill from ChangeClassifier"

      assert is_list(issue.validation_commands)
      assert issue.validation_commands != []

      # Output sanity
      assert is_binary(markdown)
      assert String.contains?(markdown, issue.title)
    end

    test "Issue scores >= 60 after auto-fill enrichment", %{
      graph_path: graph_path,
      target_file: file
    } do
      module_name = derive_module_name_for(file)

      input = %{
        title: "Integration test — quality threshold via enrichment",
        severity: :p1,
        issue_type: :bug,
        description: %{
          what:
            "Verifying the full pipeline yields a high enough score to pass the IINTEL advisory threshold.",
          why:
            "Issue Intelligence schema scoring is the contract surface for AI agents consuming issues.",
          current_behavior:
            "After auto-fill, the issue must reach the :draft threshold (>=60) at minimum."
        },
        affected_modules: [
          %{module: module_name, file: file <> ":42", confidence: :high},
          %{module: module_name <> "Helper", file: file <> ":100", confidence: :medium}
        ],
        test_plan: %{
          tests_to_add: [
            "apps/prismatic_issue_intel/test/integration/full_pipeline_test.exs",
            "apps/prismatic_issue_intel/test/prismatic_issue_intel/property_test.exs"
          ],
          regression_guarantee:
            "Integration test asserts score >= 60 — regression in any scorer dimension is caught here."
        },
        linked_artifacts: [
          %{
            type: :adr,
            id: "045-issue-intelligence-schema",
            relevance: 0.95,
            relation: :references
          },
          %{type: :doc, id: "iintel-policy", relevance: 0.9, relation: :references},
          %{type: :test, id: "full_pipeline_test.exs", relevance: 1.0, relation: :fixes}
        ],
        explicit_non_goals: ["Not refactoring the api_auth_plug itself"],
        recovery_playbook: %Recovery{
          failure_mode:
            "Pipeline regression — auto-fill chain breaks and issues degrade below score 60.",
          revert_steps: [
            "git revert <fix_commit>",
            "mix test apps/prismatic_issue_intel",
            "mix issue_intel.create --dry-run --score-only"
          ],
          verification_commands: [
            "mix test apps/prismatic_issue_intel/test/integration/",
            "mix compile --warnings-as-errors"
          ],
          estimated_recovery_minutes: 10,
          requires_manual_intervention: false
        }
      }

      assert {:ok, %Issue{} = issue, _markdown} =
               PrismaticIssueIntel.create(input,
                 graph_path: graph_path,
                 enrich?: false,
                 persist?: false
               )

      score = Scorer.score(issue)

      assert score.total >= 60,
             "expected enriched issue to score >= 60 (draft+); got #{score.total} (#{score.verdict}). " <>
               "Dimensions: #{inspect(score.dimensions, pretty: true)}"

      assert score.verdict in [:gold, :acceptable, :draft]
    end

    test "rendered markdown contains title and blast-radius section", %{
      graph_path: graph_path,
      target_file: file
    } do
      module_name = derive_module_name_for(file)
      title = "Integration test — full markdown render"

      input = %{
        title: title,
        severity: :p1,
        issue_type: :bug,
        description: %{
          what: "End-to-end rendered markdown must include the auto-filled blast radius section.",
          why: "Markdown is the surface AI agents and humans consume from GitLab/GitHub.",
          current_behavior: "Pipeline must render a non-empty Blast Radius Assessment section."
        },
        affected_modules: [
          %{module: module_name, file: file <> ":42", confidence: :high}
        ],
        test_plan: %{
          tests_to_add: ["apps/prismatic_issue_intel/test/integration/full_pipeline_test.exs"],
          regression_guarantee:
            "Renderer regression — Blast Radius section missing — caught by this assertion."
        },
        linked_artifacts: [
          %{type: :adr, id: "045-iintel", relevance: 0.9, relation: :references}
        ]
      }

      assert {:ok, %Issue{}, markdown} =
               PrismaticIssueIntel.create(input,
                 graph_path: graph_path,
                 enrich?: false,
                 persist?: false
               )

      # Title heading
      assert String.contains?(markdown, "# " <> title)

      # Blast Radius section (auto-filled by hook 1)
      assert String.contains?(markdown, "## Blast Radius Assessment"),
             "rendered markdown must include Blast Radius section (auto-fill)"

      # Runtime State section (auto-filled by hook 2 for p1)
      assert String.contains?(markdown, "## Runtime State Matrix"),
             "rendered markdown must include Runtime State section (auto-fill for p1)"

      # English-only: no Czech summary section is rendered at any severity.
      refute String.contains?(markdown, "Shrnutí"),
             "rendered markdown must not include a Czech summary section"
    end
  end

  # ── Helpers ─────────────────────────────────────────────────────────

  defp repo_root do
    case System.cmd("git", ["rev-parse", "--show-toplevel"], stderr_to_stdout: true) do
      {path, 0} -> path |> String.trim()
      _ -> File.cwd!()
    end
  end

  defp resolve_target_file do
    root = repo_root()
    primary = Path.join(root, @primary_target)

    if File.exists?(primary) do
      @primary_target
    else
      # Fallback: pick the first existing .ex file under apps/*/lib/
      pattern = Path.join(root, "apps/*/lib/**/*.ex")

      case Path.wildcard(pattern) do
        [first | _] ->
          first
          |> Path.relative_to(root)

        [] ->
          flunk("no suitable real .ex file under apps/*/lib/")
      end
    end
  end

  defp derive_module_name_for(file) do
    # Convert apps/prismatic_api/lib/prismatic_api/security/api_auth_plug.ex
    # to PrismaticApi.Security.ApiAuthPlug (heuristic; accurate enough for
    # blast-radius prefix inference).
    file
    |> String.replace_prefix("apps/", "")
    |> String.replace_suffix(".ex", "")
    |> String.split("/")
    |> Enum.drop(2)
    |> Enum.map(&camelize/1)
    |> Enum.join(".")
  end

  defp camelize(segment) do
    segment
    |> String.split("_")
    |> Enum.map_join("", &String.capitalize/1)
  end
end
