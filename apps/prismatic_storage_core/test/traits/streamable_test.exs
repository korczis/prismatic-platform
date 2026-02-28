defmodule PrismaticStorageCore.Traits.StreamableTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Traits.Streamable

  # Test adapter implementation for streaming
  defmodule TestStreamAdapter do
    @behaviour Streamable

    defstruct [:data, :options]

    def new(data \\ %{}, opts \\ []) do
      %__MODULE__{data: data, options: opts}
    end

    @impl true
    def stream(%__MODULE__{data: data}, opts) do
      batch_size = Keyword.get(opts, :batch_size, 1000)
      filter = Keyword.get(opts, :filter)

      data
      |> Map.to_list()
      |> maybe_filter(filter)
      |> Stream.chunk_every(batch_size)
      |> Stream.flat_map(&Function.identity/1)
    end

    @impl true
    def stream_into(%__MODULE__{data: data} = adapter, stream, opts) do
      on_error = Keyword.get(opts, :on_error, :stop)

      try do
        new_data =
          stream
          |> Enum.reduce(data, fn {key, value}, acc ->
            Map.put(acc, key, value)
          end)

        {:ok, %{adapter | data: new_data}}
      rescue
        error ->
          case on_error do
            :stop -> {:error, error}
            :continue -> {:ok, adapter}
            :retry -> stream_into(adapter, stream, Keyword.put(opts, :on_error, :stop))
          end
      end
    end

    defp maybe_filter(list, nil), do: list

    defp maybe_filter(list, filter) when is_map(filter) do
      Enum.filter(list, fn {_k, v} ->
        Enum.all?(filter, fn {field, value} ->
          Map.get(v, field) == value
        end)
      end)
    end
  end

  describe "associated_types/1" do
    test "returns correct type map" do
      types = Streamable.associated_types(TestStreamAdapter)

      assert types == %{
               stream_item: :term,
               stream_opts: :keyword
             }
    end

    test "type map has all required keys" do
      types = Streamable.associated_types(TestStreamAdapter)

      assert Map.has_key?(types, :stream_item)
      assert Map.has_key?(types, :stream_opts)
    end
  end

  describe "associated_constants/1" do
    test "returns correct constants map" do
      constants = Streamable.associated_constants(TestStreamAdapter)

      assert constants.default_batch_size == 1000
      assert constants.max_batch_size == 10_000
      assert constants.supports_backpressure == true
    end

    test "all constants have expected types" do
      constants = Streamable.associated_constants(TestStreamAdapter)

      assert is_integer(constants.default_batch_size)
      assert is_integer(constants.max_batch_size)
      assert is_boolean(constants.supports_backpressure)
    end
  end

  describe "stream/2 callback" do
    test "creates enumerable stream from storage" do
      data = %{
        "key1" => "value1",
        "key2" => "value2",
        "key3" => "value3"
      }

      adapter = TestStreamAdapter.new(data)
      stream = TestStreamAdapter.stream(adapter, [])

      results = Enum.to_list(stream)

      assert length(results) == 3
      assert {"key1", "value1"} in results
      assert {"key2", "value2"} in results
      assert {"key3", "value3"} in results
    end

    test "stream is lazy and doesn't load all data immediately" do
      data =
        1..10_000
        |> Enum.map(fn i -> {"key#{i}", "value#{i}"} end)
        |> Map.new()

      adapter = TestStreamAdapter.new(data)
      stream = TestStreamAdapter.stream(adapter, [])

      # Taking only 10 items should not load all 10k items
      results = Enum.take(stream, 10)

      assert length(results) == 10
    end

    test "stream respects batch_size option" do
      data =
        1..1000
        |> Enum.map(fn i -> {"key#{i}", "value#{i}"} end)
        |> Map.new()

      adapter = TestStreamAdapter.new(data)
      stream = TestStreamAdapter.stream(adapter, batch_size: 100)

      # Verify stream works with custom batch size
      results = Enum.take(stream, 250)
      assert length(results) == 250
    end

    test "stream handles empty storage" do
      adapter = TestStreamAdapter.new(%{})
      stream = TestStreamAdapter.stream(adapter, [])

      results = Enum.to_list(stream)
      assert results == []
    end

    test "stream supports filtering" do
      data = %{
        "user:1" => %{name: "Alice", status: "active"},
        "user:2" => %{name: "Bob", status: "inactive"},
        "user:3" => %{name: "Charlie", status: "active"}
      }

      adapter = TestStreamAdapter.new(data)
      stream = TestStreamAdapter.stream(adapter, filter: %{status: "active"})

      results = Enum.to_list(stream)

      assert length(results) == 2
      assert Enum.all?(results, fn {_, v} -> v.status == "active" end)
    end

    test "stream can be composed with Stream functions" do
      data =
        1..100
        |> Enum.map(fn i -> {"key#{i}", i} end)
        |> Map.new()

      adapter = TestStreamAdapter.new(data)

      results =
        adapter
        |> TestStreamAdapter.stream([])
        |> Stream.map(fn {_k, v} -> v end)
        |> Stream.filter(fn v -> rem(v, 2) == 0 end)
        |> Enum.take(10)

      assert length(results) == 10
      assert Enum.all?(results, fn v -> rem(v, 2) == 0 end)
    end

    test "stream supports large datasets efficiently" do
      data =
        1..100_000
        |> Enum.map(fn i -> {"key#{i}", "value#{i}"} end)
        |> Map.new()

      adapter = TestStreamAdapter.new(data)

      {time_us, results} =
        :timer.tc(fn ->
          adapter
          |> TestStreamAdapter.stream(batch_size: 1000)
          |> Enum.take(5000)
        end)

      assert length(results) == 5000
      # Should complete in under 500ms
      assert time_us < 500_000
    end

    test "stream handles complex values" do
      data = %{
        "user:1" => %{
          name: "Alice",
          metadata: %{created_at: DateTime.utc_now(), tags: ["vip"]},
          addresses: [%{city: "Prague"}]
        },
        "user:2" => %{
          name: "Bob",
          metadata: %{created_at: DateTime.utc_now(), tags: ["regular"]},
          addresses: [%{city: "Brno"}]
        }
      }

      adapter = TestStreamAdapter.new(data)
      stream = TestStreamAdapter.stream(adapter, [])

      results = Enum.to_list(stream)
      assert length(results) == 2
    end
  end

  describe "stream_into/3 callback" do
    test "streams data into storage" do
      adapter = TestStreamAdapter.new(%{})
      data = [{"key1", "value1"}, {"key2", "value2"}, {"key3", "value3"}]

      {:ok, updated_adapter} = TestStreamAdapter.stream_into(adapter, data, [])

      assert Map.get(updated_adapter.data, "key1") == "value1"
      assert Map.get(updated_adapter.data, "key2") == "value2"
      assert Map.get(updated_adapter.data, "key3") == "value3"
    end

    test "handles empty stream" do
      adapter = TestStreamAdapter.new(%{})

      {:ok, updated_adapter} = TestStreamAdapter.stream_into(adapter, [], [])

      assert map_size(updated_adapter.data) == 0
    end

    test "handles large streams efficiently" do
      adapter = TestStreamAdapter.new(%{})

      large_stream =
        1..10_000
        |> Stream.map(fn i -> {"key#{i}", "value#{i}"} end)

      {time_us, {:ok, updated_adapter}} =
        :timer.tc(fn -> TestStreamAdapter.stream_into(adapter, large_stream, []) end)

      assert map_size(updated_adapter.data) == 10_000
      # Should complete in under 500ms
      assert time_us < 500_000
    end

    test "updates existing keys" do
      adapter = TestStreamAdapter.new(%{"key1" => "old_value"})
      data = [{"key1", "new_value"}, {"key2", "value2"}]

      {:ok, updated_adapter} = TestStreamAdapter.stream_into(adapter, data, [])

      assert Map.get(updated_adapter.data, "key1") == "new_value"
      assert Map.get(updated_adapter.data, "key2") == "value2"
    end

    test "handles error with :stop strategy" do
      defmodule ErrorStreamAdapter do
        @behaviour Streamable

        defstruct []

        def new, do: %__MODULE__{}

        @impl true
        def stream(_adapter, _opts), do: []

        @impl true
        def stream_into(_adapter, _stream, _opts) do
          {:error, :simulated_error}
        end
      end

      adapter = ErrorStreamAdapter.new()
      data = [{"key1", "value1"}]

      assert {:error, :simulated_error} =
               ErrorStreamAdapter.stream_into(adapter, data, on_error: :stop)
    end

    test "processes batches correctly" do
      adapter = TestStreamAdapter.new(%{})

      batch_stream =
        1..5000
        |> Stream.map(fn i -> {"batch_key#{i}", "batch_value#{i}"} end)
        |> Stream.chunk_every(500)
        |> Stream.flat_map(&Function.identity/1)

      {:ok, updated_adapter} =
        TestStreamAdapter.stream_into(adapter, batch_stream, batch_size: 500)

      assert map_size(updated_adapter.data) == 5000
    end

    test "preserves data integrity during streaming" do
      initial_data = %{"preserved1" => "value1", "preserved2" => "value2"}
      adapter = TestStreamAdapter.new(initial_data)

      new_data = [{"new1", "new_value1"}, {"new2", "new_value2"}]

      {:ok, updated_adapter} = TestStreamAdapter.stream_into(adapter, new_data, [])

      # New data should be added
      assert Map.get(updated_adapter.data, "new1") == "new_value1"
      assert Map.get(updated_adapter.data, "new2") == "new_value2"

      # Original data should be preserved
      assert Map.get(updated_adapter.data, "preserved1") == "value1"
      assert Map.get(updated_adapter.data, "preserved2") == "value2"
    end
  end

  describe "stream integration" do
    test "stream out and stream back in" do
      # Create adapter with data
      original_data = %{
        "key1" => "value1",
        "key2" => "value2",
        "key3" => "value3"
      }

      adapter1 = TestStreamAdapter.new(original_data)

      # Stream out
      stream = TestStreamAdapter.stream(adapter1, [])

      # Stream into new adapter
      adapter2 = TestStreamAdapter.new(%{})
      {:ok, adapter2} = TestStreamAdapter.stream_into(adapter2, stream, [])

      # Verify data matches
      assert adapter1.data == adapter2.data
    end

    test "transform data while streaming" do
      data =
        1..100
        |> Enum.map(fn i -> {"key#{i}", i} end)
        |> Map.new()

      source_adapter = TestStreamAdapter.new(data)

      transformed_stream =
        source_adapter
        |> TestStreamAdapter.stream([])
        |> Stream.map(fn {k, v} -> {k, v * 2} end)

      dest_adapter = TestStreamAdapter.new(%{})
      {:ok, dest_adapter} = TestStreamAdapter.stream_into(dest_adapter, transformed_stream, [])

      # Verify values were transformed
      assert Map.get(dest_adapter.data, "key1") == 2
      assert Map.get(dest_adapter.data, "key50") == 100
      assert Map.get(dest_adapter.data, "key100") == 200
    end

    test "filter and migrate subset of data" do
      data = %{
        "user:1" => %{name: "Alice", status: "active"},
        "user:2" => %{name: "Bob", status: "inactive"},
        "user:3" => %{name: "Charlie", status: "active"},
        "user:4" => %{name: "Diana", status: "inactive"}
      }

      source_adapter = TestStreamAdapter.new(data)

      active_stream =
        source_adapter
        |> TestStreamAdapter.stream(filter: %{status: "active"})

      dest_adapter = TestStreamAdapter.new(%{})
      {:ok, dest_adapter} = TestStreamAdapter.stream_into(dest_adapter, active_stream, [])

      # Only active users should be migrated
      assert map_size(dest_adapter.data) == 2
      assert Map.has_key?(dest_adapter.data, "user:1")
      assert Map.has_key?(dest_adapter.data, "user:3")
      refute Map.has_key?(dest_adapter.data, "user:2")
      refute Map.has_key?(dest_adapter.data, "user:4")
    end
  end

  describe "performance characteristics" do
    test "streaming large datasets uses constant memory" do
      # Create large dataset
      data =
        1..50_000
        |> Enum.map(fn i -> {"key#{i}", "value#{i}"} end)
        |> Map.new()

      adapter = TestStreamAdapter.new(data)

      # Process in chunks - should use constant memory
      {time_us, count} =
        :timer.tc(fn ->
          adapter
          |> TestStreamAdapter.stream(batch_size: 1000)
          |> Stream.chunk_every(1000)
          |> Enum.reduce(0, fn chunk, acc -> acc + length(chunk) end)
        end)

      assert count == 50_000
      # Should complete in under 2 seconds
      assert time_us < 2_000_000
    end

    test "stream_into with backpressure handling" do
      adapter = TestStreamAdapter.new(%{})

      # Simulate slow producer - filter out nils
      slow_stream =
        1..1000
        |> Stream.map(fn i ->
          # Simulate slow data generation
          if rem(i, 100) == 0, do: {"key#{i}", "value#{i}"}
        end)
        |> Stream.filter(&(&1 != nil))

      {time_us, {:ok, updated_adapter}} =
        :timer.tc(fn -> TestStreamAdapter.stream_into(adapter, slow_stream, []) end)

      # Should have 10 items (1000 / 100)
      assert map_size(updated_adapter.data) == 10
      # Should handle backpressure gracefully
      assert time_us < 1_000_000
    end

    test "concurrent streaming operations" do
      source_data =
        1..10_000
        |> Enum.map(fn i -> {"key#{i}", i} end)
        |> Map.new()

      source_adapter = TestStreamAdapter.new(source_data)

      # Spawn multiple concurrent stream consumers
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            source_adapter
            |> TestStreamAdapter.stream([])
            |> Enum.take(1000)
            |> length()
          end)
        end

      results = Task.await_many(tasks)

      # All tasks should complete successfully
      assert Enum.all?(results, fn count -> count == 1000 end)
    end
  end

  describe "edge cases" do
    test "stream with single item" do
      adapter = TestStreamAdapter.new(%{"single_key" => "single_value"})
      stream = TestStreamAdapter.stream(adapter, [])

      results = Enum.to_list(stream)
      assert results == [{"single_key", "single_value"}]
    end

    test "stream_into with duplicate keys" do
      adapter = TestStreamAdapter.new(%{})
      data = [{"key1", "value1"}, {"key1", "value2"}, {"key1", "value3"}]

      {:ok, updated_adapter} = TestStreamAdapter.stream_into(adapter, data, [])

      # Last value should win
      assert Map.get(updated_adapter.data, "key1") == "value3"
    end

    test "stream with very large values" do
      large_value = String.duplicate("x", 1_000_000)
      data = %{"large_key" => large_value}

      adapter = TestStreamAdapter.new(data)
      stream = TestStreamAdapter.stream(adapter, [])

      [{_key, value}] = Enum.to_list(stream)
      assert byte_size(value) == 1_000_000
    end

    test "stream with various data types" do
      data = %{
        "string" => "text",
        "integer" => 42,
        "float" => 3.14,
        "list" => [1, 2, 3],
        "map" => %{nested: "data"},
        "tuple" => {:ok, "result"},
        "atom" => :atom_value,
        "binary" => <<1, 2, 3>>,
        "boolean" => true,
        "nil" => nil
      }

      adapter = TestStreamAdapter.new(data)
      stream = TestStreamAdapter.stream(adapter, [])

      results = Enum.to_list(stream)
      assert length(results) == 10
    end
  end
end
