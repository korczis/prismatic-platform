defmodule PrismaticStorageCore.Adapter do
  @moduledoc """
  Adapter macro for implementing storage adapters with trait verification.

  This module provides a macro that can be used to implement storage adapters
  with compile-time trait verification and automatic protocol implementations.

  ## Usage

      defmodule MyStorageAdapter do
        use PrismaticStorageCore.Adapter,
          traits: [Storable, Identifiable, Queryable]

        # Implement required trait functions
        def get(adapter, key), do: # implementation
        def put(adapter, key, value), do: # implementation
        # ... etc
      end

  ## Compile-time Verification

  The macro will verify at compile time that all required trait functions
  are implemented. Missing implementations will result in compilation errors.

  ## Examples

      iex> defmodule ExampleAdapter do
      ...>   use PrismaticStorageCore.Adapter,
      ...>     traits: [PrismaticStorageCore.Traits.Storable]
      ...>
      ...>   defstruct [:config, :state]
      ...>
      ...>   def new(opts) do
      ...>     %__MODULE__{
      ...>       config: Keyword.get(opts, :config, %{}),
      ...>       state: %{}
      ...>     }
      ...>   end
      ...>
      ...>   def get(_adapter, key) do
      ...>     {:ok, "value_for_\#{key}"}
      ...>   end
      ...>
      ...>   def put(_adapter, _key, _value) do
      ...>     :ok
      ...>   end
      ...>
      ...>   def delete(_adapter, _key) do
      ...>     :ok
      ...>   end
      ...> end
      iex> adapter = ExampleAdapter.new([])
      iex> is_struct(adapter, ExampleAdapter)
      true

  """

  @doc """
  Use this macro to implement a storage adapter.

  ## Options

  - `:traits` - List of traits this adapter implements (required)
  - `:verify_at_compile_time` - Whether to verify traits at compile time (default: true)

  ## Examples

      use PrismaticStorageCore.Adapter,
        traits: [Storable, Queryable],
        verify_at_compile_time: true

  """
  defmacro __using__(opts) do
    traits = Keyword.get(opts, :traits, [])
    verify_at_compile_time = Keyword.get(opts, :verify_at_compile_time, true)

    quote do
      # Import all specified traits as behaviours
      unquote_splicing(
        for trait <- traits do
          quote do
            @behaviour unquote(trait)
          end
        end
      )

      # Verify traits at compile time if requested
      if unquote(verify_at_compile_time) do
        @after_compile {PrismaticStorageCore.Adapter, :verify_implementation}
      end

      # Store trait information for runtime access
      def __adapter_traits__, do: unquote(traits)
      def __adapter_config__, do: unquote(opts)

      # ALWAYS inject all default implementations unconditionally
      # Modules can override what they need via defoverridable

      # Default Storable batch implementations
      def get_batch(adapter, keys, _opts \\ []) do
        results =
          keys
          |> Enum.map(fn key ->
            case get(adapter, key, []) do
              {:ok, value} -> {key, value}
              {:error, :not_found} -> nil
              {:error, error} -> throw({:error, error})
            end
          end)
          |> Enum.reject(&is_nil/1)

        {:ok, results}
      catch
        {:error, error} -> {:error, error}
      end

      def put_batch(adapter, items, _opts \\ []) do
        Enum.reduce_while(items, :ok, fn {key, value}, _acc ->
          case put(adapter, key, value, []) do
            :ok -> {:cont, :ok}
            error -> {:halt, error}
          end
        end)
      end

      def delete_batch(adapter, keys, _opts \\ []) do
        Enum.reduce_while(keys, :ok, fn key, _acc ->
          case delete(adapter, key, []) do
            :ok -> {:cont, :ok}
            error -> {:halt, error}
          end
        end)
      end

      # Default Identifiable implementation
      def generate_key do
        UUID.uuid4()
      end

      # Mark ALL default implementations as overridable
      defoverridable get_batch: 2,
                     get_batch: 3,
                     put_batch: 2,
                     put_batch: 3,
                     delete_batch: 2,
                     delete_batch: 3,
                     generate_key: 0
    end
  end

  @doc false
  @spec verify_implementation(Macro.Env.t(), binary()) :: :ok
  @doc """
  Verifies implementation given env and given  bytecode.

    iex> PrismaticStorageCore.Adapter.verify_implementation(arg_1, arg_1)
    result

    iex> PrismaticStorageCore.Adapter.verify_implementation(arg_2, arg_2)
    result

    iex> PrismaticStorageCore.Adapter.verify_implementation(arg_3, arg_3)
    result
  """
  def verify_implementation(env, _bytecode) do
    module = env.module
    traits = apply(module, :__adapter_traits__, [])

    for trait <- traits do
      verify_trait_implementation(module, trait)
    end
  end

  # NOTE: Trait generators (commented out - reference implementation only)
  # This code is intentionally kept as comments for documentation purposes.
  # Current trait system uses explicit behaviour implementation without code generation.
  # @trait_generators %{
  #   PrismaticStorageCore.Traits.Storable =>
  #     quote do
  #       # Default batch implementations using single operations
  #       def get_batch(adapter, keys, _opts \\ []) do
  #         results =
  #           keys
  #           |> Enum.map(fn key ->
  #             case get(adapter, key, []) do
  #               {:ok, value} -> {key, value}
  #               {:error, :not_found} -> nil
  #               {:error, error} -> throw({:error, error})
  #             end
  #           end)
  #           |> Enum.reject(&is_nil/1)
  #
  #         {:ok, results}
  #       catch
  #         {:error, error} -> {:error, error}
  #       end
  #
  #       def put_batch(adapter, items, _opts \\ []) do
  #         Enum.reduce_while(items, :ok, fn {key, value}, _acc ->
  #           case put(adapter, key, value, []) do
  #             :ok -> {:cont, :ok}
  #             error -> {:halt, error}
  #           end
  #         end)
  #       end
  #
  #       def delete_batch(adapter, keys, _opts \\ []) do
  #         Enum.reduce_while(keys, :ok, fn key, _acc ->
  #           case delete(adapter, key, []) do
  #             :ok -> {:cont, :ok}
  #             error -> {:halt, error}
  #           end
  #         end)
  #       end
  #
  #       defoverridable get_batch: 2,
  #                      get_batch: 3,
  #                      put_batch: 2,
  #                      put_batch: 3,
  #                      delete_batch: 2,
  #                      delete_batch: 3
  #     end,
  #   PrismaticStorageCore.Traits.Identifiable =>
  #     quote do
  #       def generate_key do
  #         UUID.uuid4()
  #       end
  #
  #       defoverridable generate_key: 0
  #     end,
  #   PrismaticStorageCore.Traits.Streamable =>
  #     quote do
  #       unless Module.defines?(__MODULE__, {:stream_into, 3}) do
  #         def stream_into(adapter, stream, opts \\ []) do
  #           batch_size = Keyword.get(opts, :batch_size, 1000)
  #
  #           stream
  #           |> Stream.chunk_every(batch_size)
  #           |> Enum.reduce_while(:ok, fn batch, _acc ->
  #             case put_batch(adapter, batch) do
  #               :ok -> {:cont, :ok}
  #               error -> {:halt, error}
  #             end
  #           end)
  #         end
  #       end
  #     end,
  #   PrismaticStorageCore.Traits.Transactional =>
  #     quote do
  #       unless Module.defines?(__MODULE__, {:begin_transaction, 2}) do
  #         def begin_transaction(_adapter, opts \\ []), do: {:error, :not_supported}
  #       end
  #
  #       unless Module.defines?(__MODULE__, {:commit_transaction, 1}) do
  #         def commit_transaction(_transaction), do: {:error, :not_supported}
  #       end
  #
  #       unless Module.defines?(__MODULE__, {:rollback_transaction, 1}) do
  #         def rollback_transaction(_transaction), do: {:error, :not_supported}
  #       end
  #     end,
  #   PrismaticStorageCore.Traits.Observable =>
  #     quote do
  #       unless Module.defines?(__MODULE__, {:unsubscribe, 2}) do
  #         def unsubscribe(_adapter, _subscription), do: :ok
  #       end
  #     end
  # }

  # NOTE: Helper functions (commented out - reference implementation only)
  # These would be used if trait generators were enabled.
  # # Generate default implementations for optional callbacks
  # @spec generate_default_implementations([module()]) :: [Macro.t()]
  # defp generate_default_implementations(traits) do
  #   traits
  #   |> Enum.map(fn trait ->
  #     Map.get(@trait_generators, trait, quote(do: nil))
  #   end)
  #   |> Enum.reject(&is_nil/1)
  # end

  # # Generate protocol implementations (placeholder for future use)
  # @spec generate_protocol_implementations([module()]) :: Macro.t()
  # defp generate_protocol_implementations(_traits) do
  #   quote do
  #     # Protocol implementations would go here
  #     # For now, this is a placeholder for future protocol-based dispatch
  #   end
  # end

  # Verify that a module properly implements a trait
  @spec verify_trait_implementation(module(), module()) :: :ok
  defp verify_trait_implementation(module, trait) do
    case trait do
      PrismaticStorageCore.Traits.Storable ->
        verify_callbacks(module, [
          {:get, 2},
          {:put, 3},
          {:delete, 2}
        ])

      PrismaticStorageCore.Traits.Identifiable ->
        verify_callbacks(module, [
          {:validate_key, 1},
          {:normalize_key, 1}
        ])

      PrismaticStorageCore.Traits.Queryable ->
        verify_callbacks(module, [
          {:query, 2},
          {:count, 2}
        ])

      PrismaticStorageCore.Traits.Streamable ->
        verify_callbacks(module, [
          {:stream, 2}
        ])

      PrismaticStorageCore.Traits.Transactional ->
        verify_callbacks(module, [
          {:transaction, 3}
        ])

      PrismaticStorageCore.Traits.Observable ->
        verify_callbacks(module, [
          {:subscribe, 3},
          {:emit_event, 3}
        ])

      _ ->
        :ok
    end
  end

  @spec verify_callbacks(module(), [{atom(), non_neg_integer()}]) :: :ok
  defp verify_callbacks(module, callbacks) do
    for {function, arity} <- callbacks do
      unless Module.defines?(module, {function, arity}) do
        raise CompileError,
          description: "#{module} must implement #{function}/#{arity} for trait compliance"
      end
    end
  end
end
