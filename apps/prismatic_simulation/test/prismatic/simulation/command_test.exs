defmodule Prismatic.Simulation.CommandTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation.Command
  alias Prismatic.Simulation.Error

  defp valid_attrs(extra \\ %{}) do
    Map.merge(%{id: "c1", simulation_id: "s1", type: :increment}, extra)
  end

  describe "new/1 happy path" do
    test "builds a command from the minimum required attributes" do
      assert {:ok, cmd} = Command.new(valid_attrs())

      assert cmd.id == "c1"
      assert cmd.simulation_id == "s1"
      assert cmd.type == :increment
    end

    test "defaults logical_time to 0 and payload/metadata to empty maps" do
      assert {:ok, cmd} = Command.new(valid_attrs())

      assert cmd.logical_time == 0
      assert cmd.payload == %{}
      assert cmd.metadata == %{}
    end

    test "expected_sequence is optional and defaults to nil (no concurrency guard)" do
      assert {:ok, cmd} = Command.new(valid_attrs())
      assert cmd.expected_sequence == nil
    end

    test "accepts a string type as well as an atom" do
      assert {:ok, cmd} = Command.new(valid_attrs(%{type: "increment"}))
      assert cmd.type == "increment"
    end

    test "carries optional actor_id and issued_at through unchanged" do
      at = ~U[2026-08-13 10:00:00Z]

      assert {:ok, cmd} = Command.new(valid_attrs(%{actor_id: :alice, issued_at: at}))
      assert cmd.actor_id == :alice
      assert cmd.issued_at == at
    end

    test "stamps the current schema version by default" do
      assert {:ok, cmd} = Command.new(valid_attrs())
      assert cmd.schema_version == Command.schema_version()
    end
  end

  describe "new/1 validation" do
    test "rejects a missing or empty id" do
      assert {:error, %Error{type: :invalid_command}} =
               Command.new(%{simulation_id: "s1", type: :increment})

      assert {:error, %Error{type: :invalid_command}} = Command.new(valid_attrs(%{id: ""}))
    end

    test "rejects a missing simulation_id" do
      assert {:error, %Error{type: :invalid_command}} =
               Command.new(%{id: "c1", type: :increment})
    end

    test "rejects a nil or empty type" do
      assert {:error, %Error{type: :invalid_command}} = Command.new(valid_attrs(%{type: nil}))
      assert {:error, %Error{type: :invalid_command}} = Command.new(valid_attrs(%{type: ""}))
    end

    test "rejects a negative logical_time" do
      assert {:error, %Error{type: :invalid_command}} =
               Command.new(valid_attrs(%{logical_time: -1}))
    end

    test "rejects a negative expected_sequence but accepts nil and 0" do
      assert {:error, %Error{type: :invalid_command}} =
               Command.new(valid_attrs(%{expected_sequence: -1}))

      assert {:ok, _} = Command.new(valid_attrs(%{expected_sequence: nil}))
      assert {:ok, _} = Command.new(valid_attrs(%{expected_sequence: 0}))
    end

    test "rejects a non-map payload or metadata" do
      assert {:error, %Error{type: :invalid_command}} =
               Command.new(valid_attrs(%{payload: [1, 2]}))

      assert {:error, %Error{type: :invalid_command}} =
               Command.new(valid_attrs(%{metadata: "none"}))
    end

    test "the error names the offending field so a caller can act on it" do
      assert {:error, %Error{context: context}} = Command.new(valid_attrs(%{logical_time: -1}))
      assert context.field == :logical_time
    end
  end

  describe "enforced keys" do
    test "id, simulation_id, type and logical_time cannot be omitted" do
      assert_raise ArgumentError, fn ->
        struct!(Command, %{id: "c1", simulation_id: "s1", type: :increment})
      end
    end
  end
end
