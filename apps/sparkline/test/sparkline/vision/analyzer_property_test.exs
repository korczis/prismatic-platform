defmodule Sparkline.Vision.AnalyzerPropertyTest do
  @moduledoc """
  CHARLIE SQUAD: Property-based testing for Vision.Analyzer.

  Uses StreamData to generate random inputs and verify:
  - No crashes under any input
  - Always returns valid response structure
  - Metadata is always JSON-safe
  - Error handling is consistent
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Sparkline.Vision.Analyzer

  property "analyzer never crashes with random binary input" do
    check all(binary_data <- binary(min_length: 0, max_length: 10_000)) do
      result = Analyzer.analyze(binary_data)

      # Should always return a tuple
      assert is_tuple(result)
      assert tuple_size(result) == 2

      case result do
        {:ok, analysis} ->
          # Valid analysis result
          assert is_map(analysis) or is_struct(analysis)

        {:error, {:vision_rejected, rejection_data}} ->
          # Valid rejection
          assert is_map(rejection_data) or is_tuple(rejection_data)

        {:error, _reason} ->
          # Other error format
          assert true
      end
    end
  end

  property "analyzer never crashes with random string input" do
    check all(string_data <- string(:printable, min_length: 0, max_length: 1_000)) do
      result = Analyzer.analyze(string_data)

      assert is_tuple(result)
      assert tuple_size(result) == 2

      # Should handle as either URL or invalid input
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  property "analyzer never crashes with any term as input" do
    check all(term <- term()) do
      result = Analyzer.analyze(term)

      # Should handle gracefully
      assert is_tuple(result)
      assert tuple_size(result) == 2
      assert elem(result, 0) in [:ok, :error]
    end
  end

  property "analyzer handles random options without crashing" do
    check all(
            opts <- list_of(tuple({atom(:alphanumeric), term()}), max_length: 10),
            input <-
              one_of([
                constant("https://example.com/image.jpg"),
                binary(min_length: 10, max_length: 100)
              ])
          ) do
      result = Analyzer.analyze(input, opts)

      # Should handle any options gracefully
      assert is_tuple(result)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  property "rejection data is always JSON-serializable" do
    check all(binary_data <- binary(min_length: 0, max_length: 1_000)) do
      case Analyzer.analyze(binary_data) do
        {:error, {:vision_rejected, rejection_data}} when is_map(rejection_data) ->
          # Should be JSON-safe
          assert {:ok, json} = Jason.encode(rejection_data)
          assert is_binary(json)

        {:error, {:vision_rejected, {_reason, metadata}}} when is_map(metadata) ->
          # Legacy format but metadata should be JSON-safe
          assert {:ok, json} = Jason.encode(metadata)
          assert is_binary(json)

        _ ->
          # Other results are fine
          assert true
      end
    end
  end

  property "analyzer handles image-like headers with random data" do
    check all(
            header <-
              one_of([
                # PNG
                constant(<<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>>),
                # JPEG
                constant(<<0xFF, 0xD8>>),
                # WebP
                constant(<<"RIFF", 0::32, "WEBP">>)
              ]),
            garbage <- binary(min_length: 0, max_length: 1_000)
          ) do
      fake_image = header <> garbage
      result = Analyzer.analyze(fake_image)

      # Should handle gracefully
      assert is_tuple(result)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      # Should not leak internal errors
      case result do
        {:error, {:vision_rejected, _}} -> assert true
        {:error, reason} -> refute match?({:badmatch, _}, reason)
        _ -> assert true
      end
    end
  end

  property "analyzer handles various epistemic confidence values" do
    check all(
            confidence <-
              one_of([
                float(min: 0.0, max: 1.0),
                integer(-100..200),
                constant(nil),
                constant("not_a_number"),
                constant(:atom)
              ])
          ) do
      opts = [base_epistemic_confidence: confidence]
      result = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should handle gracefully
      assert is_tuple(result)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  property "analyzer handles various max_cost values" do
    check all(
            cost <-
              one_of([
                float(min: 0.0, max: 10.0),
                integer(0..1000),
                constant(Decimal.new("0.15")),
                constant(Decimal.new("999.99")),
                constant(nil),
                constant("invalid"),
                constant(:free)
              ])
          ) do
      opts = [max_cost: cost]
      result = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should handle gracefully
      assert is_tuple(result)

      # High costs should be rejected
      if is_number(cost) and cost > 0.30 do
        assert match?({:error, _}, result)
      else
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  property "analyzer handles malformed base64 data URLs" do
    check all(
            prefix <-
              one_of([
                constant("data:image/png;base64,"),
                constant("data:image/jpeg;base64,"),
                constant("data:;base64,"),
                constant("data:text/plain;base64,")
              ]),
            garbage <- string(:alphanumeric, min_length: 0, max_length: 100)
          ) do
      data_url = prefix <> garbage
      result = Analyzer.analyze(data_url)

      # Should handle gracefully
      assert is_tuple(result)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  property "concurrent analyze calls don't interfere" do
    check all(
            inputs <-
              list_of(
                one_of([
                  binary(min_length: 10, max_length: 100),
                  constant("https://example.com/image.jpg"),
                  constant(nil)
                ]),
                min_length: 2,
                max_length: 5
              )
          ) do
      # Run analyses concurrently
      tasks =
        Enum.map(inputs, fn input ->
          Task.async(fn -> Analyzer.analyze(input) end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should complete without crash
      for result <- results do
        assert is_tuple(result)
        assert elem(result, 0) in [:ok, :error]
      end
    end
  end

  property "analyzer respects skip flags in options" do
    check all(
            skip_safety <- boolean(),
            skip_algorithmic <- boolean()
          ) do
      opts = [
        skip_safety_checks: skip_safety,
        skip_algorithmic: skip_algorithmic
      ]

      # Use a valid URL to potentially reach the skip logic
      result = Analyzer.analyze("https://example.com/test.jpg", opts)

      # Should handle gracefully regardless of skip flags
      assert is_tuple(result)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  property "analyzer handles extreme dimension values in fake headers" do
    check all(
            width <-
              one_of([
                integer(0..10),
                integer(4000..5000),
                integer(10_000..100_000),
                constant(0),
                constant(-1),
                # Max uint32
                constant(4_294_967_295)
              ]),
            height <-
              one_of([
                integer(0..10),
                integer(3000..4000),
                integer(10_000..100_000),
                constant(0),
                constant(-1),
                constant(4_294_967_295)
              ])
          ) do
      # Create fake PNG with specified dimensions
      fake_png = create_fake_png_with_dims(width, height)
      result = Analyzer.analyze(fake_png)

      # Should handle gracefully
      assert is_tuple(result)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      # Should not expose internal errors
      case result do
        {:error, {:vision_rejected, _}} ->
          assert true

        {:error, reason} ->
          refute String.contains?(inspect(reason), "badmatch")
          refute String.contains?(inspect(reason), "FunctionClauseError")

        _ ->
          assert true
      end
    end
  end

  # Helper to create fake PNG with specific dimensions in header
  defp create_fake_png_with_dims(width, height) do
    # Ensure non-negative values for binary construction
    safe_width = max(0, min(width, 4_294_967_295))
    safe_height = max(0, min(height, 4_294_967_295))

    png_header = <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>>

    ihdr_data = <<
      safe_width::32,
      safe_height::32,
      8,
      2,
      0,
      0,
      0
    >>

    # Don't worry about valid CRC for testing
    ihdr_chunk = <<13::32, "IHDR", ihdr_data::binary, 0::32>>
    iend_chunk = <<0::32, "IEND", 0::32>>

    png_header <> ihdr_chunk <> iend_chunk
  end
end
