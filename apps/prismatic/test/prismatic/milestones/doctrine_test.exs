defmodule Prismatic.Milestones.DoctrineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.Doctrine
  alias Prismatic.NCLB.Inventory.Pillars

  doctest Doctrine

  test "registry/0 and wired/0 delegate to the live pillar registry" do
    assert Doctrine.registry() == Pillars.declared()
    assert Doctrine.wired() == Pillars.wired()
    assert Enum.all?(Doctrine.wired(), &(&1 in Doctrine.registry()))
  end

  test "universal/0 is derived from mix.exs and is a subset of the registry" do
    universal = Doctrine.universal()
    assert universal != [], "the check.precommit alias could not be parsed from mix.exs"
    assert Enum.all?(universal, &(&1 in Doctrine.registry()))
    assert :zero in universal
  end

  describe "parse/1" do
    test "accepts atom keys and atom values" do
      {decl, unknown} =
        Doctrine.parse(%{
          universal: [:zero],
          applicable: [:docs],
          not_applicable: %{perf: "no hot path"}
        })

      assert decl == %{
               universal: [:zero],
               applicable: [:docs],
               not_applicable: %{perf: "no hot path"}
             }

      assert unknown == []
    end

    test "is case-insensitive and never creates atoms" do
      # warm-up: loading the registry modules creates atoms once; only the
      # second call is measured
      _ = Doctrine.parse(%{"applicable" => ["zero"]})
      before = :erlang.system_info(:atom_count)
      {decl, unknown} = Doctrine.parse(%{"applicable" => ["ZERO", "totally_unknown_pillar_zz"]})
      assert decl.applicable == [:zero]
      assert unknown == ["totally_unknown_pillar_zz"]
      assert :erlang.system_info(:atom_count) == before
    end

    test "nil universal means 'derive from mix.exs'" do
      {decl, _} = Doctrine.parse(%{})
      assert decl.universal == nil
    end
  end

  describe "resolve/2" do
    test "covers every registered pillar exactly once" do
      resolved = Doctrine.resolve(%{universal: [], applicable: [], not_applicable: %{}})
      assert Map.keys(resolved) |> Enum.sort() == Enum.sort(Doctrine.registry())
      assert Enum.all?(resolved, fn {_p, class} -> class == :unknown end)
    end

    test "issue waivers override milestone applicability and vice versa per pillar" do
      milestone = %{
        universal: [:zero],
        applicable: [:docs, :otel],
        not_applicable: %{fllm: "no UI"}
      }

      issue = %{universal: nil, applicable: [:fllm], not_applicable: %{otel: "pure functions"}}
      resolved = Doctrine.resolve(milestone, issue)
      assert resolved[:zero] == :universal
      assert resolved[:docs] == :applicable
      assert resolved[:otel] == {:not_applicable, "pure functions"}
      assert resolved[:fllm] == :applicable
    end

    test "unknown declared pillars are ignored (they are reported by the spec)" do
      resolved =
        Doctrine.resolve(%{universal: [], applicable: [:not_a_pillar], not_applicable: %{}})

      refute Map.has_key?(resolved, :not_a_pillar)
    end
  end

  describe "derived views" do
    setup do
      resolved =
        Doctrine.resolve(%{
          universal: [:zero],
          applicable: [:docs],
          not_applicable: %{fllm: "", perf: "no hot path"}
        })

      %{resolved: resolved}
    end

    test "unclassified/1 lists only wired unknown pillars", %{resolved: resolved} do
      unclassified = Doctrine.unclassified(resolved)
      assert Enum.all?(unclassified, &(&1 in Doctrine.wired()))
      refute :zero in unclassified
      refute :docs in unclassified
      refute :fast in unclassified
    end

    test "unjustified_waivers/1 flags empty rationales", %{resolved: resolved} do
      assert Doctrine.unjustified_waivers(resolved) == [:fllm]
    end

    test "validation_commands/1 emits the canonical doctrine command for wired pillars", %{
      resolved: resolved
    } do
      assert Doctrine.validation_commands(resolved) == [
               {:docs, "mix check.doctrines --pillar docs --changed"},
               {:zero, "mix check.doctrines --pillar zero --changed"}
             ]
    end

    test "describe/1 and empty/0" do
      assert Doctrine.describe(:applicable) == "applicable"
      assert Doctrine.empty() == %{universal: nil, applicable: [], not_applicable: %{}}
    end
  end
end
