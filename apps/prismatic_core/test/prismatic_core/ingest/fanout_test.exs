defmodule PrismaticCore.Ingest.FanoutTest do
  use ExUnit.Case, async: false

  alias PrismaticCore.Ingest.{Envelope, Fanout}

  # Test-only handlers. They live inside this file so production code carries no
  # placeholder handler modules.

  defmodule OkHard do
    @behaviour PrismaticCore.Ingest.Handler
    @impl true
    def handle(_env), do: :ok
    @impl true
    def criticality, do: :hard
    @impl true
    def name, do: :ok_hard
  end

  defmodule OkSoft do
    @behaviour PrismaticCore.Ingest.Handler
    @impl true
    def handle(_env), do: :ok
    @impl true
    def criticality, do: :soft
    @impl true
    def name, do: :ok_soft
  end

  defmodule SoftDegraded do
    @behaviour PrismaticCore.Ingest.Handler
    @impl true
    def handle(_env), do: :degraded
    @impl true
    def criticality, do: :soft
    @impl true
    def name, do: :soft_degraded
  end

  defmodule SoftErroring do
    @behaviour PrismaticCore.Ingest.Handler
    @impl true
    def handle(_env), do: {:error, :kuzu_offline}
    @impl true
    def criticality, do: :soft
    @impl true
    def name, do: :soft_erroring
  end

  defmodule HardErroring do
    @behaviour PrismaticCore.Ingest.Handler
    @impl true
    def handle(_env), do: {:error, :postgres_down}
    @impl true
    def criticality, do: :hard
    @impl true
    def name, do: :hard_erroring
  end

  defmodule Crashing do
    @behaviour PrismaticCore.Ingest.Handler
    @impl true
    def handle(_env), do: raise("boom")
    @impl true
    def criticality, do: :soft
    @impl true
    def name, do: :crashing
  end

  setup do
    {:ok, env} =
      Envelope.new(%{
        kind: :event,
        domain: :dd_entity,
        source: %{system: :czech_ares, key: "12345678"},
        payload: %{name: "Acme"}
      })

    {:ok, envelope: env}
  end

  describe "process/2 — happy path" do
    test "returns :ok and one report per handler", %{envelope: env} do
      assert {:ok, report} = Fanout.process(env, handlers: [OkHard, OkSoft])

      assert report.envelope_id == env.id
      assert report.status == :ok
      assert length(report.handlers) == 2
      assert Enum.all?(report.handlers, &(&1.result == :ok))
    end

    test "preserves handler order in the report", %{envelope: env} do
      {:ok, report} = Fanout.process(env, handlers: [OkHard, OkSoft, SoftDegraded])
      assert Enum.map(report.handlers, & &1.name) == [:ok_hard, :ok_soft, :soft_degraded]
    end
  end

  describe "process/2 — soft failures" do
    test "soft :degraded does not abort fan-out", %{envelope: env} do
      assert {:ok, report} = Fanout.process(env, handlers: [OkHard, SoftDegraded])
      assert report.status == :ok

      degraded = Enum.find(report.handlers, &(&1.name == :soft_degraded))
      assert degraded.result == :degraded
    end

    test "soft {:error, _} does not abort fan-out", %{envelope: env} do
      assert {:ok, report} = Fanout.process(env, handlers: [OkHard, SoftErroring])
      assert report.status == :ok

      erroring = Enum.find(report.handlers, &(&1.name == :soft_erroring))
      assert erroring.result == {:error, :kuzu_offline}
    end

    test "crashing handler is contained via catch and reported as {:error, {kind, reason}}",
         %{envelope: env} do
      assert {:ok, report} = Fanout.process(env, handlers: [OkHard, Crashing])

      assert report.status == :ok
      crashed = Enum.find(report.handlers, &(&1.name == :crashing))
      # `raise "boom"` in Crashing.handle becomes {:error, %RuntimeError{...}} at the catch
      assert match?({:error, {:error, %RuntimeError{message: "boom"}}}, crashed.result)
    end
  end

  describe "process/2 — hard failures" do
    test "hard {:error, _} aborts fan-out", %{envelope: env} do
      assert {:error, report} = Fanout.process(env, handlers: [HardErroring, OkSoft])
      assert report.status == :aborted

      hard = Enum.find(report.handlers, &(&1.name == :hard_erroring))
      assert hard.result == {:error, :postgres_down}
    end

    test "soft handler result is still included in a hard-abort report", %{envelope: env} do
      {:error, report} = Fanout.process(env, handlers: [HardErroring, SoftDegraded])
      assert length(report.handlers) == 2
      assert Enum.any?(report.handlers, &(&1.name == :soft_degraded))
    end
  end

  describe "process/2 — telemetry" do
    test "emits :start and :stop events", %{envelope: env} do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach_many(
        "fanout-test-#{inspect(ref)}",
        [
          [:prismatic_core, :ingest, :fanout, :start],
          [:prismatic_core, :ingest, :fanout, :stop]
        ],
        fn event, measurements, metadata, _ ->
          send(test_pid, {ref, event, measurements, metadata})
        end,
        nil
      )

      Fanout.process(env, handlers: [OkHard])

      assert_receive {^ref, [:prismatic_core, :ingest, :fanout, :start], _, _}, 500
      assert_receive {^ref, [:prismatic_core, :ingest, :fanout, :stop], measurements, metadata}, 500
      assert measurements.duration_us >= 0
      assert metadata.status == :ok

      :telemetry.detach("fanout-test-#{inspect(ref)}")
    end

    test "emits :handler_failed for each soft failure", %{envelope: env} do
      test_pid = self()
      ref = make_ref()

      :telemetry.attach(
        "fanout-soft-test-#{inspect(ref)}",
        [:prismatic_core, :ingest, :fanout, :handler_failed],
        fn _event, measurements, metadata, _ ->
          send(test_pid, {ref, :handler_failed, measurements, metadata})
        end,
        nil
      )

      Fanout.process(env, handlers: [OkHard, SoftErroring, SoftDegraded])

      # :degraded is not ok_result — it IS ok for fanout semantics but the test
      # deliberately uses SoftDegraded to assert only genuine soft *errors* fire.
      # SoftDegraded returns :degraded which IS ok, so it should NOT fire.
      # Only SoftErroring should produce an event.
      assert_receive {^ref, :handler_failed, _, %{handler: :soft_erroring}}, 500
      refute_receive {^ref, :handler_failed, _, %{handler: :soft_degraded}}, 100

      :telemetry.detach("fanout-soft-test-#{inspect(ref)}")
    end
  end
end
