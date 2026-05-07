defmodule PrismaticAudio.NativePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticAudio.Native.

  Tests audio processing functions, NIF interface, and mathematical properties
  of audio transformation operations.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAudio.Native

  @moduletag capture_log: true

  # Mathematical properties
  @tag :property
  property "add is commutative and associative" do
    check all(
            a <- StreamData.integer(),
            b <- StreamData.integer(),
            c <- StreamData.integer(),
            max_runs: 100
          ) do
      # Commutativity: a + b = b + a
      assert Native.add(a, b) == Native.add(b, a)

      # Associativity: (a + b) + c = a + (b + c)
      assert Native.add(Native.add(a, b), c) == Native.add(a, Native.add(b, c))
    end
  end

  @tag :property
  property "add has identity element (0)" do
    check all(
            n <- StreamData.integer(),
            max_runs: 50
          ) do
      assert Native.add(n, 0) == n
      assert Native.add(0, n) == n
    end
  end

  @tag :property
  property "add handles edge cases" do
    check all(
            a <-
              StreamData.one_of([
                StreamData.constant(0),
                StreamData.constant(1),
                StreamData.constant(-1),
                StreamData.integer(-1000..1000)
              ]),
            b <-
              StreamData.one_of([
                StreamData.constant(0),
                StreamData.constant(1),
                StreamData.constant(-1),
                StreamData.integer(-1000..1000)
              ]),
            max_runs: 50
          ) do
      result = Native.add(a, b)
      assert is_integer(result)
      assert result == a + b
    end
  end

  # Audio processing properties
  @tag :property
  property "pcm16_to_float32 preserves sample count and range" do
    check all(
            pcm_samples <-
              StreamData.list_of(
                StreamData.integer(-32_768..32_767),
                min_length: 0,
                max_length: 1000
              ),
            max_runs: 50
          ) do
      float_samples = Native.pcm16_to_float32(pcm_samples)

      # Preserves count
      assert length(float_samples) == length(pcm_samples)

      # All values in valid range
      for sample <- float_samples do
        assert is_float(sample)
        assert sample >= -1.0
        assert sample <= 1.0
      end

      # Edge cases are converted correctly
      if 0 in pcm_samples do
        assert 0.0 in float_samples
      end

      if 32_767 in pcm_samples do
        # 32767 / 32768.0 ≈ 0.999969482421875
        assert_in_delta(Enum.max(float_samples), 0.999969482421875, 0.001)
      end

      if -32_768 in pcm_samples do
        assert -1.0 in float_samples
      end
    end
  end

  @tag :property
  property "pcm16_to_float32 is monotonic for positive inputs" do
    check all(
            samples <-
              StreamData.list_of(
                StreamData.integer(0..32_767),
                min_length: 2,
                max_length: 100
              ),
            max_runs: 20
          ) do
      float_samples = Native.pcm16_to_float32(samples)

      # For positive PCM16 values, larger input should produce larger output
      for {pcm, float_val} <- Enum.zip(samples, float_samples) do
        expected = pcm / 32_768.0
        assert_in_delta(float_val, expected, 0.0001)
      end
    end
  end

  @tag :property
  property "pcm16_to_float32 handles empty and singleton lists" do
    check all(
            sample <- StreamData.integer(-32_768..32_767),
            max_runs: 20
          ) do
      # Empty list
      assert Native.pcm16_to_float32([]) == []

      # Single sample
      result = Native.pcm16_to_float32([sample])
      assert length(result) == 1
      expected = sample / 32_768.0
      assert_in_delta(hd(result), expected, 0.0001)
    end
  end

  @tag :property
  property "normalize_audio preserves length and handles edge cases" do
    check all(
            audio <-
              StreamData.list_of(
                StreamData.float(min: -5.0, max: 5.0),
                min_length: 0,
                max_length: 500
              ),
            max_runs: 50
          ) do
      normalized = Native.normalize_audio(audio)

      # Length preservation
      assert length(normalized) == length(audio)

      case audio do
        [] ->
          assert normalized == []

        [single] when abs(single) > 0.001 ->
          # Single non-silent sample should be normalized to ±0.95
          assert length(normalized) == 1
          expected_sign = if single >= 0, do: 1, else: -1
          assert_in_delta(hd(normalized), expected_sign * 0.95, 0.001)

        _ ->
          max_input = audio |> Enum.map(&abs/1) |> Enum.max(fn -> 0.0 end)

          if max_input > 0.001 do
            # Non-silent: should use most of dynamic range
            max_output = normalized |> Enum.map(&abs/1) |> Enum.max(fn -> 0.0 end)
            assert max_output > 0.9
            # Use delta comparison to handle floating point precision
            assert_in_delta(max_output, 0.95, 0.001)
          else
            # Silent or near-silent: should be unchanged
            for {original, norm} <- Enum.zip(audio, normalized) do
              assert_in_delta(original, norm, 0.0001)
            end
          end
      end
    end
  end

  @tag :property
  property "normalize_audio maintains relative relationships" do
    check all(
            base_amplitude <- StreamData.float(min: 0.1, max: 2.0),
            ratios <-
              StreamData.list_of(
                StreamData.float(min: -2.0, max: 2.0),
                min_length: 3,
                max_length: 20
              ),
            max_runs: 20
          ) do
      # Create audio with known relative relationships
      audio = Enum.map(ratios, fn ratio -> ratio * base_amplitude end)
      normalized = Native.normalize_audio(audio)

      # Find the scale factor used
      max_input = audio |> Enum.map(&abs/1) |> Enum.max()
      expected_scale = 0.95 / max_input

      # Verify all samples are scaled by the same factor
      for {original, norm} <- Enum.zip(audio, normalized) do
        expected = original * expected_scale
        assert_in_delta(norm, expected, 0.001)
      end

      # Verify relative relationships are preserved
      for i <- 0..(length(audio) - 2) do
        orig_a = Enum.at(audio, i)
        orig_b = Enum.at(audio, i + 1)
        norm_a = Enum.at(normalized, i)
        norm_b = Enum.at(normalized, i + 1)

        if abs(orig_b) > 0.001 do
          orig_ratio = orig_a / orig_b
          norm_ratio = norm_a / norm_b
          assert_in_delta(orig_ratio, norm_ratio, 0.001)
        end
      end
    end
  end

  @tag :property
  property "normalize_audio is idempotent for properly scaled audio" do
    check all(
            audio <-
              StreamData.list_of(
                StreamData.float(min: -0.95, max: 0.95),
                min_length: 1,
                max_length: 100
              ),
            max_runs: 20
          ) do
      # If audio is already properly scaled, normalization should be minimal
      max_amplitude = audio |> Enum.map(&abs/1) |> Enum.max()

      if max_amplitude > 0.9 do
        normalized = Native.normalize_audio(audio)
        double_normalized = Native.normalize_audio(normalized)

        # Second normalization should produce nearly identical results
        for {first, second} <- Enum.zip(normalized, double_normalized) do
          assert_in_delta(first, second, 0.01)
        end
      end
    end
  end

  # NIF interface properties
  @tag :property
  property "whisper_available is stable" do
    check all(
            _ <- StreamData.integer(1..5),
            max_runs: 3
          ) do
      result = Native.whisper_available()
      assert is_boolean(result)

      # Should be consistent across calls
      assert Native.whisper_available() == result
    end
  end

  @tag :property
  property "system_info is stable and non-empty" do
    check all(
            _ <- StreamData.integer(1..3),
            max_runs: 3
          ) do
      info = Native.system_info()
      assert is_binary(info)
      assert String.length(info) > 0

      # Should be consistent
      assert Native.system_info() == info
    end
  end

  @tag :property
  property "load_model always returns error in stub mode" do
    check all(
            model_path <- StreamData.string(:alphanumeric, min_length: 1),
            use_gpu <- StreamData.boolean(),
            max_runs: 10
          ) do
      result = Native.load_model(model_path, use_gpu)
      assert match?({:error, _}, result)

      {:error, error_msg} = result
      assert is_binary(error_msg)
      assert String.contains?(error_msg, "NIF not loaded")
    end
  end

  @tag :property
  property "transcribe functions always return error in stub mode" do
    check all(
            model_path <- StreamData.string(:alphanumeric, min_length: 1),
            audio_data <-
              StreamData.list_of(
                StreamData.float(min: -1.0, max: 1.0),
                min_length: 0,
                max_length: 100
              ),
            language <- StreamData.member_of(["en", "cs", "de", "fr"]),
            n_threads <- StreamData.integer(1..8),
            use_gpu <- StreamData.boolean(),
            max_runs: 20
          ) do
      # Test both transcribe functions
      result1 = Native.transcribe(model_path, audio_data, language, n_threads, use_gpu)
      assert match?({:error, _}, result1)

      # transcribe_with_model uses a fake model resource
      fake_model = make_ref()
      result2 = Native.transcribe_with_model(fake_model, audio_data, language, n_threads)
      assert match?({:error, _}, result2)

      # Both should have descriptive error messages
      {:error, msg1} = result1
      {:error, msg2} = result2
      assert is_binary(msg1) and String.contains?(msg1, "NIF not loaded")
      assert is_binary(msg2) and String.contains?(msg2, "NIF not loaded")
    end
  end

  # Composition properties
  @tag :property
  property "pcm16_to_float32 + normalize_audio composition is stable" do
    check all(
            pcm_samples <-
              StreamData.list_of(
                StreamData.integer(-32_768..32_767),
                min_length: 0,
                max_length: 200
              ),
            max_runs: 30
          ) do
      # Convert and normalize in one pass
      float_samples = Native.pcm16_to_float32(pcm_samples)
      normalized = Native.normalize_audio(float_samples)

      # Verify the full pipeline
      assert length(normalized) == length(pcm_samples)

      for sample <- normalized do
        assert is_float(sample)
        assert sample >= -1.0
        assert sample <= 1.0
      end

      # If input was non-silent, output should use most of range
      if not Enum.empty?(pcm_samples) and Enum.any?(pcm_samples, &(abs(&1) > 1000)) do
        max_output = normalized |> Enum.map(&abs/1) |> Enum.max(fn -> 0.0 end)
        assert max_output > 0.8
      end
    end
  end
end
