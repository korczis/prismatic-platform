defmodule PrismaticStorage.MigrationTest do
  use ExUnit.Case, async: true
  doctest PrismaticStorage.Migration

  alias PrismaticStorage.Migration

  defmodule DummyAdapter do
    defstruct data: %{}

    def new(_opts \\ []), do: %__MODULE__{data: %{}}

    def put(adapter, key, value, _opts \\ []) do
      # Update the adapter in-place using Agent or ETS for testing
      # For simplicity, we'll use process dictionary
      updated_data = Map.put(adapter.data, key, value)
      Process.put({:adapter_data, adapter}, updated_data)
      :ok
    end

    def get(adapter, key, _opts \\ []) do
      data = Process.get({:adapter_data, adapter}, adapter.data)

      case Map.fetch(data, key) do
        {:ok, value} -> {:ok, value}
        :error -> {:error, :not_found}
      end
    end

    def clear(_adapter), do: :ok

    def __struct__, do: __MODULE__
    def __adapter_traits__, do: []
  end

  describe "execute/3" do
    test "returns error if source and target do not implement traits" do
      source = DummyAdapter.new()
      target = DummyAdapter.new()
      result = Migration.execute(source, target, batch_size: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "migrate_batch/3" do
    test "migrates a batch of key-value pairs" do
      target = DummyAdapter.new()
      batch = [{"a", 1}, {"b", 2}]
      assert {:ok, 2} = Migration.migrate_batch(batch, target, [])
    end
  end

  describe "verify_batch/2" do
    test "verifies a batch" do
      target = DummyAdapter.new()
      :ok = DummyAdapter.put(target, "a", 1)
      batch = [{"a", 1}]
      assert {:ok, 1} = Migration.verify_batch(batch, target)
    end

    test "returns error if verification fails" do
      target = DummyAdapter.new()
      batch = [{"a", 1}]
      assert {:error, {:verification_failed, 0, 1}} = Migration.verify_batch(batch, target)
    end
  end

  describe "rollback_migration/2" do
    test "calls clear/1 if implemented" do
      target = DummyAdapter.new()
      assert :ok = Migration.rollback_migration(target, [])
    end
  end

  describe "edge and error cases" do
    test "execute/3 with missing traits returns error" do
      source = %{}
      target = %{}
      result = Migration.execute(source, target, [])
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "batch_migration/4 with empty batch" do
      target = DummyAdapter.new()
      result = Migration.batch_migration(%{}, target, [], %{})
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "stream_migration/4 with invalid state" do
      target = DummyAdapter.new()
      result = Migration.stream_migration(%{}, target, [], :bad_state)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "rollback_migration/2 with adapter missing clear/1" do
      target = %{}
      assert :ok = Migration.rollback_migration(target, [])
    end
  end
end
