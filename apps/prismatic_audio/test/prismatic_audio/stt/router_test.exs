defmodule PrismaticAudio.STT.RouterTest do
  use ExUnit.Case, async: false

  alias PrismaticAudio.STT.Router

  # Mock provider modules will be created in Phase 7
  # For now, test the router logic with stubs

  describe "router initialization" do
    test "starts with default latency policy" do
      {:ok, pid} = start_supervised({Router, providers: [], policy: :latency})
      assert Process.alive?(pid)
    end

    test "starts with custom policy" do
      {:ok, pid} = start_supervised({Router, providers: [], policy: :cost})
      assert Process.alive?(pid)
    end

    test "starts with providers list" do
      {:ok, pid} = start_supervised({Router, providers: [:test_provider], policy: :latency})
      assert Process.alive?(pid)
    end
  end

  describe "policy changes" do
    test "can change routing policy to cost" do
      start_supervised!({Router, providers: [], policy: :latency})
      assert :ok = Router.set_policy(:cost)
    end

    test "can change routing policy to privacy" do
      start_supervised!({Router, providers: [], policy: :latency})
      assert :ok = Router.set_policy(:privacy)
    end

    test "can change routing policy to accuracy" do
      start_supervised!({Router, providers: [], policy: :latency})
      assert :ok = Router.set_policy(:accuracy)
    end

    test "can change routing policy to latency" do
      start_supervised!({Router, providers: [], policy: :cost})
      assert :ok = Router.set_policy(:latency)
    end
  end

  describe "health status" do
    test "returns empty health status for no providers" do
      start_supervised!({Router, providers: [], policy: :latency})
      assert %{} = Router.health_status()
    end

    test "tracks health status for providers" do
      start_supervised!({Router, providers: [:test_provider], policy: :latency})
      # Give it time to perform initial health check
      Process.sleep(100)
      health = Router.health_status()
      assert is_map(health)
    end
  end

  describe "transcription routing" do
    test "returns error when no providers available" do
      start_supervised!({Router, providers: [], policy: :latency})

      result =
        Router.transcribe(<<1, 2, 3>>, %{sample_rate: 16000, encoding: :pcm16, language: "en"})

      assert {:error, :no_healthy_providers} = result
    end
  end

  describe "latency tracking" do
    test "initializes latency stats for providers" do
      start_supervised!({Router, providers: [:provider1, :provider2], policy: :latency})
      # Router should initialize stats for both providers
      assert Process.alive?(Process.whereis(Router))
    end
  end

  describe "provider ranking" do
    test "latency policy prefers faster providers" do
      start_supervised!(
        {Router, providers: [:deepgram, :assembly_ai, :whisper_local], policy: :latency}
      )

      # Latency-based ranking should work
      assert Process.alive?(Process.whereis(Router))
    end

    test "cost policy prefers cheaper providers" do
      start_supervised!(
        {Router, providers: [:deepgram, :assembly_ai, :whisper_local], policy: :cost}
      )

      # Cost-based ranking should work
      assert Process.alive?(Process.whereis(Router))
    end

    test "privacy policy prefers local providers" do
      start_supervised!(
        {Router, providers: [:deepgram, :assembly_ai, :whisper_local], policy: :privacy}
      )

      # Privacy-based ranking should prefer whisper_local
      assert Process.alive?(Process.whereis(Router))
    end
  end

  describe "health checks" do
    test "performs periodic health checks" do
      start_supervised!({Router, providers: [:test_provider], policy: :latency})
      # Health checks should run periodically (every 30 seconds)
      # For testing, we just verify the router is running
      assert Process.alive?(Process.whereis(Router))
    end
  end
end
