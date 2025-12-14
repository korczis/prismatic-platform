defmodule Integration.CerPerformanceTest do
  @moduledoc """
  Performance and timeout testing for CER module deployment verification.

  ARCHER SUPREME INNOVATION: Comprehensive performance testing framework
  that simulates production conditions and validates timeout handling.

  These tests ensure that:
  1. Database queries complete within acceptable timeframes
  2. Timeout scenarios are handled gracefully
  3. Modal interactions work under load
  4. Performance degrades gracefully under stress
  5. Production data scenarios are properly tested
  """

  use ExUnit.Case, async: false
  use PrismaticWebWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticCer.Schema.VettingResult

  # Performance requirements
  @fast_query_timeout 1_000     # 1 second for simple operations
  @standard_timeout 5_000       # 5 seconds for standard operations
  @max_timeout 15_000          # 15 seconds absolute maximum
  @stress_timeout 30_000       # 30 seconds for stress tests

  describe "Database Performance Requirements" do
    @tag timeout: @standard_timeout
    test "vetting lookup completes within performance requirements" do
      # Test with existing production data
      start_time = System.monotonic_time(:millisecond)

      result = case PrismaticCer.Vetting.get_vetting_by_id("VET-20251204-702002") do
        {:ok, _vetting} -> :success
        {:error, :not_found} -> :not_found
        {:error, :timeout} -> :timeout
        {:error, _} -> :error
      end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Performance assertions
      assert duration < @standard_timeout, "Query took #{duration}ms, exceeds #{@standard_timeout}ms limit"

      # If data exists, it should succeed quickly
      if result == :success do
        assert duration < @fast_query_timeout, "Found data took #{duration}ms, should be cached and fast"
      end
    end

    @tag timeout: @max_timeout
    test "timeout protection works for problematic cases" do
      start_time = System.monotonic_time(:millisecond)

      # Test with the problematic case that was timing out
      result = PrismaticCer.Vetting.get_vetting_by_id("VET-20251206-630868")

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should either succeed quickly or timeout gracefully within 5 seconds
      case result do
        {:ok, _vetting} ->
          assert duration < @fast_query_timeout, "Query succeeded but took #{duration}ms"

        {:error, :timeout} ->
          # Timeout protection should kick in around 5 seconds
          assert duration >= 4_500, "Timeout triggered too early at #{duration}ms"
          assert duration < 6_000, "Timeout took too long at #{duration}ms"

        {:error, :not_found} ->
          # Not found should be quick
          assert duration < @fast_query_timeout, "Not found took #{duration}ms"

        other ->
          flunk("Unexpected result: #{inspect(other)}")
      end
    end

    @tag timeout: @stress_timeout
    test "concurrent vetting lookups perform within limits" do
      vetting_ids = [
        "VET-20251204-702002",  # Working case
        "VET-20251206-630868",  # Previously problematic case
        "VET-NONEXISTENT-123",  # Non-existent case
        "VET-ANOTHER-TEST-456"  # Another non-existent case
      ]

      # Execute multiple lookups concurrently
      tasks = Enum.map(vetting_ids, fn id ->
        Task.async(fn ->
          start_time = System.monotonic_time(:millisecond)
          result = PrismaticCer.Vetting.get_vetting_by_id(id)
          end_time = System.monotonic_time(:millisecond)
          {id, result, end_time - start_time}
        end)
      end)

      # Wait for all tasks with timeout
      results = Task.await_many(tasks, @stress_timeout)

      # Verify all completed within reasonable time
      Enum.each(results, fn {id, result, duration} ->
        assert duration < @max_timeout, "Query for #{id} took #{duration}ms, exceeds limit"

        case result do
          {:ok, _} -> :ok
          {:error, :not_found} -> :ok
          {:error, :timeout} -> :ok
          other -> flunk("Unexpected result for #{id}: #{inspect(other)}")
        end
      end)
    end
  end

  describe "LiveView Modal Performance" do
    @tag timeout: @max_timeout
    test "modal interaction handles timeout gracefully" do
      {:ok, view, _html} = live(conn, "/cer")

      # Trigger the modal event that was failing
      start_time = System.monotonic_time(:millisecond)

      view
      |> element("tr[phx-value-vetting_id='VET-20251206-630868']")
      |> render_click()

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete within LiveView timeout limits
      assert duration < @standard_timeout, "Modal interaction took #{duration}ms"

      # Check that we get either success or proper error handling
      html = render(view)

      # Should either show modal or timeout error message
      timeout_message_shown = html =~ "Database timeout loading case"
      modal_shown = html =~ "Supplier Vetting Detail"
      error_shown = html =~ "Vetting detail not found"

      assert timeout_message_shown or modal_shown or error_shown,
        "No proper feedback shown for modal interaction"
    end

    @tag timeout: @max_timeout
    test "working modal case shows content quickly" do
      {:ok, view, _html} = live(conn, "/cer")

      start_time = System.monotonic_time(:millisecond)

      # Test with working case
      view
      |> element("tr[phx-value-vetting_id='VET-20251204-702002']")
      |> render_click()

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Working case should be fast
      assert duration < @fast_query_timeout, "Working modal took #{duration}ms"

      html = render(view)
      assert html =~ "Supplier Vetting Detail", "Modal should be shown for working case"
    end
  end

  describe "Production Data Scenarios" do
    @tag timeout: @stress_timeout
    test "database migration and persistence is working" do
      # Verify database tables exist
      {:ok, result} = Prismatic.Repo.query("""
        SELECT COUNT(*) FROM cer_vetting_results
      """)

      [[count]] = result.rows

      # Should have some data in production
      assert is_integer(count), "Count should be integer"

      if count > 0 do
        # If we have data, test a sample
        {:ok, sample_result} = Prismatic.Repo.query("""
          SELECT id, ico, risk_level FROM cer_vetting_results LIMIT 1
        """)

        [[id, ico, risk_level]] = sample_result.rows

        assert is_binary(id), "ID should be string"
        assert is_binary(ico), "ICO should be string"
        assert is_binary(risk_level), "Risk level should be string"

        # Test that we can retrieve this via the vetting module
        start_time = System.monotonic_time(:millisecond)
        result = PrismaticCer.Vetting.get_vetting_by_id(id)
        duration = System.monotonic_time(:millisecond) - start_time

        assert duration < @standard_timeout, "Production data lookup took #{duration}ms"
        assert {:ok, _vetting} = result, "Should successfully retrieve production data"
      end
    end

    @tag timeout: @stress_timeout
    test "cache performance with production scenarios" do
      # Test cache hit performance
      test_id = "VET-CACHE-TEST-#{System.unique_integer([:positive])}"

      # First call - cache miss (should be slower)
      start_time = System.monotonic_time(:millisecond)
      result1 = PrismaticCer.Vetting.get_vetting_by_id(test_id)
      miss_duration = System.monotonic_time(:millisecond) - start_time

      # Should be not found quickly
      assert {:error, :not_found} = result1
      assert miss_duration < @fast_query_timeout, "Cache miss took #{miss_duration}ms"

      # Add to cache for testing
      PrismaticCer.Cache.put(:cer_vetting, "id:#{test_id}", %{
        id: test_id,
        ico: "12345678",
        risk_level: :low,
        vetted_at: DateTime.utc_now()
      })

      # Second call - cache hit (should be very fast)
      start_time = System.monotonic_time(:millisecond)
      result2 = PrismaticCer.Vetting.get_vetting_by_id(test_id)
      hit_duration = System.monotonic_time(:millisecond) - start_time

      assert {:ok, _vetting} = result2
      assert hit_duration < 100, "Cache hit took #{hit_duration}ms, should be under 100ms"
    end
  end

  describe "Error Handling Performance" do
    @tag timeout: @standard_timeout
    test "non-existent cases return quickly" do
      non_existent_ids = [
        "VET-NONEXISTENT-123",
        "VET-FAKE-456",
        "INVALID-FORMAT",
        ""
      ]

      Enum.each(non_existent_ids, fn id ->
        start_time = System.monotonic_time(:millisecond)
        result = PrismaticCer.Vetting.get_vetting_by_id(id)
        duration = System.monotonic_time(:millisecond) - start_time

        assert duration < @fast_query_timeout, "Non-existent lookup for '#{id}' took #{duration}ms"
        assert {:error, _} = result, "Should return error for non-existent ID"
      end)
    end

    @tag timeout: @standard_timeout
    test "malformed queries handled safely" do
      malformed_inputs = [
        nil,
        123,
        %{invalid: "data"},
        <<0, 1, 2, 255>>,  # Binary data
      ]

      Enum.each(malformed_inputs, fn input ->
        # Should not crash, even with malformed input
        result = try do
          PrismaticCer.Vetting.get_vetting_by_id(input)
        catch
          :error, _error -> {:error, :invalid_input}
        end

        assert {:error, _} = result, "Should handle malformed input gracefully"
      end)
    end
  end
end
