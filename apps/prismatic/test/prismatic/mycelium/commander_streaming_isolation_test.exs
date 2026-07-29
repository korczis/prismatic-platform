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
    # The stub reports being reached before it dies. Without that signal a test
    # can only observe that the call returned :ok, which a regression that skips
    # the streaming call entirely would also produce — the containment would go
    # untested while the suite stayed green.
    #
    # The signal carries a per-registration token. Streaming is detached, so a
    # task started by an earlier test can still be in flight and will reach
    # whichever process currently holds EventWriter's globally registered name —
    # this stub. An untagged message would then be indistinguishable from one
    # caused by the call under test.
    test_pid = self()
    token = make_ref()

    stub =
      spawn(fn ->
        receive do
          _any ->
            send(test_pid, {:event_writer_called, token})
            exit(:event_writer_down)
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

    token
  end

  # A writer that accepts the call and then never answers, so the streaming task
  # stays alive. Used to tell the async branches apart: waiting on it is
  # observable as elapsed time, whereas a dying writer finishes too fast to
  # distinguish "waited" from "did not".
  defp register_silent_event_writer do
    stub = spawn(fn -> Process.sleep(:infinity) end)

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

  # `maybe_stream_patterns/3` only proceeds when something is registered under
  # `PatternStreamingPropagator`'s name; setup/0 unregisters it for the whole
  # module. Any live process satisfies the check — propagate_batch/2 is a plain
  # module function and never calls a process of that name — so this exists purely
  # to get past the guard and reach the code under test.
  defmodule StubRegistryApi do
    @moduledoc false

    # Enough entities for RealSources to yield patterns, so the propagation path
    # actually reaches streaming instead of short-circuiting on an empty list.
    def get_all_entities(_opts) do
      {:ok,
       [
         %{slug: "streaming-fixture-a", type: :collector, capabilities: [:common]},
         %{slug: "streaming-fixture-b", type: :analyzer, capabilities: [:common, :rare]}
       ]}
    end

    def get_statistics, do: {:ok, %{by_capability: %{common: 2, rare: 1}}}
  end

  # Points RealSources at the stub above for the duration of one test. Without
  # patterns, `maybe_stream_patterns/3` takes its empty-list clause and the
  # streaming path is never entered at all.
  defp inject_stub_registry do
    holder_name = :commander_streaming_stub_registry
    holder = spawn(fn -> Process.sleep(:infinity) end)
    Process.register(holder, holder_name)

    Application.put_env(:prismatic, :mycelium_meta_registry, holder_name)
    Application.put_env(:prismatic, :mycelium_meta_registry_api, StubRegistryApi)

    on_exit(fn ->
      Application.delete_env(:prismatic, :mycelium_meta_registry)
      Application.delete_env(:prismatic, :mycelium_meta_registry_api)
      if Process.alive?(holder), do: Process.exit(holder, :kill)
    end)

    :ok
  end

  defp register_live_propagator_name do
    stub = spawn(fn -> Process.sleep(:infinity) end)
    Process.register(stub, PatternStreamingPropagator)

    on_exit(fn -> if Process.alive?(stub), do: Process.exit(stub, :kill) end)

    stub
  end

  describe "stream_patterns_best_effort/3" do
    test "contains an exit raised by the event writer" do
      token = register_dying_event_writer()

      # Guard the test against silently degrading into a no-op: if the fixture
      # ever stops encoding, propagate_batch/2 would short-circuit on
      # {:error, :no_valid_patterns} and never reach the failing writer, so the
      # assertion below would pass without exercising the containment at all.
      assert {:ok, _encoded} = PatternEncoder.encode_pattern(hd(sample_patterns()))

      # Without containment this exit propagates and kills the caller.
      assert :ok = Commander.stream_patterns_best_effort(sample_patterns(), [:nabla], false)

      # And the failure must actually have been reached. Streaming is detached on
      # purpose, so the signal arrives shortly after the call returns rather than
      # before it — assert_receive waits for it instead of assuming it is already
      # in the mailbox.
      assert_receive {:event_writer_called, ^token},
                     2_000,
                     "streaming never reached the event writer; the containment was not exercised"
    end

    test "an empty pattern list is a no-op" do
      register_dying_event_writer()

      # Only the return value is asserted. "The writer was never called" cannot be
      # checked here and it would be dishonest to pretend otherwise: streaming is
      # detached, EventWriter is a globally registered name, and a task started by
      # any earlier test can still be in flight and reach whichever stub currently
      # holds that name. The signal identifies the stub, not the caller, so a
      # refute_receive would be asserting something it cannot observe — it failed
      # exactly that way when the whole mycelium suite ran together.
      #
      # The positive assertion in the test above carries the weight, and it does
      # bite: removing the streaming call makes it fail with "streaming never
      # reached the event writer".
      assert :ok = Commander.stream_patterns_best_effort([], [:nabla], false)
    end

    test "neither async setting blocks the caller" do
      # Streaming runs inside handle_call({:propagate, ...}) on the singleton,
      # named Commander, where GenServer calls are serialized. Waiting for the
      # streaming task there — however briefly — stalls every other caller,
      # including Commander.status/0 with its own 5s client timeout, and mycelial
      # evolution drives this path on a periodic cycle with async: false.
      #
      # The writer accepts the call and never answers, so an implementation that
      # waits shows up as elapsed time rather than as a wrong return value.
      register_silent_event_writer()

      for async <- [true, false] do
        {elapsed_us, :ok} =
          :timer.tc(fn ->
            Commander.stream_patterns_best_effort(sample_patterns(), [:nabla], async)
          end)

        assert elapsed_us < 1_000_000,
               "async: #{async} took #{div(elapsed_us, 1000)}ms against a writer that never answers; " <>
                 "it waited for the streaming task and would stall the shared Commander"
      end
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

    test "a stalled event writer does not hold the shared Commander" do
      # The tests above call stream_patterns_best_effort/3 directly, which does
      # not go through the singleton. This one drives the real path: streaming
      # happens inside handle_call({:propagate, ...}), where GenServer calls are
      # serialized, so any wait there is paid by every other caller — and
      # mycelial evolution runs this on a periodic cycle.
      register_silent_event_writer()

      # Both guards must be satisfied or the test passes vacuously. setup/0
      # unregisters PatternStreamingPropagator for the module, and without a
      # meta-registry there are no patterns — either alone makes
      # maybe_stream_patterns/3 return before the streaming call, so the
      # elapsed-time assertion would hold even with the blocking wait restored.
      register_live_propagator_name()
      inject_stub_registry()

      assert Process.whereis(PatternStreamingPropagator), "the streaming guard is not satisfied"

      # `async: false` on purpose — that is what
      # Prismatic.Evolution.Mechanisms.Mycelial.propagate/2 passes on its periodic
      # cycle, and it is the setting a synchronous wait would act on. The default
      # (async: true) would take the other branch and prove nothing.
      {elapsed_us, result} =
        :timer.tc(fn -> Commander.propagate(:platform, bidirectional: true, async: false) end)

      assert {:ok, propagation} = result

      assert propagation.patterns_discovered > 0,
             "no patterns were discovered, so streaming was never reached"

      assert elapsed_us < 5_000_000,
             "propagate/1 took #{div(elapsed_us, 1000)}ms against a writer that never answers; " <>
               "the streaming wait is being charged to the shared Commander"

      # A concurrent caller must still get served promptly afterwards.
      assert {:ok, _} = Commander.get_network_health()
    end

    test "propagation still succeeds when no streaming propagator is registered" do
      refute Process.whereis(PatternStreamingPropagator)

      assert {:ok, result} = Commander.propagate(:platform)
      assert Map.has_key?(result, :patterns_discovered)
    end
  end
end
