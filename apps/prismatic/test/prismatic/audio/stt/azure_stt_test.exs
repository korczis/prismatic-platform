defmodule Prismatic.Audio.STT.AzureSTTTest do
  use ExUnit.Case, async: true

  alias Prismatic.Audio.STT.AzureSTT

  describe "transcribe/2" do
    test "returns not_implemented error" do
      assert {:error, :not_implemented} = AzureSTT.transcribe(<<0, 1, 2>>)
    end

    test "returns not_implemented error with options" do
      assert {:error, :not_implemented} = AzureSTT.transcribe(<<0, 1, 2>>, language: "en")
    end

    test "handles nil audio" do
      assert {:error, :not_implemented} = AzureSTT.transcribe(nil)
    end

    test "handles empty audio" do
      assert {:error, :not_implemented} = AzureSTT.transcribe(<<>>)
    end
  end

  describe "health_check/0" do
    test "returns error status" do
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
      assert length(formats) > 0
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
      assert length(languages) > 0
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
      result = AzureSTT.transcribe(<<0>>)
      assert is_tuple(result)
      assert tuple_size(result) == 2
    end

    test "health_check/0 returns atom" do
      result = AzureSTT.health_check()
      assert is_atom(result)
    end
  end
end
