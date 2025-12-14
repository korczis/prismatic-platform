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
    test "returns detailed not_implemented error with context" do
      audio_data = :crypto.strong_rand_bytes(1024)
      config = %{sample_rate: 16000, encoding: :opus, language: "cs"}

      assert {:error, {:not_implemented, details}} =
               WhisperLocal.transcribe(audio_data, config, [])

      # Verify error details are comprehensive
      assert details.phase == 8
      assert details.feature == "local_whisper_transcription"
      assert :deepgram in details.alternatives
      assert :assembly_ai in details.alternatives
      assert details.audio_size_kb == 1
      assert details.requested_language == "cs"
      assert is_binary(details.message)
    end

    test "includes audio size in error details" do
      # Create larger audio sample
      audio_data = :crypto.strong_rand_bytes(5120)
      config = %{sample_rate: 16000, encoding: :pcm16, language: "en"}

      assert {:error, {:not_implemented, details}} =
               WhisperLocal.transcribe(audio_data, config, [])

      assert details.audio_size_kb == 5
    end
  end

  describe "implementation_status/0" do
    test "returns comprehensive status information" do
      status = WhisperLocal.implementation_status()

      assert status.status == :pending
      assert status.phase == 8
      assert is_list(status.requirements)
      assert !Enum.empty?(status.requirements)
      assert is_list(status.alternatives)
      assert !Enum.empty?(status.alternatives)
      assert is_list(status.benefits_when_complete)
    end
  end
end
