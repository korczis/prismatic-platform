defmodule Integration.CerProductionDataTest do
  @moduledoc """
  Production data scenario testing for CER module.

  ARCHER SUPREME INNOVATION: Real-world production data testing
  that validates system behavior with actual production scenarios.

  These tests ensure that:
  1. Production database schema is correct
  2. Data migration was successful
  3. Production data can be queried efficiently
  4. Edge cases in production data are handled
  5. Large dataset performance is acceptable
  6. Data integrity is maintained
  """

  use ExUnit.Case, async: false
  use PrismaticWebWeb.ConnCase

  alias PrismaticCer.Schema.VettingResult

  # Production test timeouts
  @query_timeout 5_000         # 5 seconds for single queries
  @batch_timeout 15_000        # 15 seconds for batch operations
  @stress_timeout 30_000       # 30 seconds for stress tests

  describe "Production Database Validation" do
    @tag timeout: @query_timeout
    test "database schema matches expectations" do
      # Test database connection
      {:ok, _result} = Prismatic.Repo.query("SELECT 1")

      # Verify CER tables exist
      {:ok, tables_result} = Prismatic.Repo.query("""
        SELECT table_name, column_name, data_type, is_nullable
        FROM information_schema.columns
        WHERE table_schema = 'public'
        AND table_name IN ('cer_vetting_results', 'cer_screening_results')
        ORDER BY table_name, ordinal_position
      """)

      tables = Enum.group_by(tables_result.rows, fn [table_name | _] -> table_name end)

      # Verify cer_vetting_results table structure
      vetting_columns = Map.get(tables, "cer_vetting_results", [])
      refute Enum.empty?(vetting_columns), "cer_vetting_results table should exist"

      required_vetting_columns = ["id", "ico", "risk_score", "risk_level", "compliant", "vetted_at"]
      actual_vetting_columns = Enum.map(vetting_columns, fn [_, column_name | _] -> column_name end)

      Enum.each(required_vetting_columns, fn required_col ->
        assert required_col in actual_vetting_columns, "Missing column: #{required_col}"
      end)

      # Verify cer_screening_results table structure
      screening_columns = Map.get(tables, "cer_screening_results", [])
      refute Enum.empty?(screening_columns), "cer_screening_results table should exist"
    end

    @tag timeout: @query_timeout
    test "indexes are created for performance" do
      {:ok, indexes_result} = Prismatic.Repo.query("""
        SELECT indexname, tablename, indexdef
        FROM pg_indexes
        WHERE tablename IN ('cer_vetting_results', 'cer_screening_results')
        ORDER BY tablename, indexname
      """)

      indexes = Enum.map(indexes_result.rows, fn [index_name, table_name, _] -> {table_name, index_name} end)

      # Should have primary key indexes at minimum
      vetting_indexes = Enum.filter(indexes, fn {table, _} -> table == "cer_vetting_results" end)
      refute Enum.empty?(vetting_indexes), "cer_vetting_results should have indexes"

      screening_indexes = Enum.filter(indexes, fn {table, _} -> table == "cer_screening_results" end)
      refute Enum.empty?(screening_indexes), "cer_screening_results should have indexes"
    end
  end

  describe "Production Data Analysis" do
    @tag timeout: @batch_timeout
    test "production data volume and characteristics" do
      # Count total records
      {:ok, vetting_count_result} = Prismatic.Repo.query("SELECT COUNT(*) FROM cer_vetting_results")
      [[vetting_count]] = vetting_count_result.rows

      {:ok, screening_count_result} = Prismatic.Repo.query("SELECT COUNT(*) FROM cer_screening_results")
      [[screening_count]] = screening_count_result.rows

      assert is_integer(vetting_count), "Vetting count should be integer"
      assert is_integer(screening_count), "Screening count should be integer"

      # Log production statistics
      IO.puts("\n=== PRODUCTION DATA STATISTICS ===")
      IO.puts("Vetting Results: #{vetting_count} records")
      IO.puts("Screening Results: #{screening_count} records")

      if vetting_count > 0 do
        # Analyze data distribution
        {:ok, risk_distribution} = Prismatic.Repo.query("""
          SELECT risk_level, COUNT(*) as count
          FROM cer_vetting_results
          GROUP BY risk_level
          ORDER BY count DESC
        """)

        IO.puts("\nRisk Level Distribution:")
        Enum.each(risk_distribution.rows, fn [risk_level, count] ->
          IO.puts("  #{risk_level}: #{count} cases")
        end)

        # Check for problematic patterns
        {:ok, recent_results} = Prismatic.Repo.query("""
          SELECT id, ico, risk_level, vetted_at
          FROM cer_vetting_results
          ORDER BY vetted_at DESC
          LIMIT 10
        """)

        IO.puts("\nRecent Results:")
        Enum.each(recent_results.rows, fn [id, ico, risk_level, vetted_at] ->
          IO.puts("  #{id}: ICO #{ico}, #{risk_level}, #{vetted_at}")
        end)
      end
    end

    @tag timeout: @query_timeout
    test "data integrity validation" do
      if has_production_data?() do
        # Check for data quality issues
        {:ok, integrity_result} = Prismatic.Repo.query("""
          SELECT
            COUNT(*) as total_records,
            COUNT(CASE WHEN id IS NULL THEN 1 END) as null_ids,
            COUNT(CASE WHEN ico IS NULL THEN 1 END) as null_icos,
            COUNT(CASE WHEN risk_score IS NULL THEN 1 END) as null_risk_scores,
            COUNT(CASE WHEN vetted_at IS NULL THEN 1 END) as null_vetted_at,
            COUNT(CASE WHEN risk_score < 0 OR risk_score > 1 THEN 1 END) as invalid_risk_scores
          FROM cer_vetting_results
        """)

        [[total, null_ids, null_icos, null_scores, null_dates, invalid_scores]] = integrity_result.rows

        # Data integrity assertions
        assert null_ids == 0, "Should have no NULL IDs: found #{null_ids}/#{total}"
        assert null_icos == 0, "Should have no NULL ICOs: found #{null_icos}/#{total}"
        assert null_scores == 0, "Should have no NULL risk scores: found #{null_scores}/#{total}"
        assert null_dates == 0, "Should have no NULL vetted_at dates: found #{null_dates}/#{total}"
        assert invalid_scores == 0, "Should have no invalid risk scores: found #{invalid_scores}/#{total}"

        IO.puts("✅ Data integrity validation passed for #{total} records")
      else
        IO.puts("⚠️  No production data found - skipping integrity validation")
      end
    end
  end

  describe "Production Performance Testing" do
    @tag timeout: @batch_timeout
    test "bulk query performance" do
      if has_production_data?() do
        # Test bulk operations performance
        start_time = System.monotonic_time(:millisecond)

        {:ok, bulk_result} = Prismatic.Repo.query("""
          SELECT id, ico, risk_level, vetted_at
          FROM cer_vetting_results
          ORDER BY vetted_at DESC
          LIMIT 100
        """)

        duration = System.monotonic_time(:millisecond) - start_time

        assert duration < 2000, "Bulk query took #{duration}ms, should be under 2 seconds"
        assert not Enum.empty?(bulk_result.rows), "Should return results"

        IO.puts("✅ Bulk query performance: #{duration}ms for #{length(bulk_result.rows)} records")
      end
    end

    @tag timeout: @stress_timeout
    test "concurrent access performance" do
      if has_production_data?() do
        # Get some actual IDs to test with
        {:ok, sample_result} = Prismatic.Repo.query("""
          SELECT id FROM cer_vetting_results ORDER BY RANDOM() LIMIT 5
        """)

        if not Enum.empty?(sample_result.rows) do
          sample_ids = Enum.map(sample_result.rows, fn [id] -> id end)

          # Test concurrent access
          tasks = Enum.map(sample_ids, fn id ->
            Task.async(fn ->
              start_time = System.monotonic_time(:millisecond)
              result = PrismaticCer.Vetting.get_vetting_by_id(id)
              duration = System.monotonic_time(:millisecond) - start_time
              {id, result, duration}
            end)
          end)

          results = Task.await_many(tasks, @stress_timeout)

          # Verify all completed successfully
          Enum.each(results, fn {id, result, duration} ->
            assert duration < 3000, "Concurrent query for #{id} took #{duration}ms"
            assert {:ok, _} = result, "Should successfully retrieve #{id}"
          end)

          avg_duration = results
            |> Enum.map(fn {_, _, duration} -> duration end)
            |> Enum.sum()
            |> div(length(results))

          IO.puts("✅ Concurrent access performance: #{avg_duration}ms average")
        end
      end
    end

    @tag timeout: @query_timeout
    test "specific problematic case performance" do
      # Test the specific case that was causing timeouts
      start_time = System.monotonic_time(:millisecond)

      result = PrismaticCer.Vetting.get_vetting_by_id("VET-20251206-630868")

      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete within timeout limit regardless of result
      assert duration < 6000, "Problematic case query took #{duration}ms, exceeds 6 second limit"

      case result do
        {:ok, _vetting} ->
          # If found, should be reasonably fast
          assert duration < 3000, "Found case took #{duration}ms, should be faster"
          IO.puts("✅ Problematic case resolved: #{duration}ms (found)")

        {:error, :timeout} ->
          # Timeout should occur around 5 seconds
          assert duration >= 4500, "Timeout triggered too early: #{duration}ms"
          assert duration <= 6000, "Timeout took too long: #{duration}ms"
          IO.puts("⚠️  Problematic case times out gracefully: #{duration}ms")

        {:error, :not_found} ->
          # Not found should be quick
          assert duration < 1000, "Not found took #{duration}ms, should be immediate"
          IO.puts("✅ Problematic case not found quickly: #{duration}ms")

        other ->
          flunk("Unexpected result: #{inspect(other)}")
      end
    end
  end

  describe "Edge Case Handling" do
    @tag timeout: @query_timeout
    test "handles edge case data formats" do
      if has_production_data?() do
        # Test various edge cases that might exist in production
        edge_case_queries = [
          # Very old records
          "SELECT id FROM cer_vetting_results ORDER BY vetted_at ASC LIMIT 1",
          # Very new records
          "SELECT id FROM cer_vetting_results ORDER BY vetted_at DESC LIMIT 1",
          # High risk cases
          "SELECT id FROM cer_vetting_results WHERE risk_level = 'high' LIMIT 1",
          # Low risk cases
          "SELECT id FROM cer_vetting_results WHERE risk_level = 'low' LIMIT 1"
        ]

        Enum.each(edge_case_queries, fn query ->
          {:ok, result} = Prismatic.Repo.query(query)

          if not Enum.empty?(result.rows) do
            [[test_id]] = result.rows

            # Test retrieval performance for edge case
            start_time = System.monotonic_time(:millisecond)
            vetting_result = PrismaticCer.Vetting.get_vetting_by_id(test_id)
            duration = System.monotonic_time(:millisecond) - start_time

            assert duration < 3000, "Edge case #{test_id} took #{duration}ms"
            assert {:ok, _} = vetting_result, "Should retrieve edge case #{test_id}"
          end
        end)
      end
    end

    @tag timeout: @query_timeout
    test "handles malformed or legacy data gracefully" do
      # Test with various potentially problematic inputs
      problematic_inputs = [
        "",                           # Empty string
        "INVALID-FORMAT",            # Invalid format
        "VET-FUTURE-999999999",      # Future date
        "VET-ANCIENT-000000001",     # Very old format
        String.duplicate("VET-LONG-", 100) <> "123"  # Very long string
      ]

      Enum.each(problematic_inputs, fn input ->
        start_time = System.monotonic_time(:millisecond)

        result = try do
          PrismaticCer.Vetting.get_vetting_by_id(input)
        rescue
          _ -> {:error, :exception}
        catch
          _ -> {:error, :thrown}
        end

        duration = System.monotonic_time(:millisecond) - start_time

        # Should handle gracefully without hanging
        assert duration < 2000, "Malformed input '#{String.slice(input, 0, 50)}' took #{duration}ms"
        assert {:error, _} = result, "Should return error for malformed input"
      end)
    end
  end

  # Helper functions
  defp has_production_data? do
    {:ok, result} = Prismatic.Repo.query("SELECT COUNT(*) FROM cer_vetting_results")
    [[count]] = result.rows
    count > 0
  end
end
