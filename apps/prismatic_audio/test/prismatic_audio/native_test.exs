defmodule PrismaticAudio.NativeTest do
  use ExUnit.Case, async: true

  alias PrismaticAudio.Native

  doctest Native

  @moduletag capture_log: true

  describe "mathematical operations" do
    test "add/2 performs integer addition" do
      assert Native.add(2, 3) == 5
      assert Native.add(-1, 1) == 0
      assert Native.add(0, 0) == 0
      assert Native.add(-5, -10) == -15
      assert Native.add(1000, 2000) == 3000
    end

    test "add/2 handles edge cases" do
      # Test large numbers
      assert Native.add(1_000_000, 2_000_000) == 3_000_000
      assert Native.add(-1_000_000, 1_000_000) == 0

      # Test zero as identity
      assert Native.add(42, 0) == 42
      assert Native.add(0, -42) == -42
    end
  end

  describe "audio processing" do
    test "pcm16_to_float32/1 converts empty list" do
      assert Native.pcm16_to_float32([]) == []
    end

    test "pcm16_to_float32/1 converts single values correctly" do
      # Test edge values
      assert Native.pcm16_to_float32([0]) == [0.0]
      assert Native.pcm16_to_float32([32_767]) == [32_767 / 32_768.0]
      assert Native.pcm16_to_float32([-32_768]) == [-1.0]
    end

    test "pcm16_to_float32/1 converts multiple values" do
      input = [0, 16_384, -16_384, 32_767, -32_768]
      result = Native.pcm16_to_float32(input)

      assert length(result) == 5
      assert Enum.at(result, 0) == 0.0
      assert Enum.at(result, 1) == 16_384 / 32_768.0
      assert Enum.at(result, 2) == -16_384 / 32_768.0
      assert_in_delta(Enum.at(result, 3), 32_767 / 32_768.0, 0.001)
      assert Enum.at(result, 4) == -1.0
    end

    test "pcm16_to_float32/1 maintains value ranges" do
      # Test a range of values
      input = Enum.to_list(-1000..1000)
      result = Native.pcm16_to_float32(input)

      assert length(result) == length(input)

      for {original, converted} <- Enum.zip(input, result) do
        expected = original / 32_768.0
        assert_in_delta(converted, expected, 0.00001)
        assert converted >= -1.0
        assert converted <= 1.0
      end
    end

    test "normalize_audio/1 handles empty list" do
      assert Native.normalize_audio([]) == []
    end

    test "normalize_audio/1 handles single value" do
      assert Native.normalize_audio([0.5]) == [0.95]
      assert Native.normalize_audio([-0.3]) == [-0.95]
      assert Native.normalize_audio([0.0]) == [0.0]
    end

    test "normalize_audio/1 handles silent audio" do
      # Near-silent audio should remain unchanged
      silent = [0.0001, -0.0001, 0.0002]
      result = Native.normalize_audio(silent)
      assert result == silent
    end

    test "normalize_audio/1 scales audio to 0.95 max" do
      audio = [0.1, -0.2, 0.15, -0.1]
      result = Native.normalize_audio(audio)

      # absolute maximum
      max_input = 0.2
      expected_scale = 0.95 / max_input

      assert length(result) == 4
      assert_in_delta(Enum.at(result, 0), 0.1 * expected_scale, 0.001)
      assert_in_delta(Enum.at(result, 1), -0.2 * expected_scale, 0.001)
      assert_in_delta(Enum.at(result, 2), 0.15 * expected_scale, 0.001)
      assert_in_delta(Enum.at(result, 3), -0.1 * expected_scale, 0.001)

      # Maximum amplitude should be close to 0.95
      max_output = result |> Enum.map(&abs/1) |> Enum.max()
      assert_in_delta(max_output, 0.95, 0.01)
    end

    test "normalize_audio/1 preserves relative amplitudes" do
      audio = [1.0, 0.5, -0.8, 0.3]
      result = Native.normalize_audio(audio)

      # Original ratios should be preserved
      assert_in_delta(Enum.at(result, 1) / Enum.at(result, 0), 0.5, 0.01)
      assert_in_delta(Enum.at(result, 2) / Enum.at(result, 0), -0.8, 0.01)
      assert_in_delta(Enum.at(result, 3) / Enum.at(result, 0), 0.3, 0.01)
    end

    test "normalize_audio/1 handles large values" do
      audio = [5.0, -10.0, 3.0]
      result = Native.normalize_audio(audio)

      max_output = result |> Enum.map(&abs/1) |> Enum.max()
      assert_in_delta(max_output, 0.95, 0.01)

      # Should scale down proportionally
      expected_scale = 0.95 / 10.0
      assert_in_delta(Enum.at(result, 0), 5.0 * expected_scale, 0.001)
      assert_in_delta(Enum.at(result, 1), -10.0 * expected_scale, 0.001)
      assert_in_delta(Enum.at(result, 2), 3.0 * expected_scale, 0.001)
    end
  end

  describe "whisper NIF interface (stub mode)" do
    test "whisper_available/0 returns boolean" do
      result = Native.whisper_available()
      assert is_boolean(result)
      # In stub mode, should return false
      assert result == false
    end

    test "system_info/0 returns descriptive string" do
      info = Native.system_info()
      assert is_binary(info)
      assert String.length(info) > 0
      # In stub mode, should indicate NIF not loaded
      assert info == "NIF not loaded (stub mode)"
    end

    test "load_model/2 returns error in stub mode" do
      result = Native.load_model("/test/path.bin", true)
      assert {:error, msg} = result
      assert is_binary(msg)
      assert String.contains?(msg, "NIF not loaded")
    end

    test "load_model/2 handles different parameters" do
      test_cases = [
        {"/path1.bin", true},
        {"/path2.bin", false},
        {"", true},
        {"model.bin", false}
      ]

      for {path, gpu} <- test_cases do
        {:error, msg} = Native.load_model(path, gpu)
        assert is_binary(msg)
        assert String.contains?(msg, "NIF not loaded")
      end
    end

    test "transcribe/5 returns error in stub mode" do
      result = Native.transcribe("/model.bin", [0.0, 0.1], "en", 4, true)
      assert {:error, msg} = result
      assert is_binary(msg)
      assert String.contains?(msg, "NIF not loaded")
    end

    test "transcribe/5 handles various inputs" do
      test_cases = [
        {"/model1.bin", [], "en", 1, false},
        {"/model2.bin", [0.0, 0.5, -0.3], "cs", 4, true},
        {"", [1.0], "de", 8, false}
      ]

      for {path, audio, lang, threads, gpu} <- test_cases do
        {:error, msg} = Native.transcribe(path, audio, lang, threads, gpu)
        assert is_binary(msg)
        assert String.contains?(msg, "NIF not loaded")
      end
    end

    test "transcribe_with_model/4 returns error in stub mode" do
      fake_model = make_ref()
      result = Native.transcribe_with_model(fake_model, [0.0], "en", 2)
      assert {:error, msg} = result
      assert is_binary(msg)
      assert String.contains?(msg, "NIF not loaded")
    end

    test "transcribe_with_model/4 handles various inputs" do
      fake_models = [make_ref(), make_ref()]
      audio_samples = [[], [0.0], [0.0, 0.1, -0.2]]
      languages = ["en", "cs", "de", "fr"]
      thread_counts = [1, 2, 4, 8]

      for model <- fake_models,
          audio <- audio_samples,
          lang <- languages,
          threads <- thread_counts do
        {:error, msg} = Native.transcribe_with_model(model, audio, lang, threads)
        assert is_binary(msg)
        assert String.contains?(msg, "NIF not loaded")
      end
    end
  end

  describe "composition and integration" do
    test "pcm16_to_float32 + normalize_audio pipeline" do
      # Simulate a complete audio processing pipeline
      pcm_samples = [0, 8192, 16_384, -8192, -16_384]
      float_samples = Native.pcm16_to_float32(pcm_samples)
      normalized = Native.normalize_audio(float_samples)

      assert length(normalized) == length(pcm_samples)

      # All values should be floats in valid range
      for sample <- normalized do
        assert is_float(sample)
        assert sample >= -1.0
        assert sample <= 1.0
      end

      # Should use most of the dynamic range
      max_amplitude = normalized |> Enum.map(&abs/1) |> Enum.max()
      assert max_amplitude > 0.9
      assert max_amplitude <= 0.95
    end

    test "repeated operations are stable" do
      audio = [0.1, -0.2, 0.3]

      # Multiple normalizations should converge
      normalized1 = Native.normalize_audio(audio)
      normalized2 = Native.normalize_audio(normalized1)

      for {a, b} <- Enum.zip(normalized1, normalized2) do
        assert_in_delta(a, b, 0.01)
      end
    end

    test "edge case combinations" do
      # Empty to empty
      assert [] |> Native.pcm16_to_float32() |> Native.normalize_audio() == []

      # Single value pipeline
      result = [16_384] |> Native.pcm16_to_float32() |> Native.normalize_audio()
      assert length(result) == 1
      assert_in_delta(hd(result), 0.95, 0.01)

      # All zeros pipeline
      result = [0, 0, 0] |> Native.pcm16_to_float32() |> Native.normalize_audio()
      assert result == [0.0, 0.0, 0.0]
    end
  end

  describe "error handling and robustness" do
    test "pcm16_to_float32 with various inputs" do
      # Edge case values
      test_cases = [
        # Minimum value
        [-32_768],
        # Maximum value
        [32_767],
        # Zero
        [0],
        # Small values
        [-1, 1],
        # Range
        Enum.to_list(-100..100)
      ]

      for input <- test_cases do
        result = Native.pcm16_to_float32(input)
        assert is_list(result)
        assert length(result) == length(input)

        for val <- result do
          assert is_float(val)
          assert val >= -1.0
          assert val <= 1.0
        end
      end
    end

    test "normalize_audio with edge cases" do
      test_cases = [
        # Zero
        [0.0],
        # Very small positive
        [0.00001],
        # Very small negative
        [-0.00001],
        # Already at bounds
        [1.0, -1.0],
        # Large values
        [10.0, -5.0],
        # Mostly silent
        [0.1] ++ List.duplicate(0.0, 100)
      ]

      for audio <- test_cases do
        result = Native.normalize_audio(audio)
        assert is_list(result)
        assert length(result) == length(audio)

        for val <- result do
          assert is_float(val)
          # Normalized values should be reasonable
          assert val >= -1.0
          assert val <= 1.0
        end
      end
    end

    test "functions don't crash with unusual inputs" do
      # These should not crash, even if results are not useful
      assert is_list(Native.pcm16_to_float32([-32_768, 32_767, 0]))
      assert is_list(Native.normalize_audio([0.0001, -0.0001]))

      # NIF stub functions should always return errors
      assert match?({:error, _}, Native.load_model("", false))
      assert match?({:error, _}, Native.transcribe("", [], "", 1, false))
      assert match?({:error, _}, Native.transcribe_with_model(make_ref(), [], "", 1))
    end
  end
end
