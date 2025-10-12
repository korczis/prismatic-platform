defmodule PrismaticAudio.STT.Providers.WhisperLocalTest do
  use ExUnit.Case, async: true

  alias PrismaticAudio.STT.Providers.WhisperLocal

  describe "provider implementation" do
    test "implements behaviour" do
      assert function_exported?(WhisperLocal, :transcribe, 3)
      assert function_exported?(WhisperLocal, :health_check, 0)
      assert function_exported?(WhisperLocal, :provider_name, 0)
    end

    test "provider_name returns :whisper_local" do
      assert WhisperLocal.provider_name() == :whisper_local
    end
  end

  describe "health_check/0" do
    test "returns unhealthy (stub not implemented)" do
      assert {:ok, :unhealthy} = WhisperLocal.health_check()
    end
  end

  describe "transcribe/3" do
    test "returns not_implemented error (stub)" do
      audio_data = :crypto.strong_rand_bytes(1024)
      config = %{sample_rate: 16000, encoding: :opus, language: "cs"}

      assert {:error, :not_implemented} = WhisperLocal.transcribe(audio_data, config, [])
    end
  end
end
