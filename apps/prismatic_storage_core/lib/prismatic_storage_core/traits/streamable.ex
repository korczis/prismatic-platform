defmodule PrismaticStorageCore.Traits.Streamable do
  @moduledoc """
  Streaming operations trait for handling large datasets.

  This trait provides streaming capabilities for processing large amounts of data
  without loading everything into memory at once. It implements backpressure
  handling and efficient memory usage patterns.

  ## Examples

      defmodule MyAdapter do
        @behaviour PrismaticStorageCore.Traits.Streamable

        def stream(adapter, _opts \\\\ []) do
          Stream.resource(
            fn -> start_stream(adapter, opts) end,
            fn state -> next_batch(state) end,
            fn state -> cleanup_stream(state) end
          )
        end

        def stream_into(adapter, stream, _opts \\\\ []) do
          stream
          |> Stream.chunk_every(1000)
          |> Enum.each(&batch_insert(adapter, &1))
        end
      end

  ## Doctests

      iex> defmodule TestStreamableAdapter do
      ...>   @behaviour PrismaticStorageCore.Traits.Streamable
      ...>   defstruct [:data]
      ...>
      ...>   def new do
      ...>     data = %{"key1" => "value1", "key2" => "value2"}
      ...>     %__MODULE__{data: data}
      ...>   end
      ...>
      ...>   def stream(%__MODULE__{data: data}, _opts) do
      ...>     data |> Enum.to_list() |> Stream.from_list()
      ...>   end
      ...>
      ...>   def stream_into(_adapter, stream, _opts) do
      ...>     count = Enum.count(stream)
      ...>     {:ok, count}
      ...>   end
      ...> end
      iex> adapter = TestStreamableAdapter.new()
      iex> stream = TestStreamableAdapter.stream(adapter, [])
      iex> stream |> Enum.take(2) |> length()
      2
      iex> data_stream = [{"new_key1", "new_value1"}, {"new_key2", "new_value2"}]
      iex> {:ok, count} = TestStreamableAdapter.stream_into(adapter, data_stream, [])
      iex> count
      2

  """

  @type adapter :: term()
  @type stream_opts :: keyword()
  @type error :: term()

  @doc """
  Creates a stream for reading data from storage.

  Returns an Enumerable that can be used with Stream functions.
  The stream should handle large datasets efficiently with proper
  memory management and backpressure.

  ## Options

  - `:batch_size` - Number of items to fetch in each batch (default: 1000)
  - `:timeout` - Timeout for each batch operation (default: 5000ms)
  - `:filter` - Optional filter to apply to the stream

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> stream = MyAdapter.stream(adapter, batch_size: 100)
      iex> stream |> Enum.take(5)
      [{"key1", "value1"}, {"key2", "value2"}, {"key3", "value3"}, {"key4", "value4"}, {"key5", "value5"}]

      iex> stream = MyAdapter.stream(adapter, filter: %{status: "active"})
      iex> active_items = stream |> Enum.to_list()

  """
  @callback stream(adapter(), stream_opts()) :: Enumerable.t()

  @doc """
  Streams data into storage from an enumerable.

  Consumes data from the enumerable and stores it efficiently,
  typically using batch operations for performance.

  ## Options

  - `:batch_size` - Number of items to process in each batch (default: 1000)
  - `:timeout` - Timeout for each batch operation (default: 5000ms)
  - `:on_error` - Error handling strategy (:stop, :continue, :retry)

  ## Examples

      iex> adapter = %MyAdapter{}
      iex> data = [{"key1", "value1"}, {"key2", "value2"}]
      iex> MyAdapter.stream_into(adapter, data)
      :ok

      iex> large_stream = 1..10_000 |> Stream.map(&{"key\#{&1}", "value\#{&1}"})
      iex> MyAdapter.stream_into(adapter, large_stream, batch_size: 100)
      :ok

  """
  @callback stream_into(adapter(), Enumerable.t(), stream_opts()) :: :ok | {:error, error()}

  @optional_callbacks stream_into: 3

  @doc """
  Returns the associated types for this trait.

  ## Examples

      iex> PrismaticStorageCore.Traits.Streamable.associated_types(MyAdapter)
      %{stream_item: :term, stream_opts: :keyword}

  """
  @spec associated_types(module()) :: map()
  def associated_types(_adapter_module) do
    %{
      stream_item: :term,
      stream_opts: :keyword
    }
  end

  @doc """
  Returns the associated constants for this trait.

  ## Examples

      iex> PrismaticStorageCore.Traits.Streamable.associated_constants(MyAdapter)
      %{default_batch_size: 1000, max_batch_size: 10000, supports_backpressure: true}

  """
  @spec associated_constants(module()) :: map()
  def associated_constants(_adapter_module) do
    %{
      default_batch_size: 1000,
      max_batch_size: 10_000,
      supports_backpressure: true
    }
  end
end
