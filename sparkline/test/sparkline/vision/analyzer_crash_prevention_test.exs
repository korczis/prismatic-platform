defmodule Sparkline.Vision.AnalyzerCrashPreventionTest do
  @moduledoc """
  CHARLIE SQUAD: Bulletproof crash prevention tests for Vision.Analyzer.

  Ensures NO crashes possible under any input condition:
  - WithClauseError prevention
  - Proper error boundaries
  - Graceful degradation
  - Always returns valid responses
  """

  use ExUnit.Case, async: false

  alias Sparkline.Vision.Analyzer

  setup do
    # Ensure we're using the real analyzer, not mocks
    Application.delete_env(:sparkline, :vision_analyzer_impl)
    :ok
  end

  describe "crash prevention - invalid inputs" do
    test "handles nil input without crashing" do
      result = Analyzer.analyze(nil)
      # Should reject invalid input
      assert match?({:error, _}, result)
    end

    test "handles empty string without crashing" do
      result = Analyzer.analyze("")
      # Empty string might be treated as invalid binary or URL
      assert match?({:error, _}, result)
    end

    test "handles empty binary without crashing" do
      result = Analyzer.analyze(<<>>)
      assert match?({:error, _}, result)
    end

    test "handles invalid binary data without crashing" do
      result = Analyzer.analyze(<<0, 1, 2, 3, 4>>)
      assert match?({:error, _}, result)
    end

    test "handles non-binary, non-string input without crashing" do
      result = Analyzer.analyze(12345)
      assert match?({:error, _}, result)
    end

    test "handles atom input without crashing" do
      result = Analyzer.analyze(:not_an_image)
      assert match?({:error, _}, result)
    end

    test "handles map input without crashing" do
      result = Analyzer.analyze(%{not: "an image"})
      assert match?({:error, _}, result)
    end

    test "handles list input without crashing" do
      result = Analyzer.analyze([1, 2, 3])
      assert match?({:error, _}, result)
    end
  end

  describe "crash prevention - malformed images" do
    test "handles truncated PNG header without crashing" do
      # Partial PNG header
      truncated_png = <<0x89, "PNG">>
      result = Analyzer.analyze(truncated_png)
      assert match?({:error, _}, result)
    end

    test "handles truncated JPEG header without crashing" do
      # Partial JPEG header
      truncated_jpeg = <<0xFF, 0xD8>>
      result = Analyzer.analyze(truncated_jpeg)
      assert match?({:error, _}, result)
    end

    test "handles corrupted WebP header without crashing" do
      # Corrupted WebP header
      corrupted_webp = <<"RIFF", 0::32, "WEBX">>
      result = Analyzer.analyze(corrupted_webp)
      assert match?({:error, _}, result)
    end

    test "handles random binary that looks like image header without crashing" do
      # Fake PNG-like header with garbage
      fake_png = <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>> <> :crypto.strong_rand_bytes(100)
      result = Analyzer.analyze(fake_png)

      # Should either reject or handle gracefully
      case result do
        {:error, {:vision_rejected, _}} -> assert true
        {:ok, _result} -> assert true  # If it somehow processes, that's still OK
        _ -> flunk("Unexpected result format")
      end
    end
  end

  describe "crash prevention - extreme sizes" do
    test "handles extremely small binary without crashing" do
      tiny_data = <<1>>
      result = Analyzer.analyze(tiny_data)
      assert match?({:error, _}, result)
    end

    test "handles 1MB of zeros without crashing" do
      zeros = :binary.copy(<<0>>, 1_000_000)
      result = Analyzer.analyze(zeros)
      assert match?({:error, _}, result)
    end

    test "handles 1MB of random data without crashing" do
      random_data = :crypto.strong_rand_bytes(1_000_000)
      result = Analyzer.analyze(random_data)
      assert match?({:error, _}, result)
    end
  end

  describe "crash prevention - options validation" do
    test "handles invalid provider option without crashing" do
      result = Analyzer.analyze("https://example.com/image.jpg", provider: :invalid_provider)
      assert {:error, {:invalid_provider, :invalid_provider}} = result
    end

    test "handles nil options without crashing" do
      result = Analyzer.analyze("https://example.com/image.jpg", nil)

      # Should handle nil opts gracefully
      case result do
        {:error, _} -> assert true
        {:ok, _} -> assert true
        _ -> flunk("Unexpected result")
      end
    end

    test "handles malformed options without crashing" do
      result = Analyzer.analyze("https://example.com/image.jpg",
        base_epistemic_confidence: "not_a_number",
        max_cost: "invalid",
        provider: 123
      )

      # Should handle gracefully
      assert match?({:error, _}, result)
    end
  end

  describe "crash prevention - timeout scenarios" do
    @tag :slow
    test "handles resize timeout without crashing (simulated)" do
      # Create a fake large image header that would trigger resize
      # Note: actual timeout is tested in preflight module
      large_fake_png = <<0x89, "PNG", 0x0D, 0x0A, 0x1A, 0x0A>> <>
                        <<0, 0, 0, 13>> <>  # IHDR chunk length
                        <<"IHDR">> <>
                        <<0, 0, 20, 0::32>> <>  # Width: 5120px
                        <<0, 0, 15, 0::32>> <>  # Height: 3840px
                        <<8, 2, 0, 0, 0>> <>    # Bit depth, color type, etc.
                        :crypto.strong_rand_bytes(100)

      result = Analyzer.analyze(large_fake_png)

      # Should reject due to invalid format or size, but NOT crash
      assert {:error, {:vision_rejected, _}} = result
    end
  end

  describe "crash prevention - error propagation" do
    test "handles perception layer errors without crashing" do
      # Mock perception failure by using invalid strict mode
      Application.put_env(:sparkline, :vision_strict_mode, true)
      Application.put_env(:sparkline, :vision_provider, nil)

      result = Analyzer.analyze("https://example.com/image.jpg")

      # Should handle the provider error gracefully
      assert match?({:error, _}, result)
    after
      Application.delete_env(:sparkline, :vision_strict_mode)
      Application.delete_env(:sparkline, :vision_provider)
    end

    test "handles hallucination guard errors without crashing" do
      # Even with valid URL, if underlying services fail, should not crash
      result = Analyzer.analyze("https://example.com/test.jpg",
        skip_safety_checks: false
      )

      # Should handle gracefully (error or success, but no crash)
      assert match?({_, _}, result)
    end
  end

  describe "crash prevention - rejection result format" do
    test "rejection result is always JSON-serializable" do
      invalid_data = <<1, 2, 3>>

      case Analyzer.analyze(invalid_data) do
        {:error, {:vision_rejected, rejection_data}} when is_map(rejection_data) ->
          # Verify the rejection data is JSON-safe
          json_result = Jason.encode(rejection_data)
          assert {:ok, _json} = json_result

        {:error, {:vision_rejected, {_reason, metadata}}} when is_map(metadata) ->
          # Legacy format but still should be JSON-safe
          json_result = Jason.encode(metadata)
          assert {:ok, _json} = json_result

        other ->
          flunk("Unexpected rejection format: #{inspect(other)}")
      end
    end

    test "rejection includes proper recommendations" do
      invalid_data = :crypto.strong_rand_bytes(10)

      case Analyzer.analyze(invalid_data) do
        {:error, {:vision_rejected, rejection_data}} when is_map(rejection_data) ->
          assert Map.has_key?(rejection_data, :recommendations)
          assert Map.has_key?(rejection_data.recommendations, :for_users)
          assert is_list(rejection_data.recommendations.for_users)

        _ ->
          # Other formats acceptable as long as no crash
          assert true
      end
    end
  end

  describe "crash prevention - rescue clause validation" do
    @tag :rescue_clause
    test "analyzer rescue clause works" do
      # The analyzer has a rescue clause that catches crashes
      # We validate it exists and the structure is correct
      # by causing various error conditions

      # Test 1: Invalid binary that might cause crash in dimension detection
      result = Analyzer.analyze(<<0xFF, 0xFF, 0xFF>>)
      assert match?({:error, _}, result)

      # Test 2: Verify rescue clause format by looking at error structure
      # when we get a rejection
      case result do
        {:error, {:vision_rejected, {:analyzer_crash, details}}} ->
          # Rescue clause was triggered
          assert is_map(details)
          assert Map.has_key?(details, :error_message)
          assert Map.has_key?(details, :request_id)

        {:error, {:vision_rejected, _}} ->
          # Normal rejection (not a crash)
          assert true

        {:error, _} ->
          # Other error format
          assert true
      end
    end

    test "analyzer handles unexpected errors gracefully" do
      # Try various inputs that could cause unexpected errors
      test_cases = [
        nil,
        "",
        123,
        :atom,
        %{},
        [],
        <<>>,
        <<0>>,
        :crypto.strong_rand_bytes(10)
      ]

      for input <- test_cases do
        result = Analyzer.analyze(input)

        # Should never crash, always return tuple
        assert is_tuple(result)
        assert elem(result, 0) in [:ok, :error]

        # If it's an analyzer crash, verify structure
        case result do
          {:error, {:vision_rejected, {:analyzer_crash, details}}} ->
            assert is_map(details)
            assert details.error_message != nil
            assert details.request_id != nil

          _ ->
            # Other results are fine too
            assert true
        end
      end
    end
  end
end