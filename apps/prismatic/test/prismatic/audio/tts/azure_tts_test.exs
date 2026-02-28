defmodule Prismatic.Audio.TTS.AzureTTSTest do
  use ExUnit.Case, async: true

  alias Prismatic.Audio.TTS.AzureTTS

  describe "synthesize/2" do
    test "returns feature_disabled error when not configured" do
      # Clear any cached token
      :persistent_term.erase({:azure_tts_token, "eastus"})

      result = AzureTTS.synthesize("Hello world")

      assert {:error, {:feature_disabled, :azure_tts, message}} = result
      assert is_binary(message)
      assert message =~ "AZURE_SPEECH_KEY"
    end

    test "returns feature_disabled error with options" do
      result = AzureTTS.synthesize("Hello", voice: "en-US-JennyNeural")

      assert {:error, {:feature_disabled, :azure_tts, _message}} = result
    end

    test "handles empty text without crashing" do
      result = AzureTTS.synthesize("")
      assert {:error, _} = result
    end

    test "handles long text without crashing" do
      long_text = String.duplicate("test ", 1000)
      result = AzureTTS.synthesize(long_text)
      assert {:error, _} = result
    end
  end

  describe "health_check/0" do
    test "returns error status when not configured" do
      # Clear any cached token
      :persistent_term.erase({:azure_tts_token, "eastus"})

      assert :error = AzureTTS.health_check()
    end
  end

  describe "list_voices/1" do
    test "returns feature_disabled error when not configured" do
      result = AzureTTS.list_voices()

      assert {:error, {:feature_disabled, :azure_tts, message}} = result
      assert is_binary(message)
    end

    test "returns feature_disabled error with language filter" do
      result = AzureTTS.list_voices(language: "en")

      assert {:error, {:feature_disabled, :azure_tts, _message}} = result
    end
  end

  describe "supported_formats/0" do
    test "returns list of supported audio formats" do
      formats = AzureTTS.supported_formats()

      assert is_list(formats)
      assert :wav in formats
      assert :opus in formats
      assert :mp3 in formats
      assert :ogg in formats
      assert :webm in formats
    end

    test "returns non-empty list" do
      formats = AzureTTS.supported_formats()
      assert formats != []
    end
  end

  describe "supported_languages/0" do
    test "returns list of supported languages" do
      languages = AzureTTS.supported_languages()

      assert is_list(languages)
      assert "en" in languages
      assert "cs" in languages
      assert "de" in languages
      assert "fr" in languages
    end

    test "returns non-empty list" do
      languages = AzureTTS.supported_languages()
      assert languages != []
    end

    test "all language codes are strings" do
      languages = AzureTTS.supported_languages()
      assert Enum.all?(languages, &is_binary/1)
    end

    test "all language codes are lowercase" do
      languages = AzureTTS.supported_languages()
      assert Enum.all?(languages, fn lang -> lang == String.downcase(lang) end)
    end
  end

  describe "behaviour compliance" do
    test "implements Prismatic.Audio.TTS.Behaviour" do
      assert function_exported?(AzureTTS, :synthesize, 2)
      assert function_exported?(AzureTTS, :health_check, 0)
      assert function_exported?(AzureTTS, :list_voices, 1)
      assert function_exported?(AzureTTS, :supported_formats, 0)
      assert function_exported?(AzureTTS, :supported_languages, 0)
    end

    test "synthesize/2 returns tuple" do
      result = AzureTTS.synthesize("test")
      assert is_tuple(result)
      assert tuple_size(result) == 2
    end

    test "health_check/0 returns atom" do
      result = AzureTTS.health_check()
      assert is_atom(result)
    end

    test "list_voices/1 returns tuple" do
      result = AzureTTS.list_voices()
      assert is_tuple(result)
      assert tuple_size(result) == 2
    end
  end

  describe "SSML generation" do
    # Test XML escaping indirectly through synthesize
    test "handles text with special XML characters" do
      # Should not crash even with special chars (will fail due to no config)
      result = AzureTTS.synthesize("Hello <world> & \"test\" 'quotes'")
      assert {:error, _} = result
    end

    test "handles text with unicode characters" do
      result = AzureTTS.synthesize("Ahoj světe! 你好世界")
      assert {:error, _} = result
    end
  end

  describe "options handling" do
    test "accepts speed option" do
      result = AzureTTS.synthesize("test", speed: 1.5)
      assert {:error, _} = result
    end

    test "accepts pitch option" do
      result = AzureTTS.synthesize("test", pitch: 5)
      assert {:error, _} = result
    end

    test "accepts format option" do
      result = AzureTTS.synthesize("test", format: :wav)
      assert {:error, _} = result
    end

    test "accepts voice option" do
      result = AzureTTS.synthesize("test", voice: "cs-CZ-VlastaNeural")
      assert {:error, _} = result
    end

    test "accepts multiple options" do
      result =
        AzureTTS.synthesize("test",
          voice: "en-GB-RyanNeural",
          format: :mp3,
          speed: 0.8,
          pitch: -3
        )

      assert {:error, _} = result
    end
  end
end
