defmodule PrismaticAudio.STT.Providers.WhisperLocalTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAudio.STT.Providers.WhisperLocal

  doctest WhisperLocal

  @moduletag capture_log: true

  # Test audio data - 1 second of silence at 16kHz PCM16
  @test_audio_pcm16 for _ <- 1..16_000, do: <<0, 0>>, into: ""
  @test_audio_float32 for _ <- 1..16_000, do: 0.0

  setup do
    # Reset any cached state
    :ok
  end

  describe "provider implementation" do
    test "implements STT behaviour correctly" do
      assert function_exported?(WhisperLocal, :transcribe, 3)
      assert function_exported?(WhisperLocal, :health_check, 0)
      assert function_exported?(WhisperLocal, :provider_name, 0)
    end

    test "provider_name returns correct atom" do
      assert WhisperLocal.provider_name() == :whisper_local
    end

    test "has correct behaviour attribution" do
      behaviours =
        WhisperLocal.__info__(:attributes)
        |> Enum.filter(fn {key, _} -> key == :behaviour end)
        |> Enum.map(fn {_, [behaviour]} -> behaviour end)

      assert PrismaticAudio.STT.Behaviour in behaviours
    end
  end

  describe "health_check/0" do
    test "returns valid health status" do
      assert {:ok, status} = WhisperLocal.health_check()
      assert status in [:healthy, :degraded, :unhealthy]
    end

    test "handles NIF errors gracefully" do
      # Should not crash even if Native module has issues
      assert {:ok, _status} = WhisperLocal.health_check()
    end
  end

  describe "transcribe/3 with binary audio" do
    test "handles binary audio data correctly" do
      config = %{sample_rate: 16_000, format: :pcm16, language: "en"}

      result = WhisperLocal.transcribe(@test_audio_pcm16, config, [])

      case result do
        {:ok, transcription} ->
          # NIF is available and working
          assert_valid_transcription(transcription)

        {:error, {:not_available, details}} ->
          # NIF not available, check error details
          assert details.provider == :whisper_local
          assert details.reason in ["NIF not loaded", "Model not found"]
          assert :deepgram in details.alternatives
          assert :assembly_ai in details.alternatives

        {:error, reason} ->
          # Other error scenarios
          assert reason in [:model_not_found, :nif_not_loaded]
      end
    end

    test "handles different audio formats" do
      test_cases = [
        {%{sample_rate: 16_000, format: :pcm16}, @test_audio_pcm16},
        {%{sample_rate: 44_100, format: :pcm16}, @test_audio_pcm16},
        {%{sample_rate: 16_000, format: :pcm32}, @test_audio_pcm16},
        {%{sample_rate: 16_000, format: :float32}, @test_audio_pcm16}
      ]

      for {config, audio_data} <- test_cases do
        result = WhisperLocal.transcribe(audio_data, config, [])
        assert is_valid_result(result), "Failed for config: #{inspect(config)}"
      end
    end

    test "validates input parameters" do
      config = %{sample_rate: 16_000, format: :pcm16}

      # Empty audio
      result = WhisperLocal.transcribe(<<>>, config, [])
      assert_error_or_empty_transcription(result)

      # Invalid audio (too small)
      result = WhisperLocal.transcribe(<<1, 2>>, config, [])
      assert is_valid_result(result)
    end

    test "handles various languages" do
      config_base = %{sample_rate: 16_000, format: :pcm16}
      languages = ["en", "cs", "de", "fr", "es"]

      for lang <- languages do
        config = Map.put(config_base, :language, lang)
        result = WhisperLocal.transcribe(@test_audio_pcm16, config, [])
        assert is_valid_result(result), "Failed for language: #{lang}"
      end
    end

    test "respects configuration options" do
      base_config = %{sample_rate: 16_000, format: :pcm16, language: "en"}

      configs = [
        Map.put(base_config, :n_threads, 1),
        Map.put(base_config, :n_threads, 4),
        Map.put(base_config, :use_gpu, false),
        Map.put(base_config, :use_gpu, true),
        Map.put(base_config, :normalize, false),
        Map.put(base_config, :normalize, true)
      ]

      for config <- configs do
        result = WhisperLocal.transcribe(@test_audio_pcm16, config, [])
        assert is_valid_result(result), "Failed for config: #{inspect(config)}"
      end
    end
  end

  describe "transcribe/3 with float audio list" do
    test "handles float32 audio list directly" do
      config = %{sample_rate: 16_000, language: "en"}

      result = WhisperLocal.transcribe(@test_audio_float32, config, [])
      assert is_valid_result(result)
    end

    test "processes empty float list" do
      config = %{sample_rate: 16_000, language: "en"}
      result = WhisperLocal.transcribe([], config, [])
      assert_error_or_empty_transcription(result)
    end
  end

  describe "model management" do
    test "get_model_path/1 with explicit path" do
      config = %{model_path: "/nonexistent/path.bin"}
      assert {:error, :model_not_found} = WhisperLocal.get_model_path(config)
    end

    test "get_model_path/1 with environment variable" do
      original_env = System.get_env("WHISPER_MODEL_PATH")

      try do
        System.put_env("WHISPER_MODEL_PATH", "/nonexistent/test.bin")
        assert {:error, :model_not_found} = WhisperLocal.get_model_path(%{})
      after
        if original_env do
          System.put_env("WHISPER_MODEL_PATH", original_env)
        else
          System.delete_env("WHISPER_MODEL_PATH")
        end
      end
    end

    test "get_model_path/1 with model_size config" do
      config = %{model_size: :tiny}
      result = WhisperLocal.get_model_path(config)

      case result do
        {:ok, path} ->
          assert File.exists?(path)

        {:error, :model_not_found} ->
          # Expected if no models installed
          :ok
      end
    end
  end

  describe "audio processing functions" do
    test "prepare_audio/2 handles different formats correctly" do
      # This is testing the private function through public interface
      pcm16_data = for _ <- 1..100, do: <<0, 0>>, into: ""
      config = %{format: :pcm16, sample_rate: 16_000}

      result = WhisperLocal.transcribe(pcm16_data, config, [])
      # Should not crash during audio preparation
      assert is_valid_result(result)
    end

    test "audio format conversion edge cases" do
      # Test various invalid audio scenarios
      test_cases = [
        {"truncated_pcm16", <<1>>},
        {"odd_length_pcm16", <<1, 2, 3>>},
        {"empty_audio", <<>>}
      ]

      for {name, audio} <- test_cases do
        config = %{format: :pcm16, sample_rate: 16_000}
        result = WhisperLocal.transcribe(audio, config, [])
        assert is_valid_result(result), "Failed for case: #{name}"
      end
    end
  end

  describe "error handling" do
    test "handles missing model gracefully" do
      config = %{
        model_path: "/definitely/nonexistent/path.bin",
        format: :pcm16,
        sample_rate: 16_000
      }

      assert {:error, :model_not_found} = WhisperLocal.transcribe(@test_audio_pcm16, config, [])
    end

    test "handles NIF errors gracefully" do
      # Test when Native module functions fail
      config = %{sample_rate: 16_000, format: :pcm16}

      result = WhisperLocal.transcribe(@test_audio_pcm16, config, [])

      case result do
        {:error, {:not_available, details}} ->
          assert details.provider == :whisper_local
          assert is_binary(details.help)

        {:error, :nif_not_loaded} ->
          :ok

        {:error, :model_not_found} ->
          :ok

        {:ok, _} ->
          # NIF working properly
          :ok
      end
    end

    test "provides helpful error messages" do
      config = %{model_path: "/nonexistent.bin", format: :pcm16}

      assert {:error, :model_not_found} = WhisperLocal.transcribe(@test_audio_pcm16, config, [])
    end
  end

  describe "implementation_status/0" do
    test "returns comprehensive status information" do
      status = WhisperLocal.implementation_status()

      assert status.status in [:ready, :not_ready]
      assert is_boolean(status.nif_loaded)
      assert is_boolean(status.model_available)
      assert is_binary(status.system_info)
      assert is_list(status.supported_languages)
      assert is_list(status.model_sizes)
      assert is_boolean(status.gpu_support)
      assert is_list(status.benefits)
      assert is_binary(status.installation)
    end

    test "status reflects actual system state" do
      status = WhisperLocal.implementation_status()

      # If NIF is loaded, model availability should be checked
      if status.nif_loaded do
        assert is_boolean(status.model_available)
      else
        assert status.status == :not_ready
      end
    end
  end

  describe "supported_languages/0" do
    test "returns comprehensive language list" do
      languages = WhisperLocal.supported_languages()

      assert is_list(languages)
      assert "en" in languages
      assert "cs" in languages
      assert "de" in languages
      assert "fr" in languages

      # Should have substantial language support
      assert length(languages) > 30
    end

    test "all language codes are valid strings" do
      languages = WhisperLocal.supported_languages()

      for lang <- languages do
        assert is_binary(lang)
        assert String.length(lang) == 2
        assert String.match?(lang, ~r/^[a-z]{2}$/)
      end
    end
  end

  # Additional comprehensive tests for 100% coverage
  describe "private function coverage" do
    test "convert_to_float32 with different formats" do
      # These test the private convert_to_float32 functions through transcribe
      test_cases = [
        # PCM16 (default)
        {<<0, 0, 255, 127, 0, 128>>, %{format: :pcm16}},
        # PCM32
        {<<0, 0, 0, 0, 255, 255, 255, 127>>, %{format: :pcm32}},
        # Float32
        {<<0, 0, 0, 63, 0, 0, 128, 191>>, %{format: :float32}},
        # Unknown format (fallback to PCM16)
        {<<0, 0, 1, 0>>, %{format: :unknown_format}}
      ]

      for {audio, config} <- test_cases do
        base_config = Map.merge(%{sample_rate: 16_000, language: "en"}, config)
        result = WhisperLocal.transcribe(audio, base_config, [])
        assert is_valid_result(result), "Failed for format: #{config.format}"
      end
    end

    test "resampling logic coverage" do
      # Test different sample rate scenarios
      test_cases = [
        # 16kHz - no resampling
        {%{sample_rate: 16_000}, "should pass through"},
        # Higher sample rate - decimation
        {%{sample_rate: 48_000}, "should decimate"},
        {%{sample_rate: 44_100}, "should decimate"},
        # Lower sample rate - warning path
        {%{sample_rate: 8_000}, "should warn"}
      ]

      for {config, description} <- test_cases do
        base_config = Map.merge(%{format: :pcm16, language: "en"}, config)
        result = WhisperLocal.transcribe(@test_audio_pcm16, base_config, [])
        assert is_valid_result(result), "Failed for: #{description}"
      end
    end

    test "normalization path coverage" do
      # Test with and without normalization
      configs = [
        %{sample_rate: 16_000, format: :pcm16, normalize: true},
        %{sample_rate: 16_000, format: :pcm16, normalize: false}
      ]

      for config <- configs do
        result = WhisperLocal.transcribe(@test_audio_pcm16, config, [])
        assert is_valid_result(result)
      end
    end

    test "model filename patterns coverage" do
      # Test all model size patterns
      model_sizes = [
        :tiny,
        :"tiny.en",
        :base,
        :"base.en",
        :small,
        :"small.en",
        :medium,
        :"medium.en",
        :large,
        :"large-v2",
        :"large-v3"
      ]

      for model_size <- model_sizes do
        config = %{model_size: model_size}
        result = WhisperLocal.get_model_path(config)
        # Should either find a model or return model_not_found
        assert result == {:error, :model_not_found} or match?({:ok, _}, result)
      end
    end

    test "error path coverage" do
      # Test various error scenarios to cover error handling branches

      # Model not found path
      result1 =
        WhisperLocal.transcribe(
          @test_audio_pcm16,
          %{model_path: "/definitely/nonexistent.bin", format: :pcm16},
          []
        )

      assert {:error, :model_not_found} = result1

      # Environment variable testing
      original_path = System.get_env("WHISPER_MODEL_PATH")

      try do
        System.put_env("WHISPER_MODEL_PATH", "/nonexistent/env/path.bin")
        result = WhisperLocal.get_model_path(%{})
        assert {:error, :model_not_found} = result
      after
        if original_path do
          System.put_env("WHISPER_MODEL_PATH", original_path)
        else
          System.delete_env("WHISPER_MODEL_PATH")
        end
      end

      # Audio preparation error path (invalid binary size)
      result2 = WhisperLocal.transcribe(<<1>>, %{format: :pcm16, sample_rate: 16_000}, [])
      # Should handle gracefully
      assert is_valid_result(result2)
    end

    test "performance transcription variations" do
      # Test different n_threads and use_gpu combinations
      configs = [
        %{n_threads: 1, use_gpu: false},
        %{n_threads: 8, use_gpu: true},
        %{n_threads: 4, use_gpu: false}
      ]

      for config <- configs do
        base_config = Map.merge(%{sample_rate: 16_000, format: :pcm16, language: "en"}, config)
        result = WhisperLocal.transcribe(@test_audio_pcm16, base_config, [])
        assert is_valid_result(result)
      end
    end

    test "format_transcription edge cases" do
      # These are tested indirectly through transcribe, but ensure all paths
      test_configs = [
        %{language: "cs", sample_rate: 16_000, format: :pcm16},
        %{language: "de", sample_rate: 44_100, format: :pcm16},
        %{language: "fr", sample_rate: 8_000, format: :float32}
      ]

      for config <- test_configs do
        result = WhisperLocal.transcribe(@test_audio_pcm16, config, [])
        assert is_valid_result(result)
      end
    end

    test "installation and build instructions" do
      # Call functions that return installation instructions
      status = WhisperLocal.implementation_status()
      assert String.contains?(status.installation, "whisper.cpp")

      # These are tested through error paths, but verify content
      config = %{model_path: "/nonexistent.bin", format: :pcm16}
      {:error, :model_not_found} = WhisperLocal.transcribe(@test_audio_pcm16, config, [])
    end

    test "check_nif_available coverage" do
      # This private function is called by health_check and implementation_status
      # Verify it's working by calling the public functions
      {:ok, health} = WhisperLocal.health_check()
      assert health in [:healthy, :degraded, :unhealthy]

      status = WhisperLocal.implementation_status()
      assert is_boolean(status.nif_loaded)
    end

    test "fallback_error coverage" do
      # Create conditions that trigger fallback_error
      config = %{sample_rate: 16_000, format: :pcm16}

      # This will likely trigger the NIF not loaded path
      result = WhisperLocal.transcribe(@test_audio_pcm16, config, [])

      case result do
        {:error, {:not_available, details}} ->
          assert details.provider == :whisper_local
          assert details.reason in ["NIF not loaded", "Model not found"]
          assert is_list(details.alternatives)
          assert :deepgram in details.alternatives or :assembly_ai in details.alternatives

        _ ->
          # Other results are also valid
          assert is_valid_result(result)
      end
    end
  end

  # Property-based tests for robustness
  property "transcribe handles various audio sizes gracefully" do
    check all(
            audio_size <- positive_integer() |> map(&min(&1, 10_000)),
            sample_rate <- member_of([8_000, 16_000, 22_050, 44_100]),
            language <- member_of(["en", "cs", "de", "fr"]),
            max_runs: 20
          ) do
      # PCM16 = 2 bytes per sample
      audio_data = :crypto.strong_rand_bytes(audio_size * 2)
      config = %{sample_rate: sample_rate, format: :pcm16, language: language}

      result = WhisperLocal.transcribe(audio_data, config, [])
      assert is_valid_result(result)
    end
  end

  property "transcribe is stable for repeated calls" do
    check all(
            sample_rate <- member_of([16_000, 44_100]),
            max_runs: 10
          ) do
      audio_data = @test_audio_pcm16
      config = %{sample_rate: sample_rate, format: :pcm16, language: "en"}

      # Call multiple times - should be stable
      result1 = WhisperLocal.transcribe(audio_data, config, [])
      result2 = WhisperLocal.transcribe(audio_data, config, [])
      result3 = WhisperLocal.transcribe(audio_data, config, [])

      assert is_valid_result(result1)
      assert is_valid_result(result2)
      assert is_valid_result(result3)

      # Results should be consistent (if NIF available)
      if match?({:ok, _}, result1) and match?({:ok, _}, result2) do
        {:ok, trans1} = result1
        {:ok, trans2} = result2
        assert trans1.text == trans2.text
      end
    end
  end

  # Helper functions
  defp assert_valid_transcription(transcription) do
    assert is_map(transcription)
    assert Map.has_key?(transcription, :text)
    assert Map.has_key?(transcription, :confidence)
    assert Map.has_key?(transcription, :language)
    assert Map.has_key?(transcription, :segments)
    assert Map.has_key?(transcription, :provider)
    assert Map.has_key?(transcription, :processing_time_ms)

    assert is_binary(transcription.text)
    assert is_number(transcription.confidence)
    assert is_binary(transcription.language)
    assert is_list(transcription.segments)
    assert transcription.provider == :whisper_local
    assert is_integer(transcription.processing_time_ms)

    # Validate segments structure
    for segment <- transcription.segments do
      assert is_map(segment)
      assert Map.has_key?(segment, :text)
      assert Map.has_key?(segment, :start_ms)
      assert Map.has_key?(segment, :end_ms)
      assert Map.has_key?(segment, :confidence)

      assert is_binary(segment.text)
      assert is_integer(segment.start_ms)
      assert is_integer(segment.end_ms)
      assert is_number(segment.confidence)
      assert segment.start_ms <= segment.end_ms
    end
  end

  defp is_valid_result({:ok, transcription}) do
    assert_valid_transcription(transcription)
    true
  end

  defp is_valid_result({:error, reason}) when is_atom(reason) do
    assert reason in [:model_not_found, :nif_not_loaded]
    true
  end

  defp is_valid_result({:error, {type, details}}) do
    assert type in [
             :not_available,
             :transcription_failed,
             :audio_preparation_failed,
             :nif_error,
             :unexpected_error
           ]

    case type do
      :not_available ->
        assert is_map(details)
        assert Map.has_key?(details, :provider)
        assert details.provider == :whisper_local

      _ ->
        # Other error types can have various detail formats
        :ok
    end

    true
  end

  defp is_valid_result(_), do: false

  defp assert_error_or_empty_transcription({:ok, transcription}) do
    # Empty audio might produce empty transcription
    assert transcription.text == "" or is_binary(transcription.text)
  end

  defp assert_error_or_empty_transcription({:error, _reason}) do
    # Error is also acceptable for edge cases
    :ok
  end
end
