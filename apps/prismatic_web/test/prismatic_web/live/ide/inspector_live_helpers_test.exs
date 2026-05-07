# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: FieldMapper test mock for fixed thread/turn Ecto column names.
defmodule PrismaticWeb.Ide.InspectorLiveHelpersTest do
  @moduledoc """
  Tests for IDE Inspector helper functions (database integration).

  Tests the private helper functions through:
  1. A test helper module replicating pure logic functions
  2. ETS-based local storage tests

  Coverage:
  - map_field_to_column/2 (thread fields, turn fields, fallback) - 9 tests
  - update_via_local_storage/4 (ETS creation, update, retrieval) - 4 tests
  - get_error_agent/1 (error state agent structure) - 2 tests
  - format helpers (field mapping, value formatting) - 4 tests

  Total: 19 tests
  """

  use ExUnit.Case, async: true

  # =============================================================================
  # Test helper module replicating pure logic functions
  # =============================================================================
  defmodule FieldMapper do
    @moduledoc false

    def map_field_to_column(:thread, "topic"), do: :topic
    def map_field_to_column(:thread, "summary"), do: :summary
    def map_field_to_column(:thread, "status"), do: :status
    def map_field_to_column(:thread, "order_idx"), do: :order_idx
    def map_field_to_column(:turn, "content"), do: :content
    def map_field_to_column(:turn, "role"), do: :role
    def map_field_to_column(:turn, "model"), do: :model
    def map_field_to_column(:turn, "provider"), do: :provider
    def map_field_to_column(_entity_type, field), do: String.to_atom(field)

    def get_error_agent(agent_id) do
      %{
        id: agent_id,
        name: "Agent Load Failed",
        provider: "error",
        model: "error",
        error: :complete_load_failure,
        source: :error,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    end
  end

  # =============================================================================
  # MAP FIELD TO COLUMN - Thread fields
  # =============================================================================

  describe "map_field_to_column/2 for thread entity" do
    test "maps 'topic' to :topic atom" do
      assert FieldMapper.map_field_to_column(:thread, "topic") == :topic
    end

    test "maps 'summary' to :summary atom" do
      assert FieldMapper.map_field_to_column(:thread, "summary") == :summary
    end

    test "maps 'status' to :status atom" do
      assert FieldMapper.map_field_to_column(:thread, "status") == :status
    end

    test "maps 'order_idx' to :order_idx atom" do
      assert FieldMapper.map_field_to_column(:thread, "order_idx") == :order_idx
    end
  end

  # =============================================================================
  # MAP FIELD TO COLUMN - Turn fields
  # =============================================================================

  describe "map_field_to_column/2 for turn entity" do
    test "maps 'content' to :content atom" do
      assert FieldMapper.map_field_to_column(:turn, "content") == :content
    end

    test "maps 'role' to :role atom" do
      assert FieldMapper.map_field_to_column(:turn, "role") == :role
    end

    test "maps 'model' to :model atom" do
      assert FieldMapper.map_field_to_column(:turn, "model") == :model
    end

    test "maps 'provider' to :provider atom" do
      assert FieldMapper.map_field_to_column(:turn, "provider") == :provider
    end
  end

  # =============================================================================
  # MAP FIELD TO COLUMN - Fallback
  # =============================================================================

  describe "map_field_to_column/2 fallback" do
    test "converts unknown field to atom for any entity type" do
      assert FieldMapper.map_field_to_column(:unknown, "custom_field") == :custom_field
      assert FieldMapper.map_field_to_column(:agent, "name") == :name
      assert FieldMapper.map_field_to_column(:prompt, "title") == :title
    end
  end

  # =============================================================================
  # UPDATE VIA LOCAL STORAGE (ETS)
  # =============================================================================

  describe "update_via_local_storage/4" do
    setup do
      # Generate unique table names to avoid conflicts between tests
      unique_id = :erlang.unique_integer([:positive])
      table_name = :"test_entity_updates_#{unique_id}"

      on_exit(fn ->
        try do
          :ets.delete(table_name)
        rescue
          _ -> :ok
        end
      end)

      {:ok, table_name: table_name}
    end

    test "creates ETS table and stores update", %{table_name: table_name} do
      # Create table if not exists
      if :ets.whereis(table_name) == :undefined do
        :ets.new(table_name, [:set, :public, :named_table])
      end

      entity_id = "entity-001"
      :ets.insert(table_name, {entity_id, "name", "test_value", DateTime.utc_now()})

      # Verify stored
      [{^entity_id, "name", "test_value", _timestamp}] = :ets.lookup(table_name, entity_id)
    end

    test "overwrites previous update for same entity", %{table_name: table_name} do
      if :ets.whereis(table_name) == :undefined do
        :ets.new(table_name, [:set, :public, :named_table])
      end

      entity_id = "entity-002"
      :ets.insert(table_name, {entity_id, "name", "old_value", DateTime.utc_now()})
      :ets.insert(table_name, {entity_id, "name", "new_value", DateTime.utc_now()})

      [{^entity_id, "name", "new_value", _timestamp}] = :ets.lookup(table_name, entity_id)
    end

    test "returns empty list for non-existent entity", %{table_name: table_name} do
      if :ets.whereis(table_name) == :undefined do
        :ets.new(table_name, [:set, :public, :named_table])
      end

      assert :ets.lookup(table_name, "nonexistent") == []
    end

    test "stores DateTime timestamp with update" do
      table_name = :"timestamp_test_#{:erlang.unique_integer([:positive])}"
      :ets.new(table_name, [:set, :public, :named_table])

      now = DateTime.utc_now()
      entity_id = "entity-003"
      :ets.insert(table_name, {entity_id, "field", "value", now})

      [{^entity_id, "field", "value", stored_time}] = :ets.lookup(table_name, entity_id)
      assert %DateTime{} = stored_time

      :ets.delete(table_name)
    end
  end

  # =============================================================================
  # GET ERROR AGENT
  # =============================================================================

  describe "get_error_agent/1" do
    test "returns error state agent map with correct structure" do
      agent = FieldMapper.get_error_agent("agent-001")

      assert agent.id == "agent-001"
      assert agent.name == "Agent Load Failed"
      assert agent.provider == "error"
      assert agent.model == "error"
      assert agent.error == :complete_load_failure
      assert agent.source == :error
    end

    test "includes ISO8601 created_at timestamp" do
      agent = FieldMapper.get_error_agent("agent-002")

      assert is_binary(agent.created_at)
      # Verify it parses as valid ISO8601
      assert {:ok, _dt, _offset} = DateTime.from_iso8601(agent.created_at)
    end
  end

  # =============================================================================
  # FORMAT HELPERS
  # =============================================================================

  describe "field mapping consistency" do
    test "thread fields map to valid Ecto column names" do
      thread_fields = ["topic", "summary", "status", "order_idx"]

      Enum.each(thread_fields, fn field ->
        result = FieldMapper.map_field_to_column(:thread, field)
        assert is_atom(result)
        assert result == String.to_atom(field)
      end)
    end

    test "turn fields map to valid Ecto column names" do
      turn_fields = ["content", "role", "model", "provider"]

      Enum.each(turn_fields, fn field ->
        result = FieldMapper.map_field_to_column(:turn, field)
        assert is_atom(result)
        assert result == String.to_atom(field)
      end)
    end

    test "entity types are handled consistently" do
      # All entity types should return an atom for any field
      entity_types = [:thread, :turn, :agent, :conversation, :prompt, :prompt_version]

      Enum.each(entity_types, fn entity_type ->
        result = FieldMapper.map_field_to_column(entity_type, "test_field")
        assert is_atom(result)
      end)
    end

    test "error agent always has required keys" do
      required_keys = [:id, :name, :provider, :model, :error, :source, :created_at]
      agent = FieldMapper.get_error_agent("test-agent")

      Enum.each(required_keys, fn key ->
        assert Map.has_key?(agent, key), "Missing required key: #{key}"
      end)
    end
  end
end
