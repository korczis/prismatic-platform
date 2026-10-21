defmodule PrismaticPerimeter.Risk.UnifiedScorer.SourcesTest do
  @moduledoc """
  Contract tests for `PrismaticPerimeter.Risk.UnifiedScorer.Sources`: the
  behaviour declares the three inputs the scorer reads, the module itself
  implements them as the default, and a scorer instance accepts both the
  default and the fixture implementation.

  The default callbacks call the attack-surface monitor, the threat
  aggregator and the compliance assessor, which reach the network, so they
  are not invoked here; `unified_scorer_test.exs` drives the scoring path
  end to end through `PrismaticPerimeter.Test.Risk.FixtureSources`.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Risk.UnifiedScorer
  alias PrismaticPerimeter.Risk.UnifiedScorer.Sources
  alias PrismaticPerimeter.Test.Risk.FixtureSources

  @callbacks [attack_surface: 1, compliance: 2, threat_intel: 1]

  test "the behaviour declares the three scorer inputs" do
    assert Enum.sort(Sources.behaviour_info(:callbacks)) == @callbacks
  end

  test "the module implements every callback as the default" do
    for {fun, arity} <- @callbacks do
      assert function_exported?(Sources, fun, arity), "#{fun}/#{arity}"
    end
  end

  test "the fixture implementation declares the behaviour" do
    behaviours =
      FixtureSources.module_info(:attributes)
      |> Keyword.get_values(:behaviour)
      |> List.flatten()

    assert Sources in behaviours
  end

  test "a scorer instance starts on the default and on the fixture sources" do
    for sources <- [Sources, FixtureSources] do
      name = :"sources_test_#{System.unique_integer([:positive])}"

      assert {:ok, pid} = start_supervised({UnifiedScorer, name: name, sources: sources}, id: name)
      assert GenServer.whereis(name) == pid
    end
  end
end
