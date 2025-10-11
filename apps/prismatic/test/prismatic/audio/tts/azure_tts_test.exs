defmodule Prismatic.Audio.TTS.AzureTTSTest do
  use ExUnit.Case, async: true

  alias Prismatic.Audio.TTS.AzureTTS

  describe "synthesize/2" do
    test "returns not_implemented error" do
      assert {:error, :not_implemented} = AzureTTS.synthesize("Hello world")
    end

    test "returns not_implemented error with options" do
      assert {:error, :not_implemented} = AzureTTS.synthesize("Hello", voice: "en-US-JennyNeural")
    end

    test "handles nil text" do
      assert {:error, :not_implemented} = AzureTTS.synthesize(nil)
    end

    test "handles empty text" do
      assert {:error, :not_implemented} = AzureTTS.synthesize("")
    end

    test "handles long text" do
      long_text = String.duplicate("test ", 1000)
      assert {:error, :not_implemented} = AzureTTS.synthesize(long_text)
    end
  end

  describe "health_check/0" do
    test "returns error status" do
      assert :error = AzureTTS.health_check()
    end
  end

  describe "list_voices/1" do
    test "returns not_implemented error" do
      assert {:error, :not_implemented} = AzureTTS.list_voices()
    end

    test "returns not_implemented error with options" do
      assert {:error, :not_implemented} = AzureTTS.list_voices(language: "en")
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
      assert length(formats) > 0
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
      assert length(languages) > 0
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
end
