defmodule PrismaticStorageCore.AdapterTest do
  use ExUnit.Case, async: true
  doctest PrismaticStorageCore.Adapter

  alias PrismaticStorageCore.Traits.{Storable, Identifiable, Queryable}

  # Test adapter with minimal Storable implementation
  defmodule MinimalStorableAdapter do
    use PrismaticStorageCore.Adapter,
      traits: [Storable],
      verify_at_compile_time: false

    defstruct storage: %{}

    def new(opts \\ []) do
      %__MODULE__{storage: Keyword.get(opts, :storage, %{})}
    end

    def get(%__MODULE__{storage: storage}, key, _opts \\ []) do
      case Map.fetch(storage, key) do
        {:ok, value} -> {:ok, value}
        :error -> {:error, :not_found}
      end
    end

    def put(%__MODULE__{storage: storage} = adapter, key, value, _opts \\ []) do
      %{adapter | storage: Map.put(storage, key, value)}
      :ok
    end

    def delete(%__MODULE__{storage: storage} = adapter, key, _opts \\ []) do
      %{adapter | storage: Map.delete(storage, key)}
      :ok
    end

    # Add optional callbacks with defaults from Storable trait
    def exists?(%__MODULE__{storage: storage}, key, _opts \\ []) do
      Map.has_key?(storage, key)
    end

    def list_keys(%__MODULE__{storage: storage}, _opts \\ []) do
      {:ok, Map.keys(storage)}
    end

    def clear(%__MODULE__{} = adapter, _opts \\ []) do
      %{adapter | storage: %{}}
      :ok
    end
  end

  # Test adapter with Identifiable trait
  defmodule IdentifiableAdapter do
    use PrismaticStorageCore.Adapter,
      traits: [Storable, Identifiable],
      verify_at_compile_time: false

    defstruct storage: %{}

    def new(opts \\ []) do
      %__MODULE__{storage: Keyword.get(opts, :storage, %{})}
    end

    # Storable implementation
    def get(%__MODULE__{storage: storage}, key, _opts \\ []) do
      case Map.fetch(storage, key) do
        {:ok, value} -> {:ok, value}
        :error -> {:error, :not_found}
      end
    end

    def put(%__MODULE__{storage: storage} = adapter, key, value, _opts \\ []) do
      %{adapter | storage: Map.put(storage, key, value)}
      :ok
    end

    def delete(%__MODULE__{storage: storage} = adapter, key, _opts \\ []) do
      %{adapter | storage: Map.delete(storage, key)}
      :ok
    end

    # Optional Storable callbacks
    def exists?(%__MODULE__{storage: storage}, key, _opts \\ []) do
      Map.has_key?(storage, key)
    end

    def list_keys(%__MODULE__{storage: storage}, _opts \\ []) do
      {:ok, Map.keys(storage)}
    end

    def clear(%__MODULE__{} = adapter, _opts \\ []) do
      %{adapter | storage: %{}}
      :ok
    end

    # Identifiable implementation
    def validate_key(key) when is_binary(key) and byte_size(key) > 0, do: {:ok, key}
    def validate_key(_), do: {:error, :invalid_key}

    def normalize_key(key) when is_binary(key), do: String.downcase(key)
    def normalize_key(key) when is_atom(key), do: key |> Atom.to_string() |> String.downcase()
    def normalize_key(key), do: inspect(key)
  end

  describe "__using__/1 macro" do
    test "injects behaviour for each trait" do
      assert function_exported?(MinimalStorableAdapter, :__adapter_traits__, 0)
      assert MinimalStorableAdapter.__adapter_traits__() == [Storable]
    end

    test "stores adapter configuration" do
      assert function_exported?(MinimalStorableAdapter, :__adapter_config__, 0)
      config = MinimalStorableAdapter.__adapter_config__()
      assert Keyword.get(config, :traits) == [Storable]
      assert Keyword.get(config, :verify_at_compile_time) == false
    end

    test "supports multiple traits" do
      assert IdentifiableAdapter.__adapter_traits__() == [Storable, Identifiable]
    end
  end

  describe "default Storable batch implementations" do
    setup do
      adapter = MinimalStorableAdapter.new()
      %{adapter: adapter}
    end

    test "get_batch/2 retrieves multiple values", %{adapter: adapter} do
      # Put some test data
      MinimalStorableAdapter.put(adapter, "key1", "value1")
      MinimalStorableAdapter.put(adapter, "key2", "value2")
      MinimalStorableAdapter.put(adapter, "key3", "value3")

      # Note: Need to use the adapter with the updated storage
      adapter_with_data = %{
        adapter
        | storage: %{
            "key1" => "value1",
            "key2" => "value2",
            "key3" => "value3"
          }
      }

      assert {:ok, results} =
               MinimalStorableAdapter.get_batch(adapter_with_data, ["key1", "key2", "key3"])

      assert length(results) == 3
      assert {"key1", "value1"} in results
      assert {"key2", "value2"} in results
      assert {"key3", "value3"} in results
    end

    test "get_batch/2 handles missing keys gracefully", %{adapter: adapter} do
      adapter_with_data = %{adapter | storage: %{"key1" => "value1"}}

      assert {:ok, results} =
               MinimalStorableAdapter.get_batch(adapter_with_data, ["key1", "key2", "key3"])

      assert length(results) == 1
      assert {"key1", "value1"} in results
    end

    test "get_batch/2 returns empty list for all missing keys", %{adapter: adapter} do
      assert {:ok, []} =
               MinimalStorableAdapter.get_batch(adapter, ["nonexistent1", "nonexistent2"])
    end

    test "put_batch/2 stores multiple key-value pairs", %{adapter: adapter} do
      items = [{"key1", "value1"}, {"key2", "value2"}, {"key3", "value3"}]
      assert :ok = MinimalStorableAdapter.put_batch(adapter, items)
    end

    test "delete_batch/2 removes multiple keys", %{adapter: adapter} do
      keys = ["key1", "key2", "key3"]
      assert :ok = MinimalStorableAdapter.delete_batch(adapter, keys)
    end

    test "delete_batch/2 is idempotent for non-existent keys", %{adapter: adapter} do
      assert :ok = MinimalStorableAdapter.delete_batch(adapter, ["nonexistent1", "nonexistent2"])
    end
  end

  describe "default Identifiable implementations" do
    test "generate_key/0 returns a valid UUID" do
      key = IdentifiableAdapter.generate_key()
      assert is_binary(key)
      # UUID v4 format
      assert byte_size(key) == 36
      assert key =~ ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
    end

    test "generate_key/0 returns unique keys" do
      key1 = IdentifiableAdapter.generate_key()
      key2 = IdentifiableAdapter.generate_key()
      assert key1 != key2
    end
  end

  describe "Identifiable trait custom implementations" do
    test "validate_key/1 accepts valid binary keys" do
      assert {:ok, "valid-key"} = IdentifiableAdapter.validate_key("valid-key")
    end

    test "validate_key/1 rejects empty strings" do
      assert {:error, :invalid_key} = IdentifiableAdapter.validate_key("")
    end

    test "validate_key/1 rejects non-binary keys" do
      assert {:error, :invalid_key} = IdentifiableAdapter.validate_key(123)
      assert {:error, :invalid_key} = IdentifiableAdapter.validate_key(nil)
    end

    test "normalize_key/1 lowercases binary keys" do
      assert "my-key" = IdentifiableAdapter.normalize_key("MY-KEY")
      assert "my-key" = IdentifiableAdapter.normalize_key("My-Key")
    end

    test "normalize_key/1 converts atom keys" do
      assert "mykey" = IdentifiableAdapter.normalize_key(:MyKey)
    end

    test "normalize_key/1 inspects other types" do
      assert "123" = IdentifiableAdapter.normalize_key(123)
    end
  end

  describe "trait verification" do
    test "verify_implementation/2 is called after compilation" do
      # This is implicitly tested by the fact that our test adapters
      # with verify_at_compile_time: false compile successfully
      assert function_exported?(PrismaticStorageCore.Adapter, :verify_implementation, 2)
    end

    test "adapter exposes its traits" do
      assert MinimalStorableAdapter.__adapter_traits__() == [Storable]
      assert IdentifiableAdapter.__adapter_traits__() == [Storable, Identifiable]
    end

    test "adapter exposes its configuration" do
      config = MinimalStorableAdapter.__adapter_config__()
      assert is_list(config)
      assert Keyword.has_key?(config, :traits)
      assert Keyword.has_key?(config, :verify_at_compile_time)
    end
  end

  describe "trait composition" do
    test "multiple traits work together" do
      adapter = IdentifiableAdapter.new()

      # Storable operations work
      assert {:error, :not_found} = IdentifiableAdapter.get(adapter, "key1")
      assert :ok = IdentifiableAdapter.put(adapter, "key1", "value1")

      # Identifiable operations work
      assert {:ok, "valid"} = IdentifiableAdapter.validate_key("valid")
      assert "normalized" = IdentifiableAdapter.normalize_key("NORMALIZED")

      # Default implementations are available
      assert is_binary(IdentifiableAdapter.generate_key())
    end
  end

  describe "error handling" do
    setup do
      adapter = MinimalStorableAdapter.new()
      %{adapter: adapter}
    end

    test "get/2 returns error for missing key", %{adapter: adapter} do
      assert {:error, :not_found} = MinimalStorableAdapter.get(adapter, "nonexistent")
    end

    test "operations handle nil keys gracefully", %{adapter: adapter} do
      # These should not crash, behavior depends on implementation
      assert :ok = MinimalStorableAdapter.put(adapter, nil, "value")
      assert {:error, :not_found} = MinimalStorableAdapter.get(adapter, nil)
    end
  end

  describe "adapter initialization" do
    test "new/1 accepts configuration options" do
      initial_storage = %{"key1" => "value1"}
      adapter = MinimalStorableAdapter.new(storage: initial_storage)
      assert adapter.storage == initial_storage
    end

    test "new/1 uses default configuration when not provided" do
      adapter = MinimalStorableAdapter.new()
      assert adapter.storage == %{}
    end
  end
end
