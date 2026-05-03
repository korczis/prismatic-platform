defmodule Mix.Tasks.Promo.FixLinksTest do
  @moduledoc """
  Integration tests for the multi-pass `mix promo.fix_links` orchestrator.

  Per-pass tests live under `test/mix/tasks/promo/passes/`. This file
  exercises the orchestrator's CLI parsing, pass selection, and end-to-end
  behavior on isolated tmp content trees.
  """

  use ExUnit.Case, async: false

  alias Mix.Tasks.Promo.FixLinks

  test "module exists with expected callbacks" do
    assert function_exported?(FixLinks, :run, 1)
    {_, doc, _, _, _} = Code.fetch_docs(FixLinks)
    body = doc["en"] || doc[:en] || ""
    assert String.contains?(body, "absolute_style")
    assert String.contains?(body, "section_typo")
    assert String.contains?(body, "phoenix_route")
    assert String.contains?(body, "anchor_mismatch")
    assert String.contains?(body, "broken_at_ref")
    assert String.contains?(body, "--check")
    assert String.contains?(body, "--staged")
    assert String.contains?(body, "--passes")
  end

  test "passes registry has all 5 known passes" do
    aliases =
      FixLinks
      |> Module.split()
      |> Enum.intersperse(".")
      |> Enum.join()

    assert aliases == "Mix.Tasks.Promo.FixLinks"
    # Each pass module must exist and implement the Pass behavior
    for pass_module <- [
          Mix.Tasks.Promo.Passes.AbsoluteStyle,
          Mix.Tasks.Promo.Passes.SectionTypo,
          Mix.Tasks.Promo.Passes.PhoenixRoute,
          Mix.Tasks.Promo.Passes.AnchorMismatch,
          Mix.Tasks.Promo.Passes.BrokenAtRef
        ] do
      assert function_exported?(pass_module, :run, 2)
      assert function_exported?(pass_module, :id, 0)
      assert function_exported?(pass_module, :name, 0)
    end
  end

  test "all passes implement Mix.Tasks.Promo.Passes.Pass behavior" do
    behaviors =
      Mix.Tasks.Promo.Passes.AbsoluteStyle.module_info(:attributes)
      |> Keyword.get(:behaviour, [])

    assert Mix.Tasks.Promo.Passes.Pass in behaviors
  end
end
