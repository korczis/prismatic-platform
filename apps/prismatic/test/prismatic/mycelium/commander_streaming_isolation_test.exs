defmodule Prismatic.Mycelium.CommanderStreamingIsolationTest do
  @moduledoc """
  Regression test: a failing pattern-streaming propagator must not fail an
  otherwise-successful propagation.

  🇨🇿 Proč tento test existuje:
    `maybe_stream_patterns/3` je výslovně best-effort — jeho výsledek nevstupuje do
    hlášených metrik. Při refaktoru se ale ztratil `rescue`, který ten volací bod
    dřív obaloval, takže výjimka (nebo exit z `GenServer.call`) probublala přes
    `execute_propagation/4` do vnějšího `rescue e -> {:error, e}` a proměnila už
    dokončenou propagaci — s vypočtenými `patterns_discovered` i výsledky — v tvrdé
    `{:error, e}`.

  The failure is injected at the seam where it actually originates.
  `PatternStreamingPropagator.propagate_batch/2` is a plain module function — it
  never calls a process of its own name — and in sync mode it reaches
  `EventStreamingAdapter.write_event_sync/3` and then
  `EventWriter.write_event/3`, which is a real `GenServer.call`. A stub
  registered under `EventWriter`'s name that dies when called therefore
  reproduces the exit; a stub registered under the propagator's name would not.

  Verified in both directions: with the containment removed this suite fails with
  `(EXIT) :event_writer_down`, and passes with it in place.

  Runs `async: false` because it temporarily owns globally registered names.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Commander
  alias Prismatic.Mycelium.PatternEncoder
  alias Prismatic.Mycelium.PatternStreamingPropagator
  alias Prismatic.Orchestrator.EventWriter

  setup do
    # The Commander is normally started by the application supervisor; start one
    # here when it is not running so the test does not depend on boot order.
    if is_nil(Process.whereis(Commander)) do
      {:ok, commander} = Commander.start_link([])

      on_exit(fn ->
        if Process.alive?(commander), do: GenServer.stop(commander, :normal, 5_000)
      end)
    end

    # If the real propagator is running, step aside for the duration of the test
    # and put it back afterwards.
    previous = Process.whereis(PatternStreamingPropagator)
    if previous, do: Process.unregister(PatternStreamingPropagator)

    on_exit(fn ->
      if Process.whereis(PatternStreamingPropagator) do
        Process.unregister(PatternStreamingPropagator)
      end

      if previous && Process.alive?(previous) do
        Process.register(previous, PatternStreamingPropagator)
      end
    end)

    :ok
  end

  defp register_dying_stub do
    stub =
      spawn(fn ->
        receive do
          _any -> exit(:streaming_backend_down)
        end
      end)

    Process.register(stub, PatternStreamingPropagator)

    on_exit(fn -> if Process.alive?(stub), do: Process.exit(stub, :kill) end)

    stub
  end

  # A pattern in the shape Propagator/PatternEncoder expect, so the streaming call
  # is actually reached instead of being short-circuited on an empty list.
  defp sample_patterns do
    [
      %{
        domain: :osint,
        agent_id: "streaming-isolation-fixture",
        fingerprint: "meta:test:streaming-isolation-fixture",
        success_metrics: %{accuracy: 0.9, processing_time_ms: 0, efficiency: 0.9},
        context: %{
          pattern_type: :test,
          original_domain: :osint,
          capabilities: [],
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      }
    ]
  end

  # Registers a process under EventWriter's name that dies the moment it is
  # called. This is the seam where a streaming failure actually originates:
  # propagate_batch/2 with async: false reaches
  # EventStreamingAdapter.write_event_sync/3 -> EventWriter.write_event/3, which
  # is a real GenServer.call and therefore exits when the server dies.
  defp register_dying_event_writer do
    stub =
      spawn(fn ->
        receive do
          _any -> exit(:event_writer_down)
        end
      end)

    previous = Process.whereis(EventWriter)
    if previous, do: Process.unregister(EventWriter)
    Process.register(stub, EventWriter)

    on_exit(fn ->
      if Process.whereis(EventWriter), do: Process.unregister(EventWriter)
      if Process.alive?(stub), do: Process.exit(stub, :kill)
      if previous && Process.alive?(previous), do: Process.register(previous, EventWriter)
    end)

    stub
  end

  describe "stream_patterns_best_effort/3" do
    test "contains an exit raised by the event writer" do
      register_dying_event_writer()

      # Guard the test against silently degrading into a no-op: if the fixture
      # ever stops encoding, propagate_batch/2 would short-circuit on
      # {:error, :no_valid_patterns} and never reach the failing writer, so the
      # assertion below would pass without exercising the containment at all.
      assert {:ok, _encoded} = PatternEncoder.encode_pattern(hd(sample_patterns()))

      # Without containment this exit propagates and kills the caller.
      assert :ok = Commander.stream_patterns_best_effort(sample_patterns(), [:nabla], false)
    end

    test "an empty pattern list is a no-op even with a dying event writer" do
      register_dying_event_writer()

      assert :ok = Commander.stream_patterns_best_effort([], [:nabla], false)
    end
  end

  describe "propagation end to end" do
    test "a dying streaming propagator does not fail the propagation" do
      register_dying_stub()

      assert {:ok, result} = Commander.propagate(:platform)

      # The propagation's own results must be intact — streaming never feeds them.
      assert Map.has_key?(result, :patterns_discovered)
      assert Map.has_key?(result, :pattern_flows)
      assert is_integer(result.patterns_discovered)
    end

    test "propagation still succeeds when no streaming propagator is registered" do
      refute Process.whereis(PatternStreamingPropagator)

      assert {:ok, result} = Commander.propagate(:platform)
      assert Map.has_key?(result, :patterns_discovered)
    end
  end
end
