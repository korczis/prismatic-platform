defmodule PrismaticAudio.STT.Providers.AssemblyAITest do
  use ExUnit.Case, async: true

  alias PrismaticAudio.STT.Providers.AssemblyAI

  @moduletag :external_api

  describe "provider implementation" do
    test "implements behaviour" do
      assert function_exported?(AssemblyAI, :transcribe, 3)
      assert function_exported?(AssemblyAI, :health_check, 0)
      assert function_exported?(AssemblyAI, :provider_name, 0)
    end

    test "provider_name returns :assembly_ai" do
      assert AssemblyAI.provider_name() == :assembly_ai
    end
  end

  describe "health_check/0" do
    test "returns unhealthy when no API key" do
      System.delete_env("ASSEMBLYAI_API_KEY")

      assert {:ok, :unhealthy} = AssemblyAI.health_check()
    end
  end

  describe "transcribe/3" do
    test "returns error when no API key" do
      System.delete_env("ASSEMBLYAI_API_KEY")

      audio_data = :crypto.strong_rand_bytes(1024)
      config = %{sample_rate: 16_000, encoding: :opus, language: "cs"}

      assert {:error, :missing_api_key} = AssemblyAI.transcribe(audio_data, config)
    end
  end
end
