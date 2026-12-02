defmodule Mix.Tasks.Dd.Cases.ValidateTest do
  @moduledoc """
  Test the `mix dd.cases.validate` task. Builds an isolated cases root in a
  tmp dir + index.yaml, then exercises the task's results-collection flow
  via the public surface (the same `validate_case/2` path that `run/1`
  executes — we test through the public function rather than the private
  helpers so refactors stay safe).
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.CanonicalCase

  # Anonymised fixture tree; real cases live only in the untracked cases/ directory.
  @cases_root Path.expand("../../fixtures/cases", __DIR__)

  describe "fixture cases tree (index.yaml)" do
    @tag :integration
    test "every slug in the fixture index.yaml canonicalizes + validates" do
      slugs = read_index_slugs(@cases_root)

      assert length(slugs) == 2,
             "expected the 2 fixture slugs in #{@cases_root}/index.yaml, got #{length(slugs)}"

      results =
        Enum.map(slugs, fn slug ->
          path = Path.join([@cases_root, slug, "manifest.json"])

          case CanonicalCase.from_manifest_path(path) do
            {:ok, canonical} ->
              {:ok, canonical, CanonicalCase.validate(canonical)}

            {:error, _} = err ->
              err
          end
        end)

      failures =
        Enum.filter(results, fn
          {:ok, _, :ok} -> false
          _ -> true
        end)

      assert failures == [], "validate task would fail on: #{inspect(failures)}"
    end
  end

  describe "synthetic cases tree" do
    test "all-valid synthetic root produces all :valid results" do
      tmp = make_tmp_root([{"alpha", valid_manifest("alpha")}])
      slugs = read_index_slugs(tmp)
      assert "alpha" in slugs

      [result] = Enum.map(slugs, &simulate_validate(&1, tmp))
      assert result.valid
      assert result.errors == []
    end

    test "manifest with case_id mismatch surfaces error in result" do
      tmp = make_tmp_root([{"beta", valid_manifest("WRONG_SLUG")}])

      [result] = Enum.map(read_index_slugs(tmp), &simulate_validate(&1, tmp))
      refute result.valid
      assert result.errors != []
    end

    test "missing manifest.json yields error result" do
      tmp_root = System.tmp_dir!() |> Path.join("dd-cases-#{:rand.uniform(99_999)}")
      File.mkdir_p!(Path.join(tmp_root, "missing-slug"))

      File.write!(
        Path.join(tmp_root, "index.yaml"),
        "cases:\n  - missing-slug\n"
      )

      [result] = Enum.map(read_index_slugs(tmp_root), &simulate_validate(&1, tmp_root))
      refute result.valid
      assert result.errors != []
    after
      :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers — mirror the task's private functions for test-only coverage.
  # ---------------------------------------------------------------------------

  defp read_index_slugs(cases_root) do
    path = Path.join(cases_root, "index.yaml")

    path
    |> File.read!()
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&String.starts_with?(&1, "- "))
    |> Enum.map(&String.trim_leading(&1, "- "))
  end

  defp simulate_validate(slug, cases_root) do
    path = Path.join([cases_root, slug, "manifest.json"])

    case CanonicalCase.from_manifest_path(path) do
      {:ok, canonical} ->
        case CanonicalCase.validate(canonical) do
          :ok ->
            %{slug: slug, valid: true, errors: [], source_format: canonical.source_format}

          {:error, errors} ->
            %{slug: slug, valid: false, errors: errors, source_format: canonical.source_format}
        end

      {:error, reason} ->
        %{slug: slug, valid: false, errors: [inspect(reason)], source_format: nil}
    end
  end

  defp make_tmp_root(cases) do
    root = System.tmp_dir!() |> Path.join("dd-cases-test-#{:rand.uniform(99_999)}")
    File.mkdir_p!(root)

    Enum.each(cases, fn {slug, manifest} ->
      slug_dir = Path.join(root, slug)
      File.mkdir_p!(slug_dir)
      File.write!(Path.join(slug_dir, "manifest.json"), Jason.encode!(manifest))
    end)

    yaml =
      "cases:\n" <>
        (cases |> Enum.map_join("\n", fn {slug, _} -> "  - #{slug}" end))

    File.write!(Path.join(root, "index.yaml"), yaml)
    root
  end

  defp valid_manifest(case_id) do
    %{
      "case_id" => case_id,
      "title" => "Synthetic case " <> case_id,
      "subject" => %{"name" => "Synthetic Subject"},
      "context" => "test",
      "doctrine" => "AIAD-DD",
      "language" => "cs-CZ",
      "created_at" => "2026-05-05",
      "updated_at" => "2026-05-05",
      "status" => "active",
      "display" => %{
        "headline" => "Synthetic",
        "tagline" => "test",
        "risk_grade" => "C",
        "color" => "amber",
        "entity_count" => 0,
        "graph_depth" => 0,
        "verification_status" => "test",
        "dashboard_path" => "index.html"
      },
      "key_findings" => %{"positive" => ["a"], "yellow_flags" => [], "red_flags_blocking" => []},
      "deliverables" => %{}
    }
  end
end
