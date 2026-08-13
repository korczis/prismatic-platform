defmodule Prismatic.Simulation.EventTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.Event
  alias Prismatic.Simulation.RNG

  defp valid_attrs(extra \\ %{}) do
    Map.merge(
      %{id: "e1", simulation_id: "s1", sequence: 1, type: :counter_incremented},
      extra
    )
  end

  describe "new/1 happy path" do
    test "builds an event from the minimum required attributes" do
      assert {:ok, ev} = Event.new(valid_attrs())

      assert ev.id == "e1"
      assert ev.simulation_id == "s1"
      assert ev.sequence == 1
      assert ev.type == :counter_incremented
    end

    test "defaults logical_time to 0 and payload/metadata to empty maps" do
      assert {:ok, ev} = Event.new(valid_attrs())

      assert ev.logical_time == 0
      assert ev.payload == %{}
      assert ev.metadata == %{}
    end

    test "carries the RNG continuation so replay can reconstruct randomness" do
      rng = RNG.seed(42)

      assert {:ok, ev} = Event.new(valid_attrs(%{rng_state: rng}))
      assert ev.rng_state == rng
    end

    test "carries causation and correlation ids for tracing" do
      assert {:ok, ev} =
               Event.new(
                 valid_attrs(%{command_id: "c1", causation_id: "c1", correlation_id: "corr"})
               )

      assert ev.command_id == "c1"
      assert ev.causation_id == "c1"
      assert ev.correlation_id == "corr"
    end

    test "stamps the current schema version by default" do
      assert {:ok, ev} = Event.new(valid_attrs())
      assert ev.schema_version == Event.schema_version()
    end
  end

  describe "new/1 validation" do
    # Sequences begin at 1: sequence 0 is the genesis STATE, never an event.
    # Accepting 0 here would make the first event indistinguishable from
    # genesis during replay.
    test "rejects sequence 0 and negative sequences" do
      assert {:error, %Error{}} = Event.new(valid_attrs(%{sequence: 0}))
      assert {:error, %Error{}} = Event.new(valid_attrs(%{sequence: -1}))
    end

    test "accepts sequence 1 as the first fact" do
      assert {:ok, %Event{sequence: 1}} = Event.new(valid_attrs(%{sequence: 1}))
    end

    test "rejects a missing or empty id and simulation_id" do
      assert {:error, %Error{}} = Event.new(Map.delete(valid_attrs(), :id))
      assert {:error, %Error{}} = Event.new(valid_attrs(%{simulation_id: ""}))
    end

    test "rejects a nil or empty type" do
      assert {:error, %Error{}} = Event.new(valid_attrs(%{type: nil}))
      assert {:error, %Error{}} = Event.new(valid_attrs(%{type: ""}))
    end

    test "rejects a negative logical_time" do
      assert {:error, %Error{}} = Event.new(valid_attrs(%{logical_time: -1}))
    end

    test "rejects a non-map payload or metadata" do
      assert {:error, %Error{}} = Event.new(valid_attrs(%{payload: :nope}))
      assert {:error, %Error{}} = Event.new(valid_attrs(%{metadata: :nope}))
    end

    test "the error names the offending field" do
      assert {:error, %Error{context: context}} = Event.new(valid_attrs(%{sequence: 0}))
      assert context.field == :sequence
    end
  end

  describe "enforced keys" do
    test "id, simulation_id, sequence and type cannot be omitted" do
      assert_raise ArgumentError, fn ->
        struct!(Event, %{id: "e1", simulation_id: "s1", sequence: 1})
      end
    end
  end
end
