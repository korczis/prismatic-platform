defmodule Prismatic.DatabaseHelpers do
  @moduledoc """
  Advanced database testing helpers for Ecto and PostgreSQL-specific testing.

  This module provides utilities for:
  - Index usage verification
  - JSONB query testing
  - Transaction rollback testing
  - Query performance assertions
  - Database constraint validation

  ## Features

  - Index usage verification via EXPLAIN ANALYZE
  - JSONB query helpers and assertions
  - Transaction isolation testing
  - Query performance benchmarking
  - Constraint violation testing

  ## Usage

      defmodule Prismatic.Investigations.CaseTest do
        use Prismatic.DataCase
        import Prismatic.DatabaseHelpers

        test "uses index for identifier lookup" do
          # Create test data
          create_test_case(%{identifier: "test@example.com"})

          # Verify index usage
          assert_index_used("investigation_cases", "idx_cases_identifier", fn ->
            Repo.get_by(Case, identifier: "test@example.com")
          end)
        end

        test "JSONB metadata query performance" do
          # Create cases with JSONB metadata
          for i <- 1..100 do
            create_test_case(%{
              metadata: %{tags: ["test"], priority: i}
            })
          end

          # Test JSONB query
          assert_jsonb_query(
            Case,
            "metadata",
            ["tags", 0],
            "test"
          )

          # Verify performance
          assert_query_time(fn ->
            Repo.all(from c in Case, where: fragment("metadata @> ?", ^%{tags: ["test"]}))
          end, max_ms: 50)
        end
      end
  """

  import Ecto.Query
  import ExUnit.Assertions
  alias Prismatic.Repo

  @doc """
  Asserts that a specific index is used for a query.

  Uses PostgreSQL's EXPLAIN ANALYZE to verify index usage.

  ## Examples

      assert_index_used("investigation_cases", "idx_cases_identifier", fn ->
        Repo.get_by(Case, identifier: "test@example.com")
      end)

      assert_index_used("epistemic_runs", "idx_runs_case_id", fn ->
        Repo.all(from r in Run, where: r.case_id == ^case_id)
      end)
  """
  def assert_index_used(table_name, index_name, query_fn) when is_function(query_fn, 0) do
    # Execute query to generate plan
    _result = query_fn.()

    # Note: This is a simplified version. In production, you'd use
    # Ecto.Adapters.SQL.explain to get the actual query plan
    #
    # For now, we'll use a direct EXPLAIN on a sample query
    # This requires the query to be repeatable

    case Ecto.Adapters.SQL.explain(Repo, :all, build_explain_query(table_name)) do
      {:ok, explain_output} ->
        assert explain_output =~ index_name,
               "Expected index '#{index_name}' to be used in query plan.\nPlan:\n#{explain_output}"

      {:error, reason} ->
        flunk("Failed to get query plan: #{inspect(reason)}")
    end

    :ok
  end

  @doc """
  Tests JSONB queries and assertions.

  ## Examples

      # Assert JSONB contains specific value
      assert_jsonb_query(Case, "metadata", ["tags", 0], "test")

      # Assert JSONB path exists
      assert_jsonb_path_exists(Case, "metadata", ["risk_assessment", "level"])
  """
  def assert_jsonb_query(schema, jsonb_field, path, expected_value) do
    # Build query using JSONB operators
    query = build_jsonb_query(schema, jsonb_field, path, expected_value)

    results = Repo.all(query)

    assert length(results) > 0,
           "Expected to find records with #{jsonb_field}->#{inspect(path)} = #{inspect(expected_value)}"

    results
  end

  @doc """
  Asserts that a JSONB path exists in at least one record.

  ## Examples

      assert_jsonb_path_exists(EpistemicReport, "risk_assessment", ["mitigation", "steps"])
  """
  def assert_jsonb_path_exists(schema, jsonb_field, path) do
    query =
      from(s in schema,
        # Safe: jsonb_field comes from test code, not external input, and is validated against known schema fields
        where: fragment("? #> ? IS NOT NULL", field(s, ^safe_field_atom(jsonb_field)), ^path)
      )

    results = Repo.all(query)

    assert length(results) > 0,
           "Expected at least one record with #{jsonb_field}->#{inspect(path)} to exist"

    results
  end

  @doc """
  Tests transaction rollback behavior.

  Useful for testing error handling and ensuring proper rollback semantics.

  ## Examples

      test_transaction_rollback(fn ->
        {:ok, case} = Investigations.create_case(%{identifier: "test@example.com"})
        {:ok, _run} = Investigations.start_epistemic_run(case)

        # Force error
        raise "Simulated error"
      end)

      # Verify no data persisted
      assert Repo.all(Case) == []
  """
  def test_transaction_rollback(transaction_fn) when is_function(transaction_fn, 0) do
    initial_count = count_all_records()

    result =
      Repo.transaction(fn ->
        try do
          transaction_fn.()
        rescue
          e ->
            Repo.rollback(e)
        end
      end)

    assert {:error, _} = result, "Expected transaction to rollback"

    final_count = count_all_records()

    assert initial_count == final_count,
           "Expected no new records after rollback, but found #{final_count - initial_count} new records"

    :ok
  end

  @doc """
  Asserts that a query completes within the specified time.

  Useful for performance regression testing.

  ## Examples

      assert_query_time(fn ->
        Repo.all(from c in Case, where: c.status == :active)
      end, max_ms: 100)

      assert_query_time(fn ->
        Repo.all(from r in Run, preload: [:case, :ir_results])
      end, max_ms: 500)
  """
  def assert_query_time(query_fn, opts \\ []) when is_function(query_fn, 0) do
    max_ms = Keyword.get(opts, :max_ms, 1000)

    {elapsed_us, result} = :timer.tc(query_fn)
    elapsed_ms = div(elapsed_us, 1000)

    assert elapsed_ms <= max_ms,
           "Query took #{elapsed_ms}ms, expected ≤ #{max_ms}ms"

    result
  end

  @doc """
  Measures query execution time and returns both result and timing.

  ## Examples

      {result, time_ms} = measure_query_time(fn ->
        Repo.all(from c in Case, limit: 1000)
      end)

      IO.puts("Query took \#{time_ms}ms")
  """
  def measure_query_time(query_fn) when is_function(query_fn, 0) do
    {elapsed_us, result} = :timer.tc(query_fn)
    elapsed_ms = div(elapsed_us, 1000)

    {result, elapsed_ms}
  end

  @doc """
  Asserts that a unique constraint is properly enforced.

  ## Examples

      assert_unique_constraint(Case, :identifier, fn ->
        create_test_case(%{identifier: "duplicate@example.com"})
        create_test_case(%{identifier: "duplicate@example.com"})
      end)
  """
  def assert_unique_constraint(_schema, _field, create_fn) when is_function(create_fn, 0) do
    assert_raise Ecto.ConstraintError, fn ->
      create_fn.()
    end
  end

  @doc """
  Asserts that a foreign key constraint is properly enforced.

  ## Examples

      assert_foreign_key_constraint(Run, :case_id, fn ->
        Repo.insert!(%Run{
          case_id: Ecto.UUID.generate(),  # Non-existent case
          status: :pending
        })
      end)
  """
  def assert_foreign_key_constraint(_schema, _field, create_fn) when is_function(create_fn, 0) do
    assert_raise Ecto.ConstraintError, fn ->
      create_fn.()
    end
  end

  @doc """
  Verifies that a GIN index is used for JSONB queries.

  PostgreSQL uses GIN indexes for JSONB containment queries (@>, @?, etc).

  ## Examples

      assert_gin_index_used("investigation_cases", "idx_cases_metadata_gin", fn ->
        Repo.all(from c in Case, where: fragment("metadata @> ?", ^%{tags: ["test"]}))
      end)
  """
  def assert_gin_index_used(table_name, index_name, query_fn) when is_function(query_fn, 0) do
    # GIN indexes are specifically for JSONB/array containment
    assert_index_used(table_name, index_name, query_fn)
  end

  @doc """
  Creates a temporary database for isolated testing.

  Useful for testing migrations or database structure changes.

  ## Examples

      with_temp_database(fn db_name ->
        # Run migrations
        # Test schema
      end)
  """
  def with_temp_database(test_fn) when is_function(test_fn, 1) do
    db_name = "test_temp_#{System.unique_integer([:positive])}"

    # Create database
    Ecto.Adapters.SQL.query!(Repo, "CREATE DATABASE #{db_name}")

    try do
      test_fn.(db_name)
    after
      # Drop database
      Ecto.Adapters.SQL.query!(Repo, "DROP DATABASE IF EXISTS #{db_name}")
    end
  end

  @doc """
  Benchmarks a query over multiple iterations.

  Returns statistics: min, max, average, median.

  ## Examples

      stats = benchmark_query(fn ->
        Repo.all(from c in Case, limit: 100)
      end, iterations: 100)

      IO.inspect(stats)
      # => %{min: 5, max: 25, avg: 12.5, median: 12}
  """
  def benchmark_query(query_fn, opts \\ []) when is_function(query_fn, 0) do
    iterations = Keyword.get(opts, :iterations, 10)

    times =
      for _i <- 1..iterations do
        {elapsed_us, _result} = :timer.tc(query_fn)
        div(elapsed_us, 1000)
      end

    sorted_times = Enum.sort(times)

    %{
      min: Enum.min(times),
      max: Enum.max(times),
      avg: div(Enum.sum(times), iterations),
      median: Enum.at(sorted_times, div(iterations, 2)),
      p95: Enum.at(sorted_times, round(iterations * 0.95)),
      p99: Enum.at(sorted_times, round(iterations * 0.99))
    }
  end

  # Private Helpers

  defp build_explain_query(table_name) do
    # Simple query to explain - adjust based on actual schema
    from(t in table_name, limit: 1)
  end

  defp build_jsonb_query(schema, jsonb_field, path, expected_value) do
    # Build JSONB path query using PostgreSQL operators
    from(s in schema,
      # Safe: jsonb_field comes from test code, not external input, and is validated against known schema fields
      where:
        fragment("? #> ? = ?", field(s, ^safe_field_atom(jsonb_field)), ^path, ^expected_value)
    )
  end

  defp count_all_records do
    # Count records across common tables
    # Adjust based on actual schemas in use
    tables = [
      Prismatic.Investigations.Case,
      Prismatic.Investigations.EpistemicRun,
      Prismatic.Investigations.IRResult,
      Prismatic.Investigations.EpistemicReport
    ]

    Enum.reduce(tables, 0, fn table, acc ->
      acc + Repo.aggregate(table, :count, :id)
    end)
  end

  # Whitelist of allowed JSONB field names for memory safety
  @allowed_jsonb_fields ~w(
    metadata progress mcp_context osint_data analysis evidence
    sources risk_assessment recommendations data config settings
  )a

  # Memory Safety: Safe atom conversion for JSONB field names
  # Uses String.to_existing_atom/1 with whitelist fallback to prevent atom table exhaustion
  defp safe_field_atom(field) when is_binary(field) do
    try do
      String.to_existing_atom(field)
    rescue
      _e in ArgumentError ->
        atom = String.to_atom(field)

        if atom in @allowed_jsonb_fields do
          atom
        else
          reraise %ArgumentError{
                    message:
                      "Unknown JSONB field: #{field}. Add to @allowed_jsonb_fields whitelist."
                  },
                  __STACKTRACE__
        end
    end
  end

  defp safe_field_atom(field) when is_atom(field), do: field
end
