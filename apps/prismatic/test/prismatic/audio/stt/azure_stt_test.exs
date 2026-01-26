defmodule Prismatic.Audio.STT.AzureSTTTest do
  use ExUnit.Case, async: true

  alias Prismatic.Audio.STT.AzureSTT

  describe "transcribe/2" do
    test "returns feature_disabled error when not configured" do
      # Clear any cached token
      :persistent_term.erase({:azure_stt_token, "eastus"})

      audio = %{
        data: <<0, 1, 2, 3>>,
        format: :wav,
        sample_rate: 16_000,
        channels: 1,
        duration_ms: 1000
      }

      result = AzureSTT.transcribe(audio)

      assert {:error, {:feature_disabled, :azure_stt, message}} = result
      assert is_binary(message)
      assert message =~ "AZURE_SPEECH_KEY"
    end

    test "returns feature_disabled error with language option" do
      audio = %{
        data: <<0, 1, 2>>,
        format: :wav,
        sample_rate: 16_000,
        channels: 1,
        duration_ms: 500
      }

      result = AzureSTT.transcribe(audio, language: "en")

      assert {:error, {:feature_disabled, :azure_stt, _message}} = result
    end

    test "handles empty audio without crashing" do
      audio = %{data: <<>>, format: :wav, sample_rate: 16_000, channels: 1, duration_ms: 0}
      result = AzureSTT.transcribe(audio)
      assert {:error, _} = result
    end

    test "handles various audio formats" do
      for format <- [:wav, :mp3, :opus, :webm, :flac] do
        audio = %{
          data: <<0, 1, 2>>,
          format: format,
          sample_rate: 16_000,
          channels: 1,
          duration_ms: 500
        }

        result = AzureSTT.transcribe(audio)
        assert {:error, _} = result
      end
    end
  end

  describe "health_check/0" do
    test "returns error status when not configured" do
      # Clear any cached token
      :persistent_term.erase({:azure_stt_token, "eastus"})

      assert :error = AzureSTT.health_check()
    end
  end

  describe "supported_formats/0" do
    test "returns list of supported audio formats" do
      formats = AzureSTT.supported_formats()

      assert is_list(formats)
      assert :wav in formats
      assert :opus in formats
      assert :webm in formats
      assert :mp3 in formats
      assert :flac in formats
    end

    test "returns non-empty list" do
      formats = AzureSTT.supported_formats()
      assert formats != []
    end
  end

  describe "supported_languages/0" do
    test "returns list of supported languages" do
      languages = AzureSTT.supported_languages()

      assert is_list(languages)
      assert "en" in languages
      assert "cs" in languages
      assert "de" in languages
      assert "fr" in languages
    end

    test "returns non-empty list" do
      languages = AzureSTT.supported_languages()
      assert languages != []
    end

    test "all language codes are strings" do
      languages = AzureSTT.supported_languages()
      assert Enum.all?(languages, &is_binary/1)
    end

    test "all language codes are lowercase" do
      languages = AzureSTT.supported_languages()
      assert Enum.all?(languages, fn lang -> lang == String.downcase(lang) end)
    end
  end

  describe "behaviour compliance" do
    test "implements Prismatic.Audio.STT.Behaviour" do
      assert function_exported?(AzureSTT, :transcribe, 2)
      assert function_exported?(AzureSTT, :health_check, 0)
      assert function_exported?(AzureSTT, :supported_formats, 0)
      assert function_exported?(AzureSTT, :supported_languages, 0)
    end

    test "transcribe/2 returns tuple" do
      audio = %{data: <<0>>, format: :wav, sample_rate: 16_000, channels: 1, duration_ms: 100}
      result = AzureSTT.transcribe(audio)
      assert is_tuple(result)
      assert tuple_size(result) == 2
    end

    test "health_check/0 returns atom" do
      result = AzureSTT.health_check()
      assert is_atom(result)
    end
  end

  describe "options handling" do
    test "accepts language option" do
      audio = %{
        data: <<0, 1, 2>>,
        format: :wav,
        sample_rate: 16_000,
        channels: 1,
        duration_ms: 500
      }

      result = AzureSTT.transcribe(audio, language: "cs")
      assert {:error, _} = result
    end

    test "accepts timestamps option" do
      audio = %{
        data: <<0, 1, 2>>,
        format: :wav,
        sample_rate: 16_000,
        channels: 1,
        duration_ms: 500
      }

      result = AzureSTT.transcribe(audio, timestamps: true)
      assert {:error, _} = result
    end

    test "accepts timeout option" do
      audio = %{
        data: <<0, 1, 2>>,
        format: :wav,
        sample_rate: 16_000,
        channels: 1,
        duration_ms: 500
      }

      result = AzureSTT.transcribe(audio, timeout: 60_000)
      assert {:error, _} = result
    end

    test "accepts multiple options" do
      audio = %{
        data: <<0, 1, 2>>,
        format: :wav,
        sample_rate: 16_000,
        channels: 1,
        duration_ms: 500
      }

      result =
        AzureSTT.transcribe(audio,
          language: "de",
          timestamps: true,
          timeout: 45_000
        )

      assert {:error, _} = result
    end
  end

  describe "language code normalization" do
    # These tests verify that short language codes are handled
    # The actual normalization happens internally but we can verify through options
    test "accepts short language codes" do
      for lang <- [
            "en",
            "cs",
            "de",
            "fr",
            "es",
            "it",
            "pl",
            "ru",
            "zh",
            "ja",
            "ko",
            "ar",
            "hi",
            "pt",
            "nl",
            "sv"
          ] do
        audio = %{data: <<0>>, format: :wav, sample_rate: 16_000, channels: 1, duration_ms: 100}
        result = AzureSTT.transcribe(audio, language: lang)
        # Should not crash with any supported language
        assert {:error, _} = result
      end
    end

    test "accepts full locale codes" do
      for locale <- ["en-US", "cs-CZ", "de-DE", "fr-FR", "es-ES"] do
        audio = %{data: <<0>>, format: :wav, sample_rate: 16_000, channels: 1, duration_ms: 100}
        result = AzureSTT.transcribe(audio, language: locale)
        assert {:error, _} = result
      end
    end
  end
end
