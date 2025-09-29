# Test adapter implementation for testing purposes
defmodule TestAdapter do
  use PrismaticStorageCore.Adapter,
    traits: [PrismaticStorageCore.Traits.Storable]

  defstruct [:data]

  def new(_opts \\ []) do
    %__MODULE__{data: %{}}
  end

  def get(%__MODULE__{}, key, _opts \\ []) do
    case Process.get({__MODULE__, :data}, %{}) |> Map.get(key) do
      nil -> {:error, :not_found}
      value -> {:ok, value}
    end
  end

  def put(%__MODULE__{}, key, value, _opts \\ []) do
    current_data = Process.get({__MODULE__, :data}, %{})
    Process.put({__MODULE__, :data}, Map.put(current_data, key, value))
    :ok
  end

  def delete(%__MODULE__{}, key, _opts \\ []) do
    current_data = Process.get({__MODULE__, :data}, %{})
    Process.put({__MODULE__, :data}, Map.delete(current_data, key))
    :ok
  end

  def get_batch(%__MODULE__{} = adapter, keys, _opts \\ []) do
    results =
      Enum.map(keys, fn key ->
        {key, get(adapter, key)}
      end)

    {:ok, results}
  end

  def health_check(%__MODULE__{}) do
    data_count = Process.get({__MODULE__, :data}, %{}) |> map_size()

    {:ok,
     %{
       status: :healthy,
       data_count: data_count,
       adapter_type: :test,
       last_check: DateTime.utc_now()
     }}
  end

  def get_metrics(%__MODULE__{}) do
    data_count = Process.get({__MODULE__, :data}, %{}) |> map_size()

    {:ok,
     %{
       total_keys: data_count,
       operations: 0,
       last_updated: DateTime.utc_now(),
       adapter_type: :test
     }}
  end

  def validate_key(key) when is_binary(key) and byte_size(key) > 0, do: :ok
  def validate_key(_), do: {:error, :invalid_key}
end

defmodule PrismaticStorageTest do
  use ExUnit.Case
  # doctest PrismaticStorage  # Disabled - doctests need proper test adapter setup

  alias PrismaticStorage.Registry

  setup do
    # Create a test adapter for testing
    test_adapter = %TestAdapter{data: %{}}

    Registry.register(:test_adapter, test_adapter)

    on_exit(fn ->
      Registry.unregister(:test_adapter)
    end)

    {:ok, adapter_name: :test_adapter}
  end

  describe "basic storage operations" do
    test "put and get operations", %{adapter_name: adapter_name} do
      assert :ok = PrismaticStorage.put(adapter_name, "key1", "value1")
      assert {:ok, "value1"} = PrismaticStorage.get(adapter_name, "key1")
    end

    test "get non-existent key", %{adapter_name: adapter_name} do
      assert {:error, :not_found} = PrismaticStorage.get(adapter_name, "nonexistent")
    end

    test "delete operation", %{adapter_name: adapter_name} do
      assert :ok = PrismaticStorage.put(adapter_name, "key1", "value1")
      assert {:ok, "value1"} = PrismaticStorage.get(adapter_name, "key1")
      assert :ok = PrismaticStorage.delete(adapter_name, "key1")
      assert {:error, :not_found} = PrismaticStorage.get(adapter_name, "key1")
    end
  end

  describe "adapter management" do
    test "list_adapters includes registered adapter", %{adapter_name: adapter_name} do
      adapters = PrismaticStorage.list_adapters()
      assert adapter_name in adapters
    end
  end

  describe "batch operations" do
    test "get_batch with existing keys", %{adapter_name: adapter_name} do
      assert :ok = PrismaticStorage.put(adapter_name, "key1", "value1")
      assert :ok = PrismaticStorage.put(adapter_name, "key2", "value2")
      assert :ok = PrismaticStorage.put(adapter_name, "key3", "value3")

      {:ok, results} = PrismaticStorage.get_batch(adapter_name, ["key1", "key2", "key3"])
      assert length(results) == 3
      assert {"key1", {:ok, "value1"}} in results
      assert {"key2", {:ok, "value2"}} in results
      assert {"key3", {:ok, "value3"}} in results
    end

    test "get_batch with mixed existing and non-existing keys", %{adapter_name: adapter_name} do
      assert :ok = PrismaticStorage.put(adapter_name, "key1", "value1")

      {:ok, results} = PrismaticStorage.get_batch(adapter_name, ["key1", "nonexistent"])
      assert length(results) == 2
      assert {"key1", {:ok, "value1"}} in results
      assert {"nonexistent", {:error, :not_found}} in results
    end

    test "get_batch with empty keys list", %{adapter_name: adapter_name} do
      {:ok, results} = PrismaticStorage.get_batch(adapter_name, [])
      assert results == []
    end
  end

  describe "multi-adapter operations" do
    test "get_from_any with single adapter", %{adapter_name: adapter_name} do
      assert :ok = PrismaticStorage.put(adapter_name, "key1", "value1")
      assert {:ok, "value1"} = PrismaticStorage.get_from_any([adapter_name], "key1")
    end

    test "get_from_any with key not found in any adapter", %{adapter_name: adapter_name} do
      assert {:error, :not_found} = PrismaticStorage.get_from_any([adapter_name], "nonexistent")
    end
  end

  describe "query operations" do
    test "query operation", %{adapter_name: adapter_name} do
      assert :ok = PrismaticStorage.put(adapter_name, "key1", "value1")

      # Since TestAdapter doesn't implement query, it should return error
      assert {:error, :not_supported} =
               PrismaticStorage.query(adapter_name, {:filter, %{}})
    end
  end

  describe "streaming operations" do
    test "stream operation", %{adapter_name: adapter_name} do
      # Since TestAdapter doesn't implement streaming, it should return error
      assert {:error, :not_supported} =
               PrismaticStorage.stream(adapter_name)
    end
  end

  describe "health and monitoring" do
    test "health_check for registered adapter", %{adapter_name: adapter_name} do
      {:ok, health} = PrismaticStorage.health_check(adapter_name)
      assert is_map(health)
      assert Map.has_key?(health, :status)
    end

    test "health_check for non-existent adapter" do
      assert {:error, :adapter_not_found} =
               PrismaticStorage.health_check(:nonexistent)
    end

    test "metrics for registered adapter", %{adapter_name: adapter_name} do
      {:ok, metrics} = PrismaticStorage.metrics(adapter_name)
      assert is_map(metrics)
    end

    test "metrics for non-existent adapter" do
      assert {:error, :adapter_not_found} =
               PrismaticStorage.metrics(:nonexistent)
    end
  end

  describe "error handling" do
    test "operations on non-existent adapter" do
      assert {:error, :adapter_not_found} =
               PrismaticStorage.get(:nonexistent, "key1")

      assert {:error, :adapter_not_found} =
               PrismaticStorage.put(:nonexistent, "key1", "value1")

      assert {:error, :adapter_not_found} =
               PrismaticStorage.delete(:nonexistent, "key1")
    end

    test "get_batch on non-existent adapter" do
      assert {:error, :adapter_not_found} =
               PrismaticStorage.get_batch(:nonexistent, ["key1"])
    end

    test "get_from_any with non-existent adapters" do
      assert {:error, :adapter_not_found} =
               PrismaticStorage.get_from_any([:nonexistent1, :nonexistent2], "key1")
    end
  end
end
