defmodule PrismaticAudio.NativeTest do
  use ExUnit.Case, async: true

  alias PrismaticAudio.Native

  describe "NIF loading" do
    test "loaded?/0 returns true when NIF is loaded" do
      assert Native.loaded?() == true
    end
  end

  describe "decode_opus/2" do
    test "returns not_implemented error (placeholder)" do
      # Valid Opus header (placeholder test)
      opus_data = <<79, 112, 117, 115, 72, 101, 97, 100>>

      assert {:error, _reason} = Native.decode_opus(opus_data, 16000)
    end
  end

  describe "normalize_audio/2" do
    test "returns not_implemented error (placeholder)" do
      # Placeholder PCM data
      pcm_data = <<0, 0, 0, 0>>

      assert {:error, _reason} = Native.normalize_audio(pcm_data, -16.0)
    end
  end
end
