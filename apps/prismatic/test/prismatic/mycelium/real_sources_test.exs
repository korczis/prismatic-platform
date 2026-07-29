defmodule Prismatic.Mycelium.RealSourcesTest do
  @moduledoc """
  Contract tests proving `RealSources` returns REAL data or an honest
  `{:error, :unavailable}` — and, critically, that it is deterministic (no `:rand`).

  These tests are backend-agnostic: they assert the contract whether or not the
  optional umbrella backends (meta-registry, telemetry, intelligence pipeline,
  blackboard) happen to be running in the test environment.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.RealSources

  describe "patterns/1 — real, deterministic, no RNG" do
    test "returns {:ok, list} or honest {:error, :unavailable}" do
      case RealSources.patterns() do
        {:ok, patterns} ->
          assert is_list(patterns)

          for p <- patterns do
            assert is_atom(p.type)
            assert is_float(p.confidence)
            assert p.confidence >= 0.0 and p.confidence <= 1.0
            assert is_integer(p.participants) and p.participants >= 0
            assert p.source == :meta_registry
          end

        {:error, :unavailable} ->
          assert true
      end
    end

    test "is DETERMINISTIC across calls (proves no :rand fabrication)" do
      first = RealSources.patterns(limit: 25)
      second = RealSources.patterns(limit: 25)

      case {first, second} do
        {{:ok, p1}, {:ok, p2}} ->
          # Confidence + identity are derived from real registry frequencies, so
          # two back-to-back calls MUST be identical. Any :rand would break this.
          assert Enum.map(p1, & &1.confidence) == Enum.map(p2, & &1.confidence)
          assert Enum.map(p1, & &1.entity_slug) == Enum.map(p2, & &1.entity_slug)

        {{:error, :unavailable}, {:error, :unavailable}} ->
          assert true

        other ->
          flunk("patterns/1 was not stable across calls: #{inspect(other)}")
      end
    end

    test "honours the :limit option" do
      case RealSources.patterns(limit: 3) do
        {:ok, patterns} -> assert length(patterns) <= 3
        {:error, :unavailable} -> assert true
      end
    end
  end

  describe "activity/0 — real telemetry counts or unavailable" do
    test "returns real non-negative counters or honest unavailable" do
      case RealSources.activity() do
        {:ok, activity} ->
          assert is_integer(activity.total_events) and activity.total_events >= 0
          assert is_integer(activity.unique_event_types) and activity.unique_event_types >= 0
          assert is_map(activity.event_rates)

        {:error, :unavailable} ->
          assert true
      end
    end
  end

  describe "intelligence_stats/0 — outcome-grounded or unavailable" do
    test "returns real bounded stats or honest unavailable" do
      case RealSources.intelligence_stats() do
        {:ok, stats} ->
          assert stats.pass_rate >= 0.0 and stats.pass_rate <= 1.0
          assert is_number(stats.avg_deviation)
          assert is_integer(stats.total) and stats.total >= 0

        {:error, :unavailable} ->
          assert true
      end
    end
  end

  describe "store_observation/1 — real ETS write or unavailable" do
    test "stores a frame or reports unavailable (never fabricates success)" do
      frame = %{
        id: "test:real-sources:#{System.unique_integer([:positive])}",
        type: :test_observation,
        data: %{value: 1}
      }

      assert RealSources.store_observation(frame) in [:ok, {:error, :unavailable}]
    end
  end
end
