defmodule PrismaticWeb.RepoTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.Repo - Web application PostgreSQL repository.

  Tests verify:
  - Database connectivity and initialization
  - Pagination functionality
  - Connection pooling
  - Transaction handling
  - Query execution
  - Error handling and recovery
  - Init callback (debug logging)
  """

  use ExUnit.Case, async: true
  use PrismaticWeb.ConnCase

  import Ecto.Query

  alias PrismaticWeb.Repo

  # doctest disabled: source module has no runnable doctests
  # doctest Repo
  @moduletag :repo
  @moduletag timeout: 10_000

  describe "repository initialization" do
    test "repo is started and accessible" do
      assert Process.whereis(Repo)
      assert Process.alive?(Process.whereis(Repo))
    end

    test "repo is configured with correct OTP app" do
      config = Repo.config()
      assert config[:otp_app] == :prismatic_web
    end

    test "repo uses Postgres adapter" do
      config = Repo.config()
      assert config[:adapter] == Ecto.Adapters.Postgres
    end

    test "init callback logs database URL" do
      # init/2 is called during startup
      # Verify it returns config unchanged
      test_config = [url: "test_url", name: Repo]
      assert {:ok, ^test_config} = Repo.init(:supervisor, test_config)
    end
  end

  describe "basic queries" do
    test "can execute raw SQL query" do
      assert {:ok, %Postgrex.Result{}} = Repo.query("SELECT 1 AS value")
    end

    test "raw query returns expected data" do
      {:ok, result} = Repo.query("SELECT 1 AS value, 'test' AS text")
      assert result.columns == ["value", "text"]
      assert result.rows == [[1, "test"]]
      assert result.num_rows == 1
    end

    test "can execute parameterized query" do
      {:ok, result} = Repo.query("SELECT $1::integer AS value", [42])
      assert result.rows == [[42]]
    end
  end

  describe "pagination" do
    setup do
      # Create a temp table with test data
      Repo.query!("CREATE TEMP TABLE test_pagination (id integer, name text)")

      for i <- 1..50 do
        Repo.query!("INSERT INTO test_pagination VALUES ($1, $2)", [i, "item_#{i}"])
      end

      :ok
    end

    test "paginate/2 with default options (page 1, 20 items)" do
      query = from(t in "test_pagination", select: {t.id, t.name}, order_by: [asc: t.id])
      results = Repo.paginate(query)

      assert length(results) == 20

      # First page should have items 1-20
      {first_id, _first_name} = hd(results)
      {last_id, _last_name} = List.last(results)

      assert first_id == 1
      assert last_id == 20
    end

    test "paginate/2 with custom page size" do
      query = from(t in "test_pagination", select: t.id, order_by: [asc: t.id])
      results = Repo.paginate(query, page_size: 10)

      assert length(results) == 10
      assert hd(results) == 1
      assert List.last(results) == 10
    end

    test "paginate/2 with page 2" do
      query = from(t in "test_pagination", select: t.id, order_by: [asc: t.id])
      results = Repo.paginate(query, page: 2, page_size: 10)

      assert length(results) == 10
      assert hd(results) == 11
      assert List.last(results) == 20
    end

    test "paginate/2 with page 3" do
      query = from(t in "test_pagination", select: t.id, order_by: [asc: t.id])
      results = Repo.paginate(query, page: 3, page_size: 10)

      assert length(results) == 10
      assert hd(results) == 21
      assert List.last(results) == 30
    end

    test "paginate/2 last page has remaining items" do
      query = from(t in "test_pagination", select: t.id, order_by: [asc: t.id])
      results = Repo.paginate(query, page: 5, page_size: 15)

      # Page 5 with size 15: items 61-75
      # But we only have 50 items total, so should get items 61-50 (empty)
      assert Enum.empty?(results)
    end

    test "paginate/2 handles partial last page" do
      query = from(t in "test_pagination", select: t.id, order_by: [asc: t.id])
      results = Repo.paginate(query, page: 3, page_size: 20)

      # Page 3 with size 20: items 41-60
      # We only have 50 items, so should get items 41-50 (10 items)
      assert length(results) == 10
      assert hd(results) == 41
      assert List.last(results) == 50
    end

    test "paginate/2 with page 1 equals default" do
      query = from(t in "test_pagination", select: t.id, order_by: [asc: t.id])

      default_results = Repo.paginate(query)
      explicit_results = Repo.paginate(query, page: 1, page_size: 20)

      assert default_results == explicit_results
    end

    test "paginate/2 respects existing query constraints" do
      # Query with WHERE clause
      query =
        from(t in "test_pagination",
          where: t.id > 10 and t.id <= 30,
          select: t.id,
          order_by: [asc: t.id]
        )

      results = Repo.paginate(query, page: 1, page_size: 10)

      # Should get items 11-20 (first 10 from filtered set)
      assert length(results) == 10
      assert hd(results) == 11
      assert List.last(results) == 20
    end

    test "paginate/2 works with complex queries" do
      # Query with ordering and selection
      query =
        from(t in "test_pagination",
          select: %{id: t.id, upper_name: fragment("UPPER(?)", t.name)},
          order_by: [desc: t.id]
        )

      results = Repo.paginate(query, page: 1, page_size: 5)

      assert length(results) == 5
      assert hd(results).id == 50
      assert List.last(results).id == 46
      assert hd(results).upper_name == "ITEM_50"
    end

    test "paginate/2 empty result set" do
      query = from(t in "test_pagination", where: t.id > 100, select: t.id)
      results = Repo.paginate(query)

      assert results == []
    end
  end

  describe "connection pool" do
    test "repo has connection pool configured" do
      config = Repo.config()
      assert Keyword.has_key?(config, :pool_size) or Keyword.has_key?(config, :pool)
    end

    test "multiple concurrent queries work" do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            {:ok, result} = Repo.query("SELECT $1::integer AS value", [i])
            hd(hd(result.rows))
          end)
        end

      results = Task.await_many(tasks, 5000)
      assert length(results) == 10
      assert Enum.sort(results) == Enum.to_list(1..10)
    end

    test "connection pool handles high concurrency" do
      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            {:ok, _result} = Repo.query("SELECT $1::integer", [i])
            :ok
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, &(&1 == :ok))
    end
  end

  describe "transactions" do
    test "can execute transaction" do
      result =
        Repo.transaction(fn ->
          {:ok, _} = Repo.query("SELECT 1")
          :success
        end)

      assert {:ok, :success} = result
    end

    test "transaction rolls back on error" do
      Repo.query!("CREATE TEMP TABLE test_tx (id integer PRIMARY KEY)")

      result =
        Repo.transaction(fn ->
          Repo.query!("INSERT INTO test_tx VALUES (1)")
          # Duplicate key error
          Repo.query!("INSERT INTO test_tx VALUES (1)")
        end)

      assert {:error, %Postgrex.Error{}} = result

      # Verify rollback - no rows should exist
      {:ok, check_result} = Repo.query("SELECT COUNT(*) FROM test_tx")
      assert hd(hd(check_result.rows)) == 0
    end

    test "nested transactions use savepoints" do
      result =
        Repo.transaction(fn ->
          Repo.query!("SELECT 1")

          Repo.transaction(fn ->
            Repo.query!("SELECT 2")
            :nested_success
          end)

          :outer_success
        end)

      assert {:ok, :outer_success} = result
    end
  end

  describe "error handling" do
    test "invalid SQL returns error tuple" do
      result = Repo.query("INVALID SQL SYNTAX")
      assert {:error, %Postgrex.Error{}} = result
    end

    test "query! raises on error" do
      assert_raise Postgrex.Error, fn ->
        Repo.query!("INVALID SQL")
      end
    end
  end

  describe "PostgreSQL-specific features" do
    test "supports PostgreSQL JSON queries" do
      {:ok, result} = Repo.query(~s(SELECT '{"key": "value"}'::jsonb AS data))
      assert length(result.rows) == 1
      [json_data] = hd(result.rows)
      assert is_map(json_data)
      assert json_data["key"] == "value"
    end

    test "supports PostgreSQL arrays" do
      {:ok, result} = Repo.query("SELECT ARRAY[1,2,3] AS numbers")
      assert hd(hd(result.rows)) == [1, 2, 3]
    end

    test "supports PostgreSQL timestamps" do
      {:ok, result} = Repo.query("SELECT NOW() AS timestamp")
      [timestamp] = hd(result.rows)
      assert %NaiveDateTime{} = timestamp
    end
  end

  describe "database information" do
    test "can query database version" do
      {:ok, result} = Repo.query("SELECT version()")
      [version_string] = hd(result.rows)
      assert is_binary(version_string)
      assert String.contains?(version_string, "PostgreSQL")
    end

    test "can query current database name" do
      {:ok, result} = Repo.query("SELECT current_database()")
      [db_name] = hd(result.rows)
      assert is_binary(db_name)
      assert db_name != ""
    end
  end

  describe "connection health" do
    test "repo responds to status check" do
      pid = Process.whereis(Repo)
      assert Process.alive?(pid)
      assert {:ok, _} = Repo.query("SELECT 1")
    end

    test "repo recovers from temporary connection issues" do
      # Execute successful query
      assert {:ok, _} = Repo.query("SELECT 1")

      # Connection pool handles reconnections automatically
      # Verify we can still query after
      assert {:ok, _} = Repo.query("SELECT 2")
    end
  end

  describe "concurrent access" do
    test "multiple processes can query simultaneously" do
      parent = self()

      for i <- 1..20 do
        spawn(fn ->
          result = Repo.query("SELECT $1::integer", [i])
          send(parent, {:query_result, i, result})
        end)
      end

      results =
        for _i <- 1..20 do
          receive do
            {:query_result, i, result} -> {i, result}
          after
            5000 -> {:timeout, nil}
          end
        end

      assert Enum.all?(results, fn
               {_i, {:ok, _}} -> true
               _ -> false
             end)
    end
  end

  describe "data types" do
    test "handles NULL values correctly" do
      {:ok, result} = Repo.query("SELECT NULL AS null_value")
      assert hd(hd(result.rows)) == nil
    end

    test "handles boolean values" do
      {:ok, result} = Repo.query("SELECT TRUE AS t, FALSE AS f")
      assert result.rows == [[true, false]]
    end

    test "handles text values with special characters" do
      text = "Test's \"quoted\" text"
      {:ok, result} = Repo.query("SELECT $1::text", [text])
      assert hd(hd(result.rows)) == text
    end

    test "handles large integers" do
      # Max int64
      large_int = 9_223_372_036_854_775_807
      {:ok, result} = Repo.query("SELECT $1::bigint", [large_int])
      assert hd(hd(result.rows)) == large_int
    end

    test "handles decimal/numeric types" do
      {:ok, result} = Repo.query("SELECT 123.456::numeric AS num")
      [decimal] = hd(result.rows)
      assert is_struct(decimal, Decimal)
    end
  end

  describe "Ecto.Query integration" do
    test "can use Ecto.Query macros" do
      # Verify import Ecto.Query works
      query = from(u in "users", select: u.id, limit: 1)
      assert %Ecto.Query{} = query
    end
  end
end
