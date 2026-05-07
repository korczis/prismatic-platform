defmodule PrismaticAudio.STT.Providers.WhisperLocalPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticAudio.STT.Providers.WhisperLocal.

  Comprehensive property testing using StreamData to verify:
  - Function stability across diverse inputs
  - Type consistency and error handling
  - Configuration robustness
  - Audio processing invariants
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticAudio.STT.Providers.WhisperLocal

  @moduletag capture_log: true

  # Generator helpers
  defp audio_binary(opts \\ []) do
    min_size = Keyword.get(opts, :min_size, 0)
    max_size = Keyword.get(opts, :max_size, 10_000)
    StreamData.binary(min_length: min_size, max_length: max_size)
  end

  defp pcm16_audio(sample_count) do
    StreamData.list_of(StreamData.integer(-32_768..32_767), length: sample_count)
    |> StreamData.map(fn samples ->
      for sample <- samples, do: <<sample::signed-little-16>>, into: ""
    end)
  end

  defp float32_audio(sample_count) do
    StreamData.list_of(StreamData.float(min: -1.0, max: 1.0), length: sample_count)
  end

  defp valid_config do
    StreamData.fixed_map(%{
      sample_rate: StreamData.member_of([8_000, 16_000, 22_050, 44_100, 48_000]),
      format: StreamData.member_of([:pcm16, :pcm32, :float32]),
      language: StreamData.member_of(["en", "cs", "de", "fr", "es", "it", "pl", "ru"]),
      n_threads: StreamData.integer(1..8),
      use_gpu: StreamData.boolean(),
      normalize: StreamData.boolean()
    })
  end

  defp invalid_config do
    StreamData.one_of([
      # Missing required keys
      StreamData.fixed_map(%{}),
      # Invalid types
      StreamData.fixed_map(%{
        sample_rate: StreamData.string(:alphanumeric),
        format: StreamData.atom(:alphanumeric),
        language: StreamData.integer(),
        n_threads: StreamData.string(:alphanumeric)
      }),
      # Invalid values
      StreamData.fixed_map(%{
        sample_rate: StreamData.integer(-1000..0),
        n_threads: StreamData.integer(-10..0),
        language: StreamData.string(:alphanumeric, min_length: 5)
      })
    ])
  end

  # Property tests
  @tag :property
  property "transcribe always returns a valid result tuple" do
    check all(
            audio_data <- audio_binary(),
            config <- valid_config(),
            opts <- StreamData.keyword_of(StreamData.term()),
            max_runs: 50
          ) do
      result = WhisperLocal.transcribe(audio_data, config, opts)

      case result do
        {:ok, transcription} ->
          assert is_map(transcription)
          assert Map.has_key?(transcription, :text)
          assert Map.has_key?(transcription, :provider)
          assert transcription.provider == :whisper_local
          assert is_binary(transcription.text)

        {:error, reason} ->
          assert reason in [:model_not_found, :nif_not_loaded] or
                   (is_tuple(reason) and
                      elem(reason, 0) in [:not_available, :audio_preparation_failed])
      end
    end
  end

  @tag :property
  property "transcribe handles empty and small audio gracefully" do
    check all(
            audio_size <- StreamData.integer(0..10),
            config <- valid_config(),
            max_runs: 20
          ) do
      audio_data = :crypto.strong_rand_bytes(audio_size)
      result = WhisperLocal.transcribe(audio_data, config, [])

      # Should not crash, regardless of audio size
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "transcribe with float32 list is stable" do
    check all(
            sample_count <- StreamData.integer(0..1000),
            config <- valid_config(),
            max_runs: 20
          ) do
      # -1.0 to 1.0
      audio_data = for _ <- 1..sample_count, do: :rand.uniform() * 2 - 1

      result = WhisperLocal.transcribe(audio_data, config, [])
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  @tag :property
  property "transcribe is deterministic for identical inputs" do
    check all(
            audio_data <- pcm16_audio(100),
            config <- valid_config(),
            max_runs: 10
          ) do
      result1 = WhisperLocal.transcribe(audio_data, config, [])
      result2 = WhisperLocal.transcribe(audio_data, config, [])

      # Results should be identical for same inputs
      assert result1 == result2
    end
  end

  @tag :property
  property "get_model_path is consistent" do
    check all(
            config <- valid_config(),
            max_runs: 20
          ) do
      result1 = WhisperLocal.get_model_path(config)
      result2 = WhisperLocal.get_model_path(config)

      # Should return same result for same config
      assert result1 == result2
      assert match?({:ok, _}, result1) or result1 == {:error, :model_not_found}
    end
  end

  @tag :property
  property "health_check is stable and consistent" do
    check all(
            _ <- StreamData.integer(1..10),
            max_runs: 5
          ) do
      result = WhisperLocal.health_check()

      assert {:ok, status} = result
      assert status in [:healthy, :degraded, :unhealthy]
    end
  end

  @tag :property
  property "implementation_status returns stable structure" do
    check all(
            _ <- StreamData.integer(1..5),
            max_runs: 3
          ) do
      status = WhisperLocal.implementation_status()

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :nif_loaded)
      assert Map.has_key?(status, :model_available)
      assert Map.has_key?(status, :system_info)
      assert Map.has_key?(status, :supported_languages)

      assert status.status in [:ready, :not_ready]
      assert is_boolean(status.nif_loaded)
      assert is_boolean(status.model_available)
      assert is_binary(status.system_info)
      assert is_list(status.supported_languages)
    end
  end

  @tag :property
  property "supported_languages is stable and valid" do
    check all(
            _ <- StreamData.integer(1..3),
            max_runs: 3
          ) do
      languages = WhisperLocal.supported_languages()

      assert is_list(languages)
      assert length(languages) > 30
      assert "en" in languages
      assert "cs" in languages

      # All should be 2-letter language codes
      for lang <- languages do
        assert is_binary(lang)
        assert String.length(lang) == 2
        assert String.match?(lang, ~r/^[a-z]{2}$/)
      end
    end
  end

  @tag :property
  property "transcribe gracefully handles invalid configs" do
    check all(
            audio_data <- audio_binary(min_size: 10, max_size: 100),
            config <- invalid_config(),
            max_runs: 30
          ) do
      # Should not crash even with invalid config
      result = WhisperLocal.transcribe(audio_data, config, [])

      case result do
        {:ok, _} ->
          # Might work if config happens to be valid enough
          :ok

        {:error, _reason} ->
          # Expected for invalid configs
          :ok

        other ->
          flunk("Unexpected result: #{inspect(other)}")
      end
    end
  end

  # Invariant tests for audio processing
  @tag :property
  property "audio processing functions preserve list length" do
    alias PrismaticAudio.Native

    check all(
            audio_samples <-
              StreamData.list_of(
                StreamData.integer(-32_768..32_767),
                min_length: 0,
                max_length: 1000
              ),
            max_runs: 20
          ) do
      float_samples = Native.pcm16_to_float32(audio_samples)
      assert length(float_samples) == length(audio_samples)

      normalized = Native.normalize_audio(float_samples)
      assert length(normalized) == length(float_samples)
    end
  end

  @tag :property
  property "pcm16_to_float32 conversion maintains range" do
    alias PrismaticAudio.Native

    check all(
            audio_samples <-
              StreamData.list_of(
                StreamData.integer(-32_768..32_767),
                min_length: 1,
                max_length: 100
              ),
            max_runs: 20
          ) do
      float_samples = Native.pcm16_to_float32(audio_samples)

      for float_val <- float_samples do
        assert is_float(float_val)
        assert float_val >= -1.0
        assert float_val <= 1.0
      end
    end
  end

  @tag :property
  property "normalize_audio maintains signal shape but scales amplitude" do
    alias PrismaticAudio.Native

    check all(
            audio <-
              StreamData.list_of(
                StreamData.float(min: -2.0, max: 2.0),
                min_length: 2,
                max_length: 100
              ),
            max_runs: 20
          ) do
      normalized = Native.normalize_audio(audio)

      # Should have same length
      assert length(normalized) == length(audio)

      # If input wasn't near-silent, output should use most of dynamic range
      max_input = audio |> Enum.map(&abs/1) |> Enum.max(fn -> 0.0 end)

      if max_input > 0.001 do
        max_output = normalized |> Enum.map(&abs/1) |> Enum.max(fn -> 0.0 end)
        # Should be close to 0.95
        assert max_output > 0.9
        assert max_output <= 0.95
      end
    end
  end

  @tag :property
  property "transcribe configuration combinations are handled" do
    check all(
            audio_data <- pcm16_audio(50),
            model_size <- StreamData.member_of([:tiny, :base, :small, :medium, :large]),
            language <- StreamData.member_of(["en", "cs", "de"]),
            n_threads <- StreamData.integer(1..4),
            use_gpu <- StreamData.boolean(),
            normalize <- StreamData.boolean(),
            max_runs: 30
          ) do
      config = %{
        model_size: model_size,
        language: language,
        n_threads: n_threads,
        use_gpu: use_gpu,
        normalize: normalize,
        sample_rate: 16_000,
        format: :pcm16
      }

      result = WhisperLocal.transcribe(audio_data, config, [])
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, transcription} ->
          assert transcription.language == language
          assert transcription.provider == :whisper_local

        {:error, _reason} ->
          # Expected when model not available or other issues
          :ok
      end
    end
  end
end
