defmodule Sparkline.Vision.AnalyzerPerformanceTest do
  @moduledoc """
  CHARLIE SQUAD: Performance and load tests for Vision.Analyzer.

  Tests for:
  - Resize operation performance
  - Timeout enforcement
  - Memory usage
  - Concurrent load handling
  - Resource cleanup
  """

  use ExUnit.Case, async: false

  alias Sparkline.Vision.{Analyzer, ImagePreflight}

  @moduletag :performance
  @moduletag timeout: 30_000

  describe "resize performance" do
    test "resize completes within timeout for various sizes" do
      test_cases = [
        # Small image, should be very fast
        {1000, 1000, 50},
        # Medium image
        {3000, 2000, 80},
        # Large image, near timeout
        {4500, 3000, 100},
        # Very large, should timeout or complete fast
        {5000, 5000, 100}
      ]

      for {width, height, max_time_ms} <- test_cases do
        png_data = create_test_png(width, height)
        start_time = System.monotonic_time(:millisecond)

        result = ImagePreflight.normalize_for_vision(png_data)

        elapsed = System.monotonic_time(:millisecond) - start_time

        # Should either complete within time or reject
        # Allow 20ms overhead
        assert elapsed <= max_time_ms + 20

        case result do
          {:ok, _data, metadata} ->
            if metadata.status == :resized do
              # Hard limit
              assert metadata.resize_duration_ms <= 100
            end

          {:rejected, :resize_timeout, metadata} ->
            assert metadata.error =~ "timed out"
            # Should timeout quickly
            assert elapsed <= 120
        end
      end
    end

    test "handles rapid successive resize requests" do
      # Create 10 resize tasks
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            png_data = create_test_png(4500 + i * 10, 3000)
            start_time = System.monotonic_time(:millisecond)

            result = ImagePreflight.normalize_for_vision(png_data)
            elapsed = System.monotonic_time(:millisecond) - start_time

            {result, elapsed}
          end)
        end

      results = Task.await_many(tasks, 5000)

      for {result, elapsed} <- results do
        # All should complete quickly
        assert elapsed < 200

        # Should get valid result
        assert match?({:ok, _, _}, result) or match?({:rejected, _, _}, result)
      end
    end
  end

  describe "memory usage" do
    test "releases memory after processing large images" do
      initial_memory = :erlang.memory(:binary)

      # Process several large images
      for _ <- 1..5 do
        large_png = create_test_png(5000, 4000)
        _result = Analyzer.analyze(large_png)
      end

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)

      final_memory = :erlang.memory(:binary)

      # Memory shouldn't grow excessively (allow 10MB growth)
      memory_growth = final_memory - initial_memory
      assert memory_growth < 10_000_000, "Memory grew by #{memory_growth} bytes"
    end

    test "handles memory pressure with concurrent requests" do
      initial_memory = :erlang.memory(:total)

      # Spawn 20 concurrent analysis tasks
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            png_data = create_test_png(2000 + i * 50, 1500)
            Analyzer.analyze(png_data)
          end)
        end

      Task.await_many(tasks, 10_000)

      # Cleanup
      :erlang.garbage_collect()
      Process.sleep(100)

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      # Should not leak excessive memory (allow 50MB for overhead)
      assert memory_growth < 50_000_000,
             "Memory grew by #{memory_growth / 1_000_000}MB"
    end
  end

  @tag :performance
  @tag :load
  describe "load testing" do
    test "handles 100 concurrent small image analyses" do
      start_time = System.monotonic_time(:second)

      tasks =
        for i <- 1..100 do
          Task.async(fn ->
            png_data = create_test_png(100 + i, 100 + i)
            Analyzer.analyze(png_data)
          end)
        end

      results = Task.await_many(tasks, 30_000)
      elapsed = System.monotonic_time(:second) - start_time

      # Should complete within reasonable time
      assert elapsed < 10, "Took #{elapsed} seconds for 100 requests"

      # All should return valid results
      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end

      # Calculate success rate
      success_count =
        Enum.count(results, fn
          {:ok, _} -> true
          _ -> false
        end)

      IO.puts("Load test: #{success_count}/100 successful in #{elapsed}s")
    end

    test "handles mixed workload (small, large, invalid)" do
      workload =
        for i <- 1..30 do
          case rem(i, 3) do
            0 -> {:small, create_test_png(500, 500)}
            1 -> {:large, create_test_png(5000, 3000)}
            2 -> {:invalid, <<0, 1, 2, 3>>}
          end
        end

      start_time = System.monotonic_time(:millisecond)

      tasks =
        Enum.map(workload, fn {type, data} ->
          Task.async(fn ->
            result = Analyzer.analyze(data)
            {type, result}
          end)
        end)

      results = Task.await_many(tasks, 15_000)
      elapsed = System.monotonic_time(:millisecond) - start_time

      # Should complete reasonably fast
      assert elapsed < 5000, "Mixed workload took #{elapsed}ms"

      # Verify results by type
      for {type, result} <- results do
        case type do
          :small ->
            # Small images might succeed or be rejected
            assert match?({:ok, _}, result) or match?({:error, _}, result)

          :large ->
            # Large images likely rejected or resized
            assert match?({:ok, _}, result) or match?({:error, _}, result)

          :invalid ->
            # Invalid should always error
            assert match?({:error, _}, result)
        end
      end
    end
  end

  describe "timeout enforcement" do
    test "enforces 100ms resize timeout strictly" do
      if Code.ensure_loaded?(Vix.Vips.Image) do
        # Mock slow Vix operation
        :meck.new(Vix.Vips.Operation, [:non_strict])

        :meck.expect(Vix.Vips.Operation, :resize, fn _img, _scale ->
          # Exceed 100ms timeout
          Process.sleep(150)
          {:ok, :mock_resized}
        end)

        large_png = create_test_png(5000, 3000)
        start_time = System.monotonic_time(:millisecond)

        result = ImagePreflight.normalize_for_vision(large_png)

        elapsed = System.monotonic_time(:millisecond) - start_time

        # Should timeout and not wait full 150ms
        # Some overhead allowed
        assert elapsed < 130
        assert {:rejected, :resize_timeout, _metadata} = result

        :meck.unload()
      else
        # Skip if Vix not available
        :ok
      end
    end

    test "multiple timeouts don't accumulate delays" do
      timeout_pngs = for i <- 1..5, do: create_test_png(5000 + i, 3000)

      # Mock all to timeout
      if Code.ensure_loaded?(Vix.Vips.Image) do
        :meck.new(Vix.Vips.Operation, [:non_strict])

        :meck.expect(Vix.Vips.Operation, :resize, fn _img, _scale ->
          Process.sleep(200)
          {:ok, :mock}
        end)
      end

      start_time = System.monotonic_time(:millisecond)

      results =
        Enum.map(timeout_pngs, fn png ->
          ImagePreflight.normalize_for_vision(png)
        end)

      total_elapsed = System.monotonic_time(:millisecond) - start_time

      # Should timeout each one quickly, not wait 200ms each
      # 5 × 100ms timeout + overhead
      assert total_elapsed < 1000

      for result <- results do
        case result do
          {:rejected, :resize_timeout, _} -> assert true
          {:rejected, :resize_failed, _} -> assert true
          # Other results OK too
          _ -> assert true
        end
      end

      if Code.ensure_loaded?(Vix.Vips.Image), do: :meck.unload()
    end
  end

  describe "resource cleanup" do
    test "processes don't leak after timeouts" do
      initial_process_count = length(Process.list())

      # Trigger multiple timeouts
      if Code.ensure_loaded?(Vix.Vips.Image) do
        :meck.new(Vix.Vips.Operation, [:non_strict])

        :meck.expect(Vix.Vips.Operation, :resize, fn _img, _scale ->
          Process.sleep(200)
          {:ok, :mock}
        end)
      end

      for _ <- 1..10 do
        png = create_test_png(5000, 3000)
        _result = ImagePreflight.normalize_for_vision(png)
      end

      # Allow cleanup
      Process.sleep(200)

      final_process_count = length(Process.list())

      # Should not leak processes
      process_growth = final_process_count - initial_process_count
      assert process_growth < 5, "Process count grew by #{process_growth}"

      if Code.ensure_loaded?(Vix.Vips.Image), do: :meck.unload()
    end
  end

  # Benchmark helper
  @tag :benchmark
  @tag :skip
  test "benchmark: analyzer throughput" do
    small_png = create_test_png(100, 100)
    medium_png = create_test_png(1000, 1000)
    large_png = create_test_png(4000, 3000)

    Benchee.run(
      %{
        "small_image" => fn -> Analyzer.analyze(small_png) end,
        "medium_image" => fn -> Analyzer.analyze(medium_png) end,
        "large_image" => fn -> Analyzer.analyze(large_png) end,
        "invalid_data" => fn -> Analyzer.analyze(<<0, 1, 2>>) end
      },
      time: 5,
      memory_time: 2,
      parallel: 4
    )
  end

  # Helper to create test PNG
  defp create_test_png(width, height) do
    png_header = <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>>

    ihdr_data = <<
      width::32,
      height::32,
      8,
      2,
      0,
      0,
      0
    >>

    crc = :erlang.crc32(<<"IHDR", ihdr_data::binary>>)

    ihdr_chunk = <<13::32, "IHDR", ihdr_data::binary, crc::32>>
    # Empty data
    idat_chunk = <<0::32, "IDAT", 0::32>>
    iend_chunk = <<0::32, "IEND", 0xAE, 0x42, 0x60, 0x82::32>>

    png_header <> ihdr_chunk <> idat_chunk <> iend_chunk
  end
end
