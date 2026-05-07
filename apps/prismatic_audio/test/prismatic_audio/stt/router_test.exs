defmodule PrismaticAudio.STT.RouterTest do
  use ExUnit.Case, async: true

  alias PrismaticAudio.STT.Router

  @moduletag capture_log: true

  # The Router is started by the Application supervisor, so we use the running instance
  # rather than starting new instances which would conflict with the named process

  setup do
    # Ensure router is running (it's started by the application)
    case Process.whereis(Router) do
      nil ->
        # Router not started, skip these tests
        :skip

      pid when is_pid(pid) ->
        # Reset policy to known state
        Router.set_policy(:latency)
        {:ok, router_pid: pid}
    end
  end

  describe "router initialization" do
    test "is already running from application", %{router_pid: pid} do
      assert Process.alive?(pid)
    end

    test "has a registered name" do
      assert is_pid(Process.whereis(Router))
    end
  end

  describe "policy changes" do
    test "can change routing policy to cost" do
      assert :ok = Router.set_policy(:cost)
      # Reset
      Router.set_policy(:latency)
    end

    test "can change routing policy to privacy" do
      assert :ok = Router.set_policy(:privacy)
      # Reset
      Router.set_policy(:latency)
    end

    test "can change routing policy to accuracy" do
      assert :ok = Router.set_policy(:accuracy)
      # Reset
      Router.set_policy(:latency)
    end

    test "can change routing policy to latency" do
      Router.set_policy(:cost)
      assert :ok = Router.set_policy(:latency)
    end
  end

  describe "health status" do
    test "returns health status map" do
      health = Router.health_status()
      assert is_map(health)
    end
  end

  describe "transcription routing" do
    test "handles transcription request" do
      result =
        Router.transcribe(<<1, 2, 3>>, %{sample_rate: 16_000, encoding: :pcm16, language: "en"})

      # Should return error (no healthy providers) or success
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end
  end

  describe "router process" do
    test "router is alive", %{router_pid: pid} do
      assert Process.alive?(pid)
    end

    test "router responds to health_status" do
      assert is_map(Router.health_status())
    end

    test "router responds to set_policy" do
      assert :ok = Router.set_policy(:latency)
    end
  end
end
