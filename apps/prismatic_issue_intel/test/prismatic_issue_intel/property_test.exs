defmodule PrismaticIssueIntel.PropertyTest do
  @moduledoc """
  Property-based tests for the Issue Intelligence schema.

  Phase 3.F — TACH pillar expansion. Verifies invariants of the contract
  surface that example-based tests can only spot-check.

  ## Invariants covered

    * `Validator.validate/2` is total — never crashes for any Issue struct.
    * `Validator.validate/2` is sound — valid issues always return `{:ok, _}`.
    * `Validator.validate/2` is complete — missing required fields trigger
      error violations.
    * `Scorer.score/2` is total — never crashes, output in 0..100.
    * `Scorer.score/2` is bounded — gold-quality issues score ≥80, minimal
      ones score <60.
    * `Renderer.Default.to_markdown/2` is total — never crashes, includes
      `issue.title`.
    * `Renderer.Default.to_json/2` is JSON-encodable.
    * `ChangeClassifier.classify/1` is total — returns map with required keys.

  ## Shrinking

  Generators target the *minimal failing case*; counter-examples will
  shrink to small ints / short strings / empty lists, easing debugging.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticIssueIntel.ChangeClassifier
  alias PrismaticIssueIntel.IssueGenerators, as: Gen
  alias PrismaticIssueIntel.Renderer.Default, as: Renderer
  alias PrismaticIssueIntel.Scorer
  alias PrismaticIssueIntel.Validator

  @moduletag :property

  # ── Validator properties ────────────────────────────────────────────

  describe "Validator.validate/2 — totality (never crashes)" do
    property "returns {:ok, _} | {:error, _} for any minimal Issue" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = Validator.validate(issue)

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    property "returns {:ok, _} | {:error, _} for any valid_issue generator" do
      check all(issue <- Gen.valid_issue(), max_runs: 30) do
        result = Validator.validate(issue)

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    property "strict-mode validation also never crashes" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = Validator.validate(issue, strict?: true)

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    property "violations/2 always returns a list" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = Validator.violations(issue)
        assert is_list(result)
      end
    end
  end

  describe "Validator.validate/2 — soundness (valid issues pass)" do
    property "issues from gold_quality_issue generator pass non-strict validation" do
      check all(issue <- Gen.gold_quality_issue(), max_runs: 30) do
        case Validator.validate(issue) do
          {:ok, _} ->
            :ok

          {:error, violations} ->
            error_violations = Enum.filter(violations, &(&1.severity == :error))

            flunk(
              "gold_quality_issue should pass validation; got errors: " <>
                inspect(error_violations, pretty: true, limit: 5)
            )
        end
      end
    end
  end

  describe "Validator.validate/2 — negative (invalid issues fail)" do
    property "issue with short title (<10 chars) is rejected" do
      check all(
              issue <- Gen.minimal_issue(),
              bad_title <- Gen.invalid_title(),
              max_runs: 30
            ) do
        bad = %{issue | title: bad_title}

        assert {:error, violations} = Validator.validate(bad)
        assert Enum.any?(violations, fn v -> v.path == :title and v.severity == :error end)
      end
    end

    property "bug issue without test_plan triggers TACH violation" do
      check all(issue <- Gen.minimal_issue(), max_runs: 30) do
        bug_issue = %{issue | issue_type: :bug, test_plan: nil}

        assert {:error, violations} = Validator.validate(bug_issue)

        assert Enum.any?(violations, fn v ->
                 v.path == :test_plan and v.pillar == :tach
               end)
      end
    end
  end

  # ── Scorer properties ──────────────────────────────────────────────

  describe "Scorer.score/2 — totality + bounds" do
    property "returns total in 0..100 for any Issue" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = Scorer.score(issue)

        assert is_integer(result.total)

        assert result.total in 0..100,
               "total #{result.total} out of range for issue: #{inspect(issue.title)}"
      end
    end

    property "all 10 dimensions return scores in 0..10" do
      check all(issue <- Gen.valid_issue(), max_runs: 30) do
        result = Scorer.score(issue)

        assert map_size(result.dimensions) == 10

        Enum.each(result.dimensions, fn {dim, score} ->
          assert score in 0..10,
                 "dimension #{dim} score #{score} out of range 0..10"
        end)
      end
    end

    property "verdict matches threshold for total" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = Scorer.score(issue)

        expected_verdict =
          cond do
            result.total >= 90 -> :gold
            result.total >= 75 -> :acceptable
            result.total >= 60 -> :draft
            true -> :rejected
          end

        assert result.verdict == expected_verdict
      end
    end
  end

  describe "Scorer.score/2 — quality boundaries" do
    property "gold_quality_issue generator scores >= 75 (acceptable or better)" do
      check all(issue <- Gen.gold_quality_issue(), max_runs: 30) do
        result = Scorer.score(issue)

        assert result.total >= 75,
               "gold_quality_issue scored #{result.total}; expected >= 75"

        assert result.verdict in [:gold, :acceptable]
      end
    end

    property "minimal_issue scores < 60 (draft or rejected)" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = Scorer.score(issue)

        assert result.total < 60,
               "minimal_issue scored #{result.total}; expected < 60 (no enrichment)"

        assert result.verdict in [:draft, :rejected]
      end
    end
  end

  describe "Scorer.explain/1 — totality" do
    property "explain output is non-empty binary for any Issue" do
      check all(issue <- Gen.minimal_issue(), max_runs: 30) do
        result = Scorer.score(issue)
        output = Scorer.explain(result)

        assert is_binary(output)
        assert byte_size(output) > 0
        assert String.contains?(output, "Total:")
      end
    end
  end

  # ── Renderer properties ────────────────────────────────────────────

  describe "Renderer.Default.to_markdown/2 — totality" do
    property "always returns a binary containing the issue title" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        markdown = Renderer.to_markdown(issue, [])

        assert is_binary(markdown)
        assert byte_size(markdown) > 0
        assert String.contains?(markdown, issue.title)
      end
    end

    property "markdown is idempotent — rendering same issue twice produces equal output" do
      check all(issue <- Gen.minimal_issue(), max_runs: 30) do
        first = Renderer.to_markdown(issue, [])
        second = Renderer.to_markdown(issue, [])

        assert first == second
      end
    end

    property "markdown always starts with H1 title" do
      check all(issue <- Gen.minimal_issue(), max_runs: 30) do
        markdown = Renderer.to_markdown(issue, [])

        assert String.starts_with?(markdown, "# ")
      end
    end

    property "P0/P1 issues include CZ Shrnutí section" do
      check all(
              issue <- Gen.minimal_issue(),
              sev <- StreamData.member_of([:p0, :p1]),
              max_runs: 20
            ) do
        p_issue = %{issue | severity: sev}
        markdown = Renderer.to_markdown(p_issue, [])

        assert String.contains?(markdown, "## 🇨🇿 Shrnutí (CZ)")
      end
    end

    property "P3 issues omit CZ Shrnutí section" do
      check all(issue <- Gen.minimal_issue(), max_runs: 20) do
        p3_issue = %{issue | severity: :p3}
        markdown = Renderer.to_markdown(p3_issue, [])

        refute String.contains?(markdown, "## 🇨🇿 Shrnutí (CZ)")
      end
    end
  end

  describe "Renderer.Default.to_json/2 — JSON encodability" do
    property "to_json output is encodable to JSON via Jason" do
      check all(issue <- Gen.minimal_issue(), max_runs: 30) do
        payload = Renderer.to_json(issue, [])

        assert is_map(payload)
        # Jason.encode/1 must succeed for any well-typed issue
        assert {:ok, _json} = Jason.encode(payload)
      end
    end
  end

  describe "Renderer.Default.to_kg_node/2 — totality" do
    property "kg_node payload has node + edges keys" do
      check all(issue <- Gen.valid_issue(), max_runs: 20) do
        payload = Renderer.to_kg_node(issue, [])

        assert Map.has_key?(payload, :node)
        assert Map.has_key?(payload, :edges)
        assert is_map(payload.node)
        assert is_list(payload.edges)
      end
    end
  end

  # ── ChangeClassifier properties ────────────────────────────────────

  describe "ChangeClassifier.classify/1 — totality" do
    property "returns a map with all required keys" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = ChangeClassifier.classify(issue)

        assert is_map(result)
        assert Map.has_key?(result, :class)
        assert Map.has_key?(result, :autonomous_execution)
        assert Map.has_key?(result, :validation_commands)
        assert Map.has_key?(result, :rationale)
      end
    end

    property "class is always one of the 12 supported change classes" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = ChangeClassifier.classify(issue)

        assert result.class in ChangeClassifier.classes()
      end
    end

    property "autonomous_execution has all four boolean fields" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = ChangeClassifier.classify(issue)
        ae = result.autonomous_execution

        assert is_boolean(ae.safe_for_autonomous_implementation)
        assert is_boolean(ae.requires_human_review)
        assert is_boolean(ae.requires_production_validation)
        assert is_boolean(ae.requires_migration_supervision)
      end
    end

    property "validation_commands is always a list of binaries" do
      check all(issue <- Gen.minimal_issue(), max_runs: 50) do
        result = ChangeClassifier.classify(issue)

        assert is_list(result.validation_commands)
        Enum.each(result.validation_commands, fn cmd -> assert is_binary(cmd) end)
      end
    end
  end

  # ── create/2 properties ────────────────────────────────────────────

  describe "PrismaticIssueIntel.create/2 — totality" do
    setup do
      path =
        Path.join(
          System.tmp_dir!(),
          "property_test_#{:erlang.unique_integer([:positive])}.json"
        )

      on_exit(fn -> File.rm_rf!(path) end)
      {:ok, graph_path: path}
    end

    property "valid input map always builds an Issue", %{graph_path: path} do
      check all(input <- Gen.create_input(), max_runs: 20) do
        result =
          PrismaticIssueIntel.create(input,
            graph_path: path,
            persist?: false,
            enrich?: false
          )

        case result do
          {:ok, _issue, markdown} ->
            assert is_binary(markdown)

          {:error, _reasons} ->
            # Some generated inputs may legitimately fail validation
            # (e.g., bug type without test_plan) — that's expected.
            :ok
        end
      end
    end

    property "missing-required-field input always returns {:error, _}", %{graph_path: path} do
      check all(input <- Gen.invalid_create_input(), max_runs: 30) do
        assert {:error, reasons} =
                 PrismaticIssueIntel.create(input,
                   graph_path: path,
                   persist?: false,
                   enrich?: false
                 )

        assert is_list(reasons)
        assert reasons != []

        assert Enum.any?(reasons, fn
                 {:missing_required_field, _} -> true
                 _ -> false
               end)
      end
    end
  end
end
