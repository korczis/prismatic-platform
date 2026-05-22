defmodule PrismaticEmbodiment.IdentityInvariantEngine.StabilityMonitorTest do
  use ExUnit.Case

  alias PrismaticEmbodiment.IdentityInvariantEngine.StabilityMonitor

  describe "start_link/1" do
    test "starts GenServer registered under avatar_id" do
      avatar_id = :rand.uniform(1_000_000) + 5_000_000_000

      {:ok, pid} = StabilityMonitor.start_link(avatar_id)

      assert is_pid(pid)
      assert Process.alive?(pid)

      GenServer.stop(pid)
    end
  end

  describe "telemetry emission" do
    test "emits stability event with score 1.0 when no drifts" do
      avatar_id = :rand.uniform(1_000_000) + 6_000_000_000
      ref = make_ref()
      test_pid = self()

      :telemetry.attach(
        "test-stability-#{avatar_id}",
        [:prismatic, :embodiment, :identity, :stability],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {ref, measurements, metadata})
        end,
        nil
      )

      {:ok, pid} = StabilityMonitor.start_link(avatar_id)

      # Force immediate emission
      send(pid, :emit_stability)

      assert_receive {^ref, %{score: 1.0}, %{avatar_id: ^avatar_id, drifts_count: 0}}, 1000

      :telemetry.detach("test-stability-#{avatar_id}")
      GenServer.stop(pid)
    end
  end
end
