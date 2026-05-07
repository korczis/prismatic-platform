defmodule PrismaticAudio.STT.Providers.DeepgramTest do
  use ExUnit.Case, async: true

  alias PrismaticAudio.STT.Providers.Deepgram

  @moduletag :external_api

  describe "provider implementation" do
    test "implements behaviour" do
      assert function_exported?(Deepgram, :transcribe, 3)
      assert function_exported?(Deepgram, :health_check, 0)
      assert function_exported?(Deepgram, :provider_name, 0)
    end

    test "provider_name returns :deepgram" do
      assert Deepgram.provider_name() == :deepgram
    end
  end

  describe "health_check/0" do
    test "returns unhealthy when no API key" do
      # Clear any existing API key
      System.delete_env("DEEPGRAM_API_KEY")

      assert {:ok, :unhealthy} = Deepgram.health_check()
    end

    @tag :skip
    test "returns healthy with valid API key" do
      # This test requires a valid API key
      # Skip in CI/CD unless API key is available
      if System.get_env("DEEPGRAM_API_KEY") do
        assert {:ok, status} = Deepgram.health_check()
        assert status in [:healthy, :degraded]
      end
    end
  end

  describe "transcribe/3" do
    test "returns error when no API key" do
      System.delete_env("DEEPGRAM_API_KEY")

      audio_data = :crypto.strong_rand_bytes(1024)
      config = %{sample_rate: 16_000, encoding: :opus, language: "cs"}

      assert {:error, :missing_api_key} = Deepgram.transcribe(audio_data, config)
    end

    @tag :skip
    test "transcribes audio with valid API key" do
      # This test requires a valid API key and real audio data
      # Skip in CI/CD unless API key is available
      if System.get_env("DEEPGRAM_API_KEY") do
        # Would need real audio data here
        # audio_data = File.read!("test/fixtures/sample.opus")
        # config = %{sample_rate: 16000, encoding: :opus, language: "cs"}
        # assert {:ok, transcription} = Deepgram.transcribe(audio_data, config)
        # assert is_binary(transcription.text)
      end
    end
  end
end
