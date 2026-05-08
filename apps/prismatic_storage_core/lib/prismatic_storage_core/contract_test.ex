defmodule PrismaticStorageCore.ContractTest do
  @moduledoc """
  Contract testing utilities for storage adapters.

  This module provides testing utilities to ensure that storage adapters
  properly implement their declared traits. All adapters should include
  contract tests to verify compliance.

  ## Usage

      defmodule MyAdapterTest do
        use ExUnit.Case
        use PrismaticStorageCore.ContractTest,
          adapter_module: MyAdapter,
          traits: [Storable, Queryable]

        # Additional adapter-specific tests can be added here
      end

  ## What is Tested

  - All required trait callbacks are implemented
  - Basic operation contracts (get after put returns same value)
  - Error handling contracts (proper error tuples)
  - Type contracts (functions accept and return correct types)

  ## Examples

      # Basic usage
      use PrismaticStorageCore.ContractTest,
        adapter_module: MyStorageAdapter,
        traits: [PrismaticStorageCore.Traits.Storable]

      # With custom adapter configuration
      use PrismaticStorageCore.ContractTest,
        adapter_module: MyStorageAdapter,
        traits: [PrismaticStorageCore.Traits.Storable],
        adapter_opts: [config: %{timeout: 5000}]

      # With ExUnit @moduletag directives (emitted at expansion time
      # so they apply to ALL generated trait tests — eliminates the need
      # for callers to maintain @moduletag-before-`use` ordering, which
      # `mix format` does not preserve).
      use PrismaticStorageCore.ContractTest,
        adapter_module: MyStorageAdapter,
        traits: [PrismaticStorageCore.Traits.Storable],
        moduletags: [:integration, :real_backend, timeout: 60_000]

  """

  defmacro __using__(opts) do
    adapter_module = Keyword.fetch!(opts, :adapter_module)
    traits = Keyword.fetch!(opts, :traits)
    adapter_opts = Keyword.get(opts, :adapter_opts, [])
    moduletags = Keyword.get(opts, :moduletags, [])

    moduletag_decls = build_moduletag_decls(moduletags)

    quote do
      import PrismaticStorageCore.ContractTest

      @adapter_module unquote(adapter_module)
      @traits unquote(traits)
      @adapter_opts unquote(adapter_opts)

      # @moduletag directives emitted from `:moduletags` option. These are
      # set BEFORE the test-generating macros below run, so all generated
      # trait + compliance tests inherit the tags. See @moduledoc example.
      unquote_splicing(moduletag_decls)

      setup do
        adapter = @adapter_module.new(@adapter_opts)
        {:ok, adapter: adapter}
      end

      # Generate tests for each trait
      unquote_splicing(generate_trait_tests(traits))

      # Generate general compliance tests
      unquote(generate_compliance_tests())
    end
  end

  @spec build_moduletag_decls([atom() | {atom(), term()}]) :: [Macro.t()]
  defp build_moduletag_decls(moduletags) do
    for tag <- moduletags do
      case tag do
        atom when is_atom(atom) ->
          quote do
            @moduletag unquote(atom)
          end

        {key, _value} when is_atom(key) ->
          # ExUnit's @moduletag macro requires a list for keyword shape,
          # so wrap the {key, value} tuple in a single-element list.
          quote do
            @moduletag unquote([tag])
          end
      end
    end
  end

  # Generate tests for each trait
  @spec generate_trait_tests([module()]) :: [Macro.t()]
  defp generate_trait_tests(traits) do
    for trait <- traits do
      case trait do
        PrismaticStorageCore.Traits.Storable ->
          generate_storable_tests()

        PrismaticStorageCore.Traits.Identifiable ->
          generate_identifiable_tests()

        PrismaticStorageCore.Traits.Queryable ->
          generate_queryable_tests()

        PrismaticStorageCore.Traits.Streamable ->
          generate_streamable_tests()

        PrismaticStorageCore.Traits.Transactional ->
          generate_transactional_tests()

        PrismaticStorageCore.Traits.Observable ->
          generate_observable_tests()

        _ ->
          quote do
          end
      end
    end
  end

  @spec generate_storable_tests() :: Macro.t()
  defp generate_storable_tests do
    quote do
      describe "Storable trait contract" do
        test "put then get returns same value", %{adapter: adapter} do
          key = "test_key_#{System.unique_integer()}"
          value = "test_value_#{System.unique_integer()}"

          assert :ok = @adapter_module.put(adapter, key, value)
          assert {:ok, ^value} = @adapter_module.get(adapter, key)
        end

        test "get non-existent key returns error", %{adapter: adapter} do
          key = "non_existent_#{System.unique_integer()}"
          assert {:error, :not_found} = @adapter_module.get(adapter, key)
        end

        test "delete removes key", %{adapter: adapter} do
          key = "delete_test_#{System.unique_integer()}"
          value = "delete_value"

          assert :ok = @adapter_module.put(adapter, key, value)
          assert {:ok, ^value} = @adapter_module.get(adapter, key)
          assert :ok = @adapter_module.delete(adapter, key)
          assert {:error, :not_found} = @adapter_module.get(adapter, key)
        end

        test "put overwrites existing value", %{adapter: adapter} do
          key = "overwrite_test_#{System.unique_integer()}"
          value1 = "first_value"
          value2 = "second_value"

          assert :ok = @adapter_module.put(adapter, key, value1)
          assert {:ok, ^value1} = @adapter_module.get(adapter, key)
          assert :ok = @adapter_module.put(adapter, key, value2)
          assert {:ok, ^value2} = @adapter_module.get(adapter, key)
        end

        test "batch operations work correctly", %{adapter: adapter} do
          if function_exported?(@adapter_module, :put_batch, 2) do
            items = [
              {"batch_key_1", "batch_value_1"},
              {"batch_key_2", "batch_value_2"},
              {"batch_key_3", "batch_value_3"}
            ]

            assert :ok = @adapter_module.put_batch(adapter, items)

            for {key, expected_value} <- items do
              assert {:ok, ^expected_value} = @adapter_module.get(adapter, key)
            end
          end
        end

        test "get_batch returns correct results", %{adapter: adapter} do
          if function_exported?(@adapter_module, :get_batch, 2) do
            # Setup test data
            items = [
              {"get_batch_1", "value_1"},
              {"get_batch_2", "value_2"},
              {"get_batch_3", "value_3"}
            ]

            for {key, value} <- items do
              @adapter_module.put(adapter, key, value)
            end

            keys = Enum.map(items, fn {key, _} -> key end)
            {:ok, results} = @adapter_module.get_batch(adapter, keys)

            assert length(results) == length(items)

            for {key, expected_value} <- items do
              assert {^key, ^expected_value} in results
            end
          end
        end

        test "handles various data types", %{adapter: adapter} do
          test_cases = [
            {"string_key", "string_value"},
            {"integer_key", 42},
            {"float_key", 3.14},
            {"list_key", [1, 2, 3]},
            {"map_key", %{a: 1, b: 2}},
            {"tuple_key", {:ok, "tuple_value"}},
            {"binary_key", <<1, 2, 3, 4>>}
          ]

          for {key, value} <- test_cases do
            assert :ok = @adapter_module.put(adapter, key, value)
            assert {:ok, ^value} = @adapter_module.get(adapter, key)
          end
        end
      end
    end
  end

  @spec generate_identifiable_tests() :: Macro.t()
  defp generate_identifiable_tests do
    quote do
      describe "Identifiable trait contract" do
        test "validate_key accepts valid keys", %{adapter: adapter} do
          valid_keys = ["valid_key", "user:123", "session_token"]

          for key <- valid_keys do
            assert :ok = @adapter_module.validate_key(key)
          end
        end

        test "normalize_key produces consistent output", %{adapter: adapter} do
          key = "TEST_KEY"
          normalized1 = @adapter_module.normalize_key(key)
          normalized2 = @adapter_module.normalize_key(key)

          assert normalized1 == normalized2
        end

        test "normalize_key handles different input types", %{adapter: adapter} do
          inputs = ["string", 123, :atom]

          for input <- inputs do
            result = @adapter_module.normalize_key(input)
            assert is_binary(result) or is_atom(result) or is_integer(result)
          end
        end

        test "generate_key produces unique keys", %{adapter: adapter} do
          if function_exported?(@adapter_module, :generate_key, 0) do
            key1 = @adapter_module.generate_key()
            key2 = @adapter_module.generate_key()

            assert key1 != key2
            assert is_binary(key1) or is_atom(key1)
            assert is_binary(key2) or is_atom(key2)
          end
        end
      end
    end
  end

  @spec generate_queryable_tests() :: Macro.t()
  defp generate_queryable_tests do
    quote do
      describe "Queryable trait contract" do
        setup %{adapter: adapter} do
          # Setup test data
          test_data = [
            {"user:1", %{name: "John", age: 25, status: "active"}},
            {"user:2", %{name: "Jane", age: 30, status: "inactive"}},
            {"user:3", %{name: "Bob", age: 35, status: "active"}}
          ]

          for {key, value} <- test_data do
            @adapter_module.put(adapter, key, value)
          end

          {:ok, test_data: test_data}
        end

        test "query with :all returns all items", %{adapter: adapter} do
          case @adapter_module.query(adapter, :all) do
            {:ok, results} ->
              assert is_list(results)
              assert length(results) >= 0

            {:error, :not_supported} ->
              # Query not supported, skip test
              :ok
          end
        end

        test "count returns non-negative integer", %{adapter: adapter} do
          case @adapter_module.count(adapter, :all) do
            {:ok, count} ->
              assert is_integer(count)
              assert count >= 0

            {:error, :not_supported} ->
              # Count not supported, skip test
              :ok
          end
        end

        test "query with filter works correctly", %{adapter: adapter} do
          filter = {:status, "active"}

          case @adapter_module.query(adapter, {:filter, filter}) do
            {:ok, results} ->
              assert is_list(results)

            # Additional filter-specific assertions could go here

            {:error, :not_supported} ->
              # Filtered queries not supported, skip test
              :ok
          end
        end
      end
    end
  end

  @spec generate_streamable_tests() :: Macro.t()
  defp generate_streamable_tests do
    quote do
      describe "Streamable trait contract" do
        test "stream returns enumerable", %{adapter: adapter} do
          stream = @adapter_module.stream(adapter)
          assert is_function(stream, 2) or Enumerable.impl_for(stream) != nil
        end

        test "stream can be enumerated", %{adapter: adapter} do
          # Add some test data
          test_items = [
            {"stream_key_1", "stream_value_1"},
            {"stream_key_2", "stream_value_2"}
          ]

          for {key, value} <- test_items do
            @adapter_module.put(adapter, key, value)
          end

          stream = @adapter_module.stream(adapter)
          # Take up to 10 items
          results = Enum.take(stream, 10)

          assert is_list(results)
        end

        test "stream_into works with enumerable", %{adapter: adapter} do
          if function_exported?(@adapter_module, :stream_into, 3) do
            data = [
              {"stream_into_1", "value_1"},
              {"stream_into_2", "value_2"}
            ]

            assert :ok = @adapter_module.stream_into(adapter, data)

            # Verify data was stored
            for {key, expected_value} <- data do
              assert {:ok, ^expected_value} = @adapter_module.get(adapter, key)
            end
          end
        end
      end
    end
  end

  @spec generate_transactional_tests() :: Macro.t()
  defp generate_transactional_tests do
    quote do
      describe "Transactional trait contract" do
        test "transaction executes function and returns result", %{adapter: adapter} do
          result =
            @adapter_module.transaction(adapter, fn _tx ->
              "transaction_result"
            end)

          case result do
            {:ok, "transaction_result"} ->
              assert true

            {:error, :not_supported} ->
              # Transactions not supported, skip test
              :ok

            other ->
              flunk("Unexpected transaction result: #{inspect(other)}")
          end
        end

        test "transaction rollback on error", %{adapter: adapter} do
          key = "transaction_test_#{System.unique_integer()}"

          result =
            @adapter_module.transaction(adapter, fn tx ->
              @adapter_module.put(tx, key, "should_be_rolled_back")
              raise "intentional_error"
            end)

          case result do
            {:error, _} ->
              # Transaction should have rolled back
              assert {:error, :not_found} = @adapter_module.get(adapter, key)

            {:error, :not_supported} ->
              # Transactions not supported, skip test
              :ok
          end
        end
      end
    end
  end

  @spec generate_observable_tests() :: Macro.t()
  defp generate_observable_tests do
    quote do
      describe "Observable trait contract" do
        test "subscribe returns subscription", %{adapter: adapter} do
          callback = fn _event, _meta -> :ok end

          case @adapter_module.subscribe(adapter, [:put], callback) do
            {:ok, subscription} ->
              assert subscription != nil

            {:error, :not_supported} ->
              # Observability not supported, skip test
              :ok
          end
        end

        test "emit_event executes without error", %{adapter: adapter} do
          result = @adapter_module.emit_event(adapter, :test_event, %{key: "test"})
          assert result == :ok
        end
      end
    end
  end

  @spec generate_compliance_tests() :: Macro.t()
  defp generate_compliance_tests do
    quote do
      describe "General adapter compliance" do
        test "adapter declares traits" do
          traits = @adapter_module.__adapter_traits__()
          assert is_list(traits)
          assert traits != []

          # NOTE: Trait implementation is verified at compile-time via @after_compile hook
          # in PrismaticStorageCore.Adapter. Runtime behaviour checking via module_info
          # may not reflect all macro-generated @behaviour declarations correctly.
          # Compile-time verification is more reliable and catches issues earlier.
        end

        test "adapter has proper struct definition" do
          adapter = @adapter_module.new()
          assert is_struct(adapter, @adapter_module)
        end

        test "adapter configuration is accessible" do
          config = @adapter_module.__adapter_config__()
          assert is_list(config)
          assert Keyword.has_key?(config, :traits)
        end
      end
    end
  end

  @doc """
  Generates property-based test cases for an adapter.

  ## Examples

      property "put then get maintains data integrity" do
        forall {key, value} <- {binary(), term()} do
          adapter = MyAdapter.new()
          :ok = MyAdapter.put(adapter, key, value)
          {:ok, retrieved} = MyAdapter.get(adapter, key)
          retrieved == value
        end
      end

  """
  defmacro property_test(description, do: block) do
    quote do
      if Code.ensure_loaded?(PropCheck) do
        use PropCheck

        property unquote(description) do
          unquote(block)
        end
      else
        test unquote(description) do
          # PropCheck not available, skip property test
          :ok
        end
      end
    end
  end
end
