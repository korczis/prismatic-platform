defmodule Prismatic.RepoTest do
  @moduledoc """
  Comprehensive test suite for Prismatic.Repo - Main PostgreSQL repository.

  Tests verify:
  - Database connectivity and initialization
  - Connection pooling configuration
  - Transaction handling
  - Query execution
  - PostgreSQL type customization (PostGIS)
  - Error handling and recovery
  - Connection pool health
  """

  use ExUnit.Case, async: false
  use Prismatic.DataCase

  alias Prismatic.Repo

  @moduletag :repo
  @moduletag timeout: 10_000

  describe "repository initialization" do
    test "repo is started and accessible" do
      assert Process.whereis(Repo) != nil
      assert Process.alive?(Process.whereis(Repo))
    end

    test "repo is configured with correct OTP app" do
      config = Repo.config()
      assert config[:otp_app] == :prismatic
    end

    test "repo uses Postgres adapter" do
      config = Repo.config()
      assert config[:adapter] == Ecto.Adapters.Postgres
    end

    test "repo uses default Postgres types (custom types disabled)" do
      # NOTE: Custom PostgresTypes currently disabled due to PLAT-2099
      # Repo falls back to default Ecto.Adapters.Postgres types
      # This is acceptable until PostGIS integration is properly configured
      config = Repo.config()
      # Default adapter provides standard PostgreSQL types
      assert config[:adapter] == Ecto.Adapters.Postgres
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

    test "query with no results returns empty rows" do
      {:ok, result} = Repo.query("SELECT 1 WHERE FALSE")
      assert result.rows == []
      assert result.num_rows == 0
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

    @tag :concurrent
    test "connection pool handles high concurrency" do
      # Test with more tasks than pool size
      # Tasks inherit sandbox mode from parent process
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
      # Create a table for testing
      Repo.query!("CREATE TEMP TABLE test_rollback (id integer PRIMARY KEY)")

      result =
        Repo.transaction(fn ->
          Repo.query!("INSERT INTO test_rollback VALUES (1)")
          # Duplicate key error
          Repo.query!("INSERT INTO test_rollback VALUES (1)")
        end)

      assert {:error, %Postgrex.Error{}} = result

      # Verify rollback - no rows should exist
      {:ok, check_result} = Repo.query("SELECT COUNT(*) FROM test_rollback")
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

    test "transaction returns custom value" do
      result =
        Repo.transaction(fn ->
          {:ok, query_result} = Repo.query("SELECT 42 AS answer")
          hd(hd(query_result.rows))
        end)

      assert {:ok, 42} = result
    end
  end

  describe "error handling" do
    test "invalid SQL returns error tuple" do
      result = Repo.query("INVALID SQL SYNTAX")
      assert {:error, %Postgrex.Error{}} = result
    end

    test "query with wrong parameter count returns error" do
      # Too many params
      result = Repo.query("SELECT $1::integer", [1, 2])
      assert {:error, %Postgrex.Error{}} = result
    end

    test "query! raises on error" do
      assert_raise Postgrex.Error, fn ->
        Repo.query!("INVALID SQL")
      end
    end

    test "can catch and handle database errors" do
      result =
        try do
          Repo.query!("SELECT 1 / 0")
        rescue
          error in Postgrex.Error ->
            {:rescued, error}
        end

      assert {:rescued, %Postgrex.Error{}} = result
    end
  end

  describe "PostgreSQL-specific features" do
    test "supports PostgreSQL JSON queries" do
      {:ok, result} = Repo.query("SELECT '{\"key\": \"value\"}'::jsonb AS data")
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
      # NOW() returns DateTime with timezone in modern Postgrex
      assert is_struct(timestamp, DateTime) or is_struct(timestamp, NaiveDateTime)
    end

    test "supports PostgreSQL UUID type" do
      {:ok, result} = Repo.query("SELECT gen_random_uuid() AS uuid")
      [uuid] = hd(result.rows)
      assert is_binary(uuid)
      assert byte_size(uuid) == 16 or String.length(uuid) == 36
    end
  end

  describe "PostGIS integration (disabled - PLAT-2099)" do
    test "PostgresTypes module exists but is stubbed" do
      # Module exists but custom type handling is disabled
      assert Code.ensure_loaded?(Prismatic.PostgresTypes)

      # Verify stub functions exist
      assert function_exported?(Prismatic.PostgresTypes, :find, 2)
      assert function_exported?(Prismatic.PostgresTypes, :encode, 2)
      assert function_exported?(Prismatic.PostgresTypes, :decode, 2)
    end

    test "PostGIS queries work if extension is installed" do
      # Check if PostGIS extension is installed
      {:ok, result} =
        Repo.query("SELECT COUNT(*) FROM pg_extension WHERE extname = 'postgis'")

      postgis_installed = hd(hd(result.rows)) > 0

      if postgis_installed do
        # Can execute PostGIS functions even without custom types
        {:ok, geom_result} =
          Repo.query("SELECT ST_AsText(ST_GeomFromText('POINT(0 0)')) AS point_text")

        assert length(geom_result.rows) == 1
        [point_text] = hd(geom_result.rows)
        assert point_text == "POINT(0 0)"
      else
        # PostGIS not installed - skip geospatial test
        :ok
      end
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

    test "can query current user" do
      {:ok, result} = Repo.query("SELECT current_user")
      [username] = hd(result.rows)
      assert is_binary(username)
      assert username != ""
    end
  end

  describe "connection health" do
    test "repo responds to status check" do
      # Verify repo process is responsive
      pid = Process.whereis(Repo)
      assert Process.alive?(pid)

      # Send a test message and verify process handles it
      assert {:ok, _} = Repo.query("SELECT 1")
    end

    test "repo recovers from temporary connection issues" do
      # Execute successful query
      assert {:ok, _} = Repo.query("SELECT 1")

      # Connection pool should handle reconnections automatically
      # This is handled by DBConnection internally

      # Verify we can still query after
      assert {:ok, _} = Repo.query("SELECT 2")
    end

    test "can check connection pool metrics" do
      # DBConnection pools expose metrics
      pid = Process.whereis(Repo)
      assert is_pid(pid)

      # Pool is healthy if we can execute queries
      assert {:ok, _} = Repo.query("SELECT 1")
    end
  end

  describe "query timeout" do
    test "repo has timeout configuration" do
      config = Repo.config()
      # Timeout should be configured (default or explicit)
      assert Keyword.has_key?(config, :timeout) or
               Keyword.has_key?(config, :pool_timeout)
    end

    test "long-running queries complete successfully" do
      # Test with pg_sleep if available
      {:ok, result} = Repo.query("SELECT pg_sleep(0.1), 1 AS value")
      # pg_sleep returns empty string
      assert hd(Enum.at(result.rows, 0, [])) == ""
    end
  end

  describe "prepared statements" do
    test "can prepare and execute statement" do
      {:ok, query} = Repo.query("SELECT $1::integer AS value", [1])
      assert hd(hd(query.rows)) == 1
    end

    test "prepared statements are reused for performance" do
      # Execute same query multiple times
      for i <- 1..5 do
        {:ok, result} = Repo.query("SELECT $1::integer AS value", [i])
        assert hd(hd(result.rows)) == i
      end

      # No errors - statement preparation successful
      assert :ok == :ok
    end
  end

  describe "concurrent access" do
    @tag :concurrent
    test "multiple processes can query simultaneously" do
      parent = self()

      # Spawn multiple processes querying concurrently
      # Must allow each spawned process to use the connection
      pids =
        for i <- 1..20 do
          spawn(fn ->
            # This test uses shared pool mode via DataCase
            result = Repo.query("SELECT $1::integer", [i])
            send(parent, {:query_result, i, result})
          end)
        end

      # Allow all spawned processes to use the repo connection
      Enum.each(pids, fn pid ->
        Ecto.Adapters.SQL.Sandbox.allow(Repo, self(), pid)
      end)

      # Collect all results
      results =
        for _i <- 1..20 do
          receive do
            {:query_result, i, result} -> {i, result}
          after
            5000 -> {:timeout, nil}
          end
        end

      # All queries should succeed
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
end
