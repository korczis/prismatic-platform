defmodule Sparkline.Vision.EdgeCasesTest do
  @moduledoc """
  Edge case testing suite for Vision analysis system.
  Tests boundary conditions, invalid inputs, and system resilience.
  """

  use Sparkline.DataCase, async: true

  alias Sparkline.Vision.Analyzer

  @max_cost_per_analysis Decimal.new("0.30")

  describe "edge cases and boundary conditions" do
    test "handles empty image data" do
      assert {:error, :invalid_image} = Analyzer.analyze("")
      assert {:error, :invalid_image} = Analyzer.analyze(nil)
    end

    test "handles malformed image URL" do
      assert {:error, :invalid_url} = Analyzer.analyze("not-a-url")
      assert {:error, :invalid_url} = Analyzer.analyze("htp://missing-t.com/image.png")
      assert {:error, :invalid_url} = Analyzer.analyze("//no-protocol.com/image.png")
      assert {:error, :invalid_url} = Analyzer.analyze("file:///etc/passwd")
    end

    test "handles extremely large images gracefully" do
      # Create a mock large image (simulate 100MB)
      large_image_mock = String.duplicate("A", 100_000_000)

      # Should either resize or fail gracefully
      result = Analyzer.analyze(large_image_mock, max_image_size: 10_000_000)

      case result do
        {:error, :image_too_large} ->
          assert true

        {:ok, %{warnings: warnings}} ->
          assert "Image resized" in warnings

        _ ->
          flunk("Expected either :image_too_large error or success with 'Image resized' warning")
      end
    end

    test "handles corrupted image data" do
      # Test with corrupted PNG header
      corrupted_png =
        <<0x89, 0x50, 0x4E, 0x47, 0xFF, 0xFF, 0xFF, 0xFF>> <>
          String.duplicate(<<0>>, 100)

      assert {:error, :invalid_image_format} = Analyzer.analyze(corrupted_png)

      # Test with corrupted JPEG header
      corrupted_jpeg =
        <<0xFF, 0xD8, 0xFF, 0x00>> <>
          String.duplicate(<<0>>, 100)

      assert {:error, :invalid_image_format} = Analyzer.analyze(corrupted_jpeg)
    end

    test "handles images with no text (pure visual)" do
      # Mock an image with no text content
      opts = [
        skip_ocr: true,
        base_epistemic_confidence: 0.5
      ]

      # Should still provide visual analysis
      {:ok, result} = Analyzer.analyze("https://example.com/pure-visual.jpg", opts)

      assert result.ocr_results == nil or result.ocr_results == %{}
      assert result.vision_results != nil
      # Limited by epistemic confidence
      assert result.confidence.final <= 0.5
    end

    test "handles images with only symbols/emojis" do
      # Test OCR with non-text characters
      opts = [
        base_epistemic_confidence: 0.3,
        test_mode: true,
        mock_ocr_response: %{
          text: "🎉 ⚡ ✨ 🔥 💯",
          regions: [
            %{text: "🎉", confidence: 0.2},
            %{text: "⚡", confidence: 0.2}
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/emojis.jpg", opts)

      # Should handle emoji text gracefully
      assert result.ocr_results != nil
      # Low confidence for symbols
      assert result.confidence.ocr_quality < 0.5
    end

    test "handles very low quality scans" do
      # All regions should be marked as [UNREADABLE]
      opts = [
        base_epistemic_confidence: 0.2,
        test_mode: true,
        mock_ocr_response: %{
          text: "[UNREADABLE] [UNREADABLE] [UNREADABLE]",
          regions: [
            %{text: "[UNREADABLE]", confidence: 0.1},
            %{text: "[UNREADABLE]", confidence: 0.05},
            %{text: "[UNREADABLE]", confidence: 0.08}
          ]
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/blurry.jpg", opts)

      assert result.ocr_results.text =~ "[UNREADABLE]"
      # Very low confidence
      assert result.confidence.final <= 0.2
      assert "Low quality scan detected" in result.warnings
    end

    test "handles API timeout gracefully" do
      # Mock slow API response
      opts = [
        # 100ms timeout
        timeout: 100,
        test_mode: true,
        # Simulate 200ms delay
        mock_delay: 200
      ]

      assert {:error, :timeout} = Analyzer.analyze("https://example.com/image.jpg", opts)
    end

    test "handles API rate limiting" do
      # Mock 429 response
      opts = [
        test_mode: true,
        mock_response: {:error, :rate_limited, retry_after: 60}
      ]

      result = Analyzer.analyze("https://example.com/image.jpg", opts)

      assert match?({:error, :rate_limited}, result) or
               match?({:error, {:rate_limited, _}}, result)
    end

    test "handles cost budget exceeded mid-analysis" do
      # Start with cost near limit
      opts = [
        base_epistemic_confidence: 0.7,
        # Very low budget
        max_cost: Decimal.new("0.05"),
        include_ocr: true,
        skip_algorithmic: false
      ]

      # Should stop analysis and return partial results
      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      assert Decimal.compare(result.cost.total, Decimal.new("0.05")) in [:lt, :eq]
      assert "Cost limit approached, some features skipped" in result.warnings
    end

    test "handles base confidence = 0.0 edge case" do
      # Edge case: no epistemic confidence
      opts = [base_epistemic_confidence: 0.0]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      assert result.confidence.final == 0.0
      assert result.confidence.epistemic_base == 0.0
      assert "Zero epistemic confidence" in result.warnings
    end

    test "handles base confidence = 1.0 edge case" do
      # Edge case: perfect epistemic confidence (should still be capped)
      opts = [base_epistemic_confidence: 1.0]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should still be limited by other factors
      assert result.confidence.final <= 1.0
      assert result.confidence.epistemic_base == 1.0
      # Perfect confidence should trigger warning
      assert "Unusually high epistemic confidence" in result.warnings
    end

    test "handles missing required parameters gracefully" do
      # Test with various missing/nil options
      assert {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", [])
      # Default value
      assert result.confidence.epistemic_base == 0.5

      # Test with nil options
      assert {:ok, _} = Analyzer.analyze("https://example.com/image.jpg", nil)
    end

    test "handles concurrent analysis requests" do
      # Run multiple analyses in parallel
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            Analyzer.analyze("https://example.com/image#{i}.jpg",
              base_epistemic_confidence: 0.5 + i * 0.01
            )
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should complete successfully
      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end

    test "handles invalid provider selection" do
      opts = [provider: :nonexistent_provider]

      # Should fallback to auto or error gracefully
      result = Analyzer.analyze("https://example.com/image.jpg", opts)

      assert match?({:ok, _}, result) or match?({:error, :invalid_provider}, result)
    end

    test "handles network failures during image fetch" do
      # Unreachable URL
      result = Analyzer.analyze("https://192.0.2.0/unreachable.jpg", timeout: 1000)

      assert match?({:error, :network_error}, result) or
               match?({:error, :unreachable}, result) or
               match?({:error, :timeout}, result)
    end

    test "handles unsupported image formats" do
      test_cases = [
        "https://example.com/image.bmp",
        "https://example.com/image.tiff",
        "https://example.com/image.webp",
        "https://example.com/document.pdf",
        "https://example.com/video.mp4"
      ]

      for url <- test_cases do
        result = Analyzer.analyze(url)

        # Should either convert or reject
        case result do
          {:error, :unsupported_format} ->
            assert true

          {:ok, analysis} ->
            assert "Format converted" in Map.get(analysis, :warnings, [])

          _ ->
            flunk(
              "Expected either :unsupported_format error or success with 'Format converted' warning"
            )
        end
      end
    end

    test "handles recursive cost calculations" do
      # Ensure cost calculations don't overflow or loop
      opts = [
        base_epistemic_confidence: 0.5,
        # Huge but valid number
        max_cost: Decimal.new("999999999.99")
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Cost should still be reasonable and capped at $0.30
      assert Decimal.compare(result.cost.total, @max_cost_per_analysis) in [:lt, :eq]
    end

    test "handles special characters in image URLs" do
      test_urls = [
        "https://example.com/image%20with%20spaces.jpg",
        "https://example.com/image(with)parens.jpg",
        "https://example.com/image[with]brackets.jpg",
        "https://example.com/image#with-fragment.jpg",
        "https://example.com/image?param=value&other=123"
      ]

      for url <- test_urls do
        result = Analyzer.analyze(url)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "handles analysis with all optional features disabled" do
      opts = [
        skip_ocr: true,
        skip_safety_checks: true,
        skip_algorithmic: true,
        base_epistemic_confidence: 0.5
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should still provide basic vision analysis
      assert result.vision_results != nil
      assert result.cost.total > Decimal.new("0")
      assert result.confidence.final > 0
    end

    test "handles rapid configuration changes" do
      # Test system stability with rapid config changes
      configs = [
        [base_epistemic_confidence: 0.1],
        [base_epistemic_confidence: 0.9],
        [provider: :openai],
        [provider: :anthropic],
        [skip_ocr: true],
        [skip_ocr: false],
        [max_cost: Decimal.new("0.10")],
        [max_cost: Decimal.new("0.30")]
      ]

      for config <- configs do
        assert match?({:ok, _}, Analyzer.analyze("https://example.com/image.jpg", config))
      end
    end
  end

  describe "decimal precision edge cases" do
    test "handles very small cost increments" do
      opts = [
        test_mode: true,
        mock_costs: %{
          ocr: Decimal.new("0.00001"),
          vision: Decimal.new("0.00002"),
          safety: Decimal.new("0.00001")
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should maintain precision
      assert Decimal.compare(result.cost.total, Decimal.new("0.00004")) == :eq
    end

    test "handles cost accumulation near limit" do
      opts = [
        test_mode: true,
        mock_costs: %{
          ocr: Decimal.new("0.29999"),
          vision: Decimal.new("0.00001")
        }
      ]

      {:ok, result} = Analyzer.analyze("https://example.com/image.jpg", opts)

      # Should respect limit precisely
      assert Decimal.compare(result.cost.total, @max_cost_per_analysis) in [:lt, :eq]
    end
  end
end
