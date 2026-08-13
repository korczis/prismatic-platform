defmodule Prismatic.Simulation.RNG.StateTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.RNG

  describe "to_map/1" do
    test "serializes every field needed to resume the stream" do
      s = %RNG.State{algorithm: :splitmix64, seed: 7, state: 12_345}

      assert RNG.State.to_map(s) == %{
               algorithm: :splitmix64,
               seed: 7,
               state: 12_345,
               format_version: RNG.State.format_version()
             }
    end
  end

  describe "from_map/1" do
    test "round-trips through to_map/1" do
      original = %RNG.State{algorithm: :splitmix64, seed: 7, state: 12_345}

      assert {:ok, rebuilt} = original |> RNG.State.to_map() |> RNG.State.from_map()
      assert rebuilt == original
    end

    test "defaults a missing format_version to the current one" do
      assert {:ok, s} = RNG.State.from_map(%{algorithm: :splitmix64, seed: 1, state: 2})
      assert s.format_version == RNG.State.format_version()
    end

    test "rejects an unsupported format version" do
      map = %{algorithm: :splitmix64, seed: 1, state: 2, format_version: 999}

      assert {:error, %Error{type: :invalid_rng_state} = err} = RNG.State.from_map(map)
      assert err.context.format_version == 999
      assert err.context.supported == RNG.State.format_version()
    end

    test "rejects a malformed map rather than building a broken state" do
      for bad <- [
            %{algorithm: :mersenne, seed: 1, state: 2},
            %{algorithm: :splitmix64, seed: "1", state: 2},
            %{algorithm: :splitmix64, seed: 1, state: -1},
            %{seed: 1, state: 2},
            %{},
            :not_a_map
          ] do
        assert {:error, %Error{type: :invalid_rng_state}} = RNG.State.from_map(bad),
               "expected #{inspect(bad)} to be rejected"
      end
    end
  end

  # The state must survive persistence: a snapshot that cannot restore the RNG
  # continuation cannot reproduce the timeline that follows it.
  describe "serializability" do
    test "survives a term_to_binary round-trip with no loss" do
      s = RNG.seed(42)

      assert s == s |> :erlang.term_to_binary() |> :erlang.binary_to_term()
    end

    test "carries no PIDs, refs or functions" do
      flat = RNG.seed(42) |> Map.from_struct() |> Map.values()

      for value <- flat do
        refute is_pid(value)
        refute is_reference(value)
        refute is_function(value)
      end
    end

    test "a seeded stream resumed from a serialized state continues identically" do
      s0 = RNG.seed(42)
      {:ok, {_v1, s1}} = RNG.integer(s0, 1, 1_000_000)

      {:ok, resumed} = s1 |> RNG.State.to_map() |> RNG.State.from_map()

      {:ok, {direct, _}} = RNG.integer(s1, 1, 1_000_000)
      {:ok, {after_roundtrip, _}} = RNG.integer(resumed, 1, 1_000_000)

      assert direct == after_roundtrip
    end
  end

  describe "enforced keys" do
    test "algorithm, seed and state cannot be omitted" do
      assert_raise ArgumentError, fn -> struct!(RNG.State, %{seed: 1, state: 2}) end
      assert_raise ArgumentError, fn -> struct!(RNG.State, %{algorithm: :splitmix64}) end
    end
  end
end
