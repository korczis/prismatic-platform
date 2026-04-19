defmodule PrismaticDd.DDLevel.RunnerTest do
  use ExUnit.Case, async: true
  doctest PrismaticDd.DDLevel.Runner

  alias PrismaticDd.DDLevel.Runner

  describe "sources_for_level/1" do
    test "returns non-empty list for valid levels L0..L5" do
      for level <- 0..5 do
        sources = Runner.sources_for_level(level)
        assert is_list(sources)
        assert sources != [], "L#{level} should have registered source modules"
        assert Enum.all?(sources, &is_atom/1)
      end
    end

    test "L5 sources include Czech registry + legal + state tiers" do
      sources = Runner.sources_for_level(5)
      assert PrismaticOsintSources.Adapters.Czech.Ares in sources
      assert PrismaticOsintSources.Adapters.Czech.OrRegistry in sources
    end

    test "L6+ sources include L5 sources (monotonic)" do
      l5 = MapSet.new(Runner.sources_for_level(5))
      l6 = MapSet.new(Runner.sources_for_level(6))
      l7 = MapSet.new(Runner.sources_for_level(7))

      assert MapSet.subset?(l5, l6)
      assert MapSet.subset?(l6, l7)
    end

    test "no duplicates across tiers at any level" do
      for level <- 0..9 do
        sources = Runner.sources_for_level(level)
        assert length(sources) == length(Enum.uniq(sources))
      end
    end

    test "invalid level returns empty list" do
      assert Runner.sources_for_level(-1) == []
      assert Runner.sources_for_level(10) == []
      assert Runner.sources_for_level(:foo) == []
    end
  end

  describe "run/3 input validation" do
    test "raises on invalid level" do
      assert_raise ArgumentError, fn ->
        Runner.run("some-case", 42)
      end
    end

    test "accepts sources override" do
      # nonexistent case but valid args - we want the error path to hit
      # run_for_case, not raise on arg validation
      result = Runner.run("nonexistent-case-id", 5, sources: [])

      assert match?({:error, _}, result),
             "nonexistent case should surface an error (got #{inspect(result)})"
    end
  end

  describe "iterate_levels/3" do
    test "returns error on nonexistent case" do
      assert {:error, _} = Runner.iterate_levels("nonexistent", [0, 1], sources: [])
    end

    test "accepts empty levels list" do
      assert {:ok, []} = Runner.iterate_levels("any-case", [])
    end
  end

  describe "delta_between/2" do
    test "empty gate results produce empty deltas" do
      empty = %{gate: %{per_entity: %{}}}
      delta = Runner.delta_between(empty, empty)

      assert delta == %{
               new_passing: [],
               lost_passing: [],
               new_contradictions: [],
               lost_contradictions: []
             }
    end

    test "claim passing on higher but not lower shows as new_passing" do
      lower = %{gate: %{per_entity: %{"e1" => %{passing: [], failing: [], contradictions: []}}}}

      higher = %{
        gate: %{
          per_entity: %{
            "e1" => %{
              passing: [%{key: {:legal, "e1"}, findings: [], source_types: [], risk_levels: [], max_confidence: 0.9, min_confidence: 0.9, worst_risk: :low}],
              failing: [],
              contradictions: []
            }
          }
        }
      }

      delta = Runner.delta_between(lower, higher)
      assert delta.new_passing == [{:legal, "e1"}]
      assert delta.lost_passing == []
    end

    test "claim contradicting on higher but not lower shows as new_contradictions" do
      lower = %{gate: %{per_entity: %{"e1" => %{passing: [], failing: [], contradictions: []}}}}

      higher = %{
        gate: %{
          per_entity: %{
            "e1" => %{
              passing: [],
              failing: [],
              contradictions: [%{key: {:legal, "e1"}, findings: [], source_types: [], risk_levels: [:low, :critical], max_confidence: 0.8, min_confidence: 0.8, worst_risk: :critical}]
            }
          }
        }
      }

      delta = Runner.delta_between(lower, higher)
      assert delta.new_contradictions == [{:legal, "e1"}]
    end

    test "handles malformed input gracefully" do
      delta = Runner.delta_between(%{}, %{})
      assert delta.new_passing == []
      assert delta.new_contradictions == []
    end
  end
end
