defmodule PrismaticAudioTest do
  use ExUnit.Case, async: true

  describe "health/0" do
    test "returns ok status with version info" do
      assert %{
               status: :ok,
               app: :prismatic_audio,
               version: version,
               uptime_ms: uptime
             } = PrismaticAudio.health()

      assert is_binary(version)
      assert is_integer(uptime)
      assert uptime >= 0
    end
  end
end
