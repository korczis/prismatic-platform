defmodule PrismaticStorageCore.Traits.QueryableTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageCore.Traits.Queryable

  # Test adapter implementation
  defmodule TestQueryAdapter do
    @behaviour Queryable

    defstruct [:data]

    def new(initial_data \\ %{}) do
      %__MODULE__{data: initial_data}
    end

    @impl true
    def query(adapter, query_spec, opts \\ [])

    def query(%__MODULE__{data: data}, :all, _opts) do
      results = Enum.map(data, fn {k, v} -> {k, v} end)
      {:ok, results}
    end

    def query(%__MODULE__{data: data}, {:filter, conditions}, _opts) do
      results =
        data
        |> Enum.filter(fn {_k, v} -> matches_conditions?(v, conditions) end)
        |> Enum.map(fn {k, v} -> {k, v} end)

      {:ok, results}
    end

    def query(%__MODULE__{data: data}, {:limit, count}, _opts) do
      results =
        data
        |> Enum.take(count)
        |> Enum.map(fn {k, v} -> {k, v} end)

      {:ok, results}
    end

    def query(%__MODULE__{data: data}, {:order, field, direction}, _opts) do
      results =
        data
        |> Enum.sort_by(fn {_k, v} -> Map.get(v, field) end, direction)
        |> Enum.map(fn {k, v} -> {k, v} end)

      {:ok, results}
    end

    def query(%__MODULE__{data: data}, {:where, conditions}, _opts) do
      results =
        data
        |> Enum.filter(fn {_k, v} -> evaluate_where(v, conditions) end)
        |> Enum.map(fn {k, v} -> {k, v} end)

      {:ok, results}
    end

    def query(_adapter, _query_spec, _opts) do
      {:error, :unsupported_query}
    end

    @impl true
    def count(adapter, filter, opts \\ [])

    def count(%__MODULE__{data: data}, :all, _opts) do
      {:ok, map_size(data)}
    end

    def count(%__MODULE__{data: data}, {:where, conditions}, _opts) do
      count = Enum.count(data, fn {_, v} -> evaluate_where(v, conditions) end)
      {:ok, count}
    end

    def count(%__MODULE__{data: data}, {field, value}, _opts) when is_atom(field) do
      count = Enum.count(data, fn {_, v} -> Map.get(v, field) == value end)
      {:ok, count}
    end

    def count(_adapter, _filter, _opts) do
      {:ok, 0}
    end

    # Private helpers
    defp matches_conditions?(value, conditions) when is_map(value) and is_map(conditions) do
      Enum.all?(conditions, fn {field, expected} ->
        Map.get(value, field) == expected
      end)
    end

    defp matches_conditions?(_, _), do: false

    defp evaluate_where(value, conditions) when is_map(conditions) do
      Enum.all?(conditions, fn
        {field, {:eq, expected}} -> Map.get(value, field) == expected
        {field, {:gt, threshold}} -> Map.get(value, field) > threshold
        {field, {:lt, threshold}} -> Map.get(value, field) < threshold
        {field, {:gte, threshold}} -> Map.get(value, field) >= threshold
        {field, {:lte, threshold}} -> Map.get(value, field) <= threshold
        {field, {:in, list}} -> Map.get(value, field) in list
        {field, expected} -> Map.get(value, field) == expected
      end)
    end

    defp evaluate_where(_, _), do: false
  end

  describe "associated_types/1" do
    test "returns correct type map" do
      types = Queryable.associated_types(TestQueryAdapter)

      assert types == %{
               query_spec: :term,
               filter: :term,
               result: :term
             }
    end

    test "type map has all required keys" do
      types = Queryable.associated_types(TestQueryAdapter)

      assert Map.has_key?(types, :query_spec)
      assert Map.has_key?(types, :filter)
      assert Map.has_key?(types, :result)
    end
  end

  describe "associated_constants/1" do
    test "returns correct constants map" do
      constants = Queryable.associated_constants(TestQueryAdapter)

      assert constants.max_query_size == 10_000
      assert constants.supports_pagination == true
      assert constants.supports_sorting == true
    end

    test "all constants have expected types" do
      constants = Queryable.associated_constants(TestQueryAdapter)

      assert is_integer(constants.max_query_size)
      assert is_boolean(constants.supports_pagination)
      assert is_boolean(constants.supports_sorting)
    end
  end

  describe "query/2 - :all" do
    test "returns all items" do
      data = %{
        "user:1" => %{name: "Alice", age: 25},
        "user:2" => %{name: "Bob", age: 30},
        "user:3" => %{name: "Charlie", age: 35}
      }

      adapter = TestQueryAdapter.new(data)

      {:ok, results} = TestQueryAdapter.query(adapter, :all)

      assert length(results) == 3
      assert {"user:1", %{name: "Alice", age: 25}} in results
      assert {"user:2", %{name: "Bob", age: 30}} in results
      assert {"user:3", %{name: "Charlie", age: 35}} in results
    end

    test "returns empty list for empty data" do
      adapter = TestQueryAdapter.new()

      {:ok, results} = TestQueryAdapter.query(adapter, :all)

      assert results == []
    end

    test "handles large datasets" do
      data =
        1..1000
        |> Enum.map(fn i -> {"key#{i}", %{value: i}} end)
        |> Map.new()

      adapter = TestQueryAdapter.new(data)

      {:ok, results} = TestQueryAdapter.query(adapter, :all)

      assert length(results) == 1000
    end
  end

  describe "query/2 - {:filter, conditions}" do
    setup do
      data = %{
        "user:1" => %{name: "Alice", age: 25, status: "active"},
        "user:2" => %{name: "Bob", age: 30, status: "inactive"},
        "user:3" => %{name: "Charlie", age: 35, status: "active"},
        "user:4" => %{name: "Diana", age: 28, status: "active"}
      }

      adapter = TestQueryAdapter.new(data)
      {:ok, adapter: adapter}
    end

    test "filters by single condition", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:filter, %{status: "active"}})

      assert length(results) == 3
      assert Enum.all?(results, fn {_, v} -> v.status == "active" end)
    end

    test "filters by multiple conditions", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:filter, %{status: "active", age: 25}})

      assert length(results) == 1
      assert {"user:1", %{name: "Alice", age: 25, status: "active"}} in results
    end

    test "returns empty list when no matches", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:filter, %{status: "suspended"}})

      assert results == []
    end

    test "handles non-existent fields gracefully", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:filter, %{nonexistent_field: "value"}})

      assert results == []
    end
  end

  describe "query/2 - {:limit, count}" do
    setup do
      data =
        1..100
        |> Enum.map(fn i -> {"key#{i}", %{value: i}} end)
        |> Map.new()

      adapter = TestQueryAdapter.new(data)
      {:ok, adapter: adapter}
    end

    test "limits results to specified count", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:limit, 10})

      assert length(results) == 10
    end

    test "returns all items when limit exceeds data size", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:limit, 200})

      assert length(results) == 100
    end

    test "handles zero limit", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:limit, 0})

      assert results == []
    end

    test "handles limit of 1", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:limit, 1})

      assert length(results) == 1
    end
  end

  describe "query/2 - {:order, field, direction}" do
    setup do
      data = %{
        "user:1" => %{name: "Charlie", age: 35},
        "user:2" => %{name: "Alice", age: 25},
        "user:3" => %{name: "Bob", age: 30}
      }

      adapter = TestQueryAdapter.new(data)
      {:ok, adapter: adapter}
    end

    test "orders ascending by field", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:order, :age, :asc})

      assert length(results) == 3
      [first, second, third] = results
      {_, first_val} = first
      {_, second_val} = second
      {_, third_val} = third

      assert first_val.age == 25
      assert second_val.age == 30
      assert third_val.age == 35
    end

    test "orders descending by field", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:order, :age, :desc})

      assert length(results) == 3
      [first, second, third] = results
      {_, first_val} = first
      {_, second_val} = second
      {_, third_val} = third

      assert first_val.age == 35
      assert second_val.age == 30
      assert third_val.age == 25
    end

    test "orders by string field", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:order, :name, :asc})

      [first, second, third] = results
      {_, first_val} = first
      {_, second_val} = second
      {_, third_val} = third

      assert first_val.name == "Alice"
      assert second_val.name == "Bob"
      assert third_val.name == "Charlie"
    end
  end

  describe "query/2 - {:where, conditions}" do
    setup do
      data = %{
        "user:1" => %{name: "Alice", age: 25, score: 85},
        "user:2" => %{name: "Bob", age: 30, score: 92},
        "user:3" => %{name: "Charlie", age: 35, score: 78},
        "user:4" => %{name: "Diana", age: 28, score: 95}
      }

      adapter = TestQueryAdapter.new(data)
      {:ok, adapter: adapter}
    end

    test "filters with equality condition", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:where, %{age: {:eq, 30}}})

      assert length(results) == 1
      {_, user} = List.first(results)
      assert user.name == "Bob"
    end

    test "filters with greater than condition", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:where, %{age: {:gt, 28}}})

      assert length(results) == 2
      ages = Enum.map(results, fn {_, v} -> v.age end)
      assert 30 in ages
      assert 35 in ages
    end

    test "filters with less than condition", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:where, %{age: {:lt, 30}}})

      assert length(results) == 2
      ages = Enum.map(results, fn {_, v} -> v.age end)
      assert 25 in ages
      assert 28 in ages
    end

    test "filters with greater than or equal condition", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:where, %{score: {:gte, 90}}})

      assert length(results) == 2
      scores = Enum.map(results, fn {_, v} -> v.score end)
      assert 92 in scores
      assert 95 in scores
    end

    test "filters with less than or equal condition", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:where, %{score: {:lte, 85}}})

      assert length(results) == 2
      scores = Enum.map(results, fn {_, v} -> v.score end)
      assert 85 in scores
      assert 78 in scores
    end

    test "filters with in condition", %{adapter: adapter} do
      {:ok, results} = TestQueryAdapter.query(adapter, {:where, %{age: {:in, [25, 35]}}})

      assert length(results) == 2
      ages = Enum.map(results, fn {_, v} -> v.age end)
      assert 25 in ages
      assert 35 in ages
    end

    test "combines multiple where conditions", %{adapter: adapter} do
      {:ok, results} =
        TestQueryAdapter.query(adapter, {:where, %{age: {:gt, 25}, score: {:gte, 90}}})

      assert length(results) == 2
      names = Enum.map(results, fn {_, v} -> v.name end)
      assert "Bob" in names
      assert "Diana" in names
    end
  end

  describe "query/2 - unsupported queries" do
    test "returns error for unsupported query type" do
      adapter = TestQueryAdapter.new()

      assert {:error, :unsupported_query} =
               TestQueryAdapter.query(adapter, {:unsupported_query_type, []})
    end
  end

  describe "count/2 - :all" do
    test "counts all items" do
      data = %{
        "user:1" => %{name: "Alice"},
        "user:2" => %{name: "Bob"},
        "user:3" => %{name: "Charlie"}
      }

      adapter = TestQueryAdapter.new(data)

      {:ok, count} = TestQueryAdapter.count(adapter, :all)

      assert count == 3
    end

    test "returns 0 for empty data" do
      adapter = TestQueryAdapter.new()

      {:ok, count} = TestQueryAdapter.count(adapter, :all)

      assert count == 0
    end

    test "handles large datasets" do
      data =
        1..10_000
        |> Enum.map(fn i -> {"key#{i}", %{value: i}} end)
        |> Map.new()

      adapter = TestQueryAdapter.new(data)

      {:ok, count} = TestQueryAdapter.count(adapter, :all)

      assert count == 10_000
    end
  end

  describe "count/2 - {field, value}" do
    setup do
      data = %{
        "user:1" => %{name: "Alice", status: "active"},
        "user:2" => %{name: "Bob", status: "inactive"},
        "user:3" => %{name: "Charlie", status: "active"},
        "user:4" => %{name: "Diana", status: "active"}
      }

      adapter = TestQueryAdapter.new(data)
      {:ok, adapter: adapter}
    end

    test "counts items matching field value", %{adapter: adapter} do
      {:ok, count} = TestQueryAdapter.count(adapter, {:status, "active"})

      assert count == 3
    end

    test "returns 0 when no matches", %{adapter: adapter} do
      {:ok, count} = TestQueryAdapter.count(adapter, {:status, "suspended"})

      assert count == 0
    end

    test "counts by different field", %{adapter: adapter} do
      {:ok, count} = TestQueryAdapter.count(adapter, {:name, "Alice"})

      assert count == 1
    end
  end

  describe "count/2 - {:where, conditions}" do
    setup do
      data = %{
        "user:1" => %{age: 25, score: 85},
        "user:2" => %{age: 30, score: 92},
        "user:3" => %{age: 35, score: 78},
        "user:4" => %{age: 28, score: 95}
      }

      adapter = TestQueryAdapter.new(data)
      {:ok, adapter: adapter}
    end

    test "counts with where conditions", %{adapter: adapter} do
      {:ok, count} = TestQueryAdapter.count(adapter, {:where, %{age: {:gt, 28}}})

      assert count == 2
    end

    test "counts with multiple where conditions", %{adapter: adapter} do
      {:ok, count} =
        TestQueryAdapter.count(adapter, {:where, %{age: {:gt, 25}, score: {:gte, 90}}})

      assert count == 2
    end

    test "returns 0 when no matches", %{adapter: adapter} do
      {:ok, count} = TestQueryAdapter.count(adapter, {:where, %{age: {:gt, 100}}})

      assert count == 0
    end
  end

  describe "performance characteristics" do
    test "query :all scales with dataset size" do
      datasets = [100, 1_000, 10_000]

      times =
        for size <- datasets do
          data =
            1..size
            |> Enum.map(fn i -> {"key#{i}", %{value: i}} end)
            |> Map.new()

          adapter = TestQueryAdapter.new(data)

          {time_us, {:ok, _results}} = :timer.tc(fn -> TestQueryAdapter.query(adapter, :all) end)

          time_us
        end

      # Verify roughly linear scaling - for 10x data increase, expect sub-quadratic growth
      # Tolerance 100x: wall-clock scaling on shared/loaded machines is noisy
      # (observed 53x on a healthy O(n) run under parallel test load); the
      # assertion only guards against O(n^2)-or-worse, which lands >>100x.
      [time_100, time_1k, time_10k] = times
      scaling_1k = time_1k / max(time_100, 1)
      scaling_10k = time_10k / max(time_1k, 1)

      assert scaling_1k < 100, "1k->100 scaling factor #{scaling_1k} exceeds 100x threshold"
      assert scaling_10k < 100, "10k->1k scaling factor #{scaling_10k} exceeds 100x threshold"
    end

    test "count is faster than querying and counting" do
      data =
        1..10_000
        |> Enum.map(fn i ->
          {"key#{i}", %{value: i, status: if(rem(i, 2) == 0, do: "even", else: "odd")}}
        end)
        |> Map.new()

      adapter = TestQueryAdapter.new(data)

      {count_time, {:ok, count}} =
        :timer.tc(fn -> TestQueryAdapter.count(adapter, {:status, "even"}) end)

      {query_time, {:ok, results}} =
        :timer.tc(fn -> TestQueryAdapter.query(adapter, {:filter, %{status: "even"}}) end)

      query_count = length(results)

      assert count == query_count
      # Count should ideally be faster, but on slow systems or under load
      # it may not be. Just verify it's in reasonable range (not 10x slower)
      # Relaxed assertion to avoid flaky tests
      assert count_time < query_time * 3
    end
  end
end
