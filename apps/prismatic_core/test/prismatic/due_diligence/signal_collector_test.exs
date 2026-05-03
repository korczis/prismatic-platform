defmodule Prismatic.DueDiligence.SignalCollectorTest do
  use ExUnit.Case, async: false

  alias Prismatic.DueDiligence.SignalCollector

  describe "collect/1 with default adapter" do
    test "returns ok tuple with empty signals and source descriptors" do
      ctx = %{
        subject: "Acme s.r.o.",
        options: %{sources: [:internal, :osint]}
      }

      assert {:ok, %{signals: signals, sources: sources, flags: flags}} =
               SignalCollector.collect(ctx)

      assert signals == []
      assert length(sources) == 2

      assert Enum.find(sources, &(&1.type == :internal))
      assert Enum.find(sources, &(&1.type == :osint))

      assert Enum.any?(flags, &(&1.code == :internal_no_match))
      assert Enum.any?(flags, &(&1.code == :osint_skipped))
    end

    test "handles unknown source kinds gracefully" do
      ctx = %{
        subject: "Acme",
        options: %{sources: [:weird_source]}
      }

      assert {:ok, %{sources: [source]}} = SignalCollector.collect(ctx)
      assert source.type == :weird_source
      assert source.status == :skipped
    end

    test "returns error tuple for invalid context shape" do
      assert {:error, :invalid_context} = SignalCollector.collect(%{})
    end

    test "emits per-source telemetry stop events" do
      handler_id = "sc-test-#{System.unique_integer()}"
      test_pid = self()

      :telemetry.attach(
        handler_id,
        [:prismatic, :decision_pipeline, :signal_collector, :source, :stop],
        fn _event, measurements, metadata, _config ->
          send(test_pid, {:source_stop, measurements, metadata})
        end,
        nil
      )

      ctx = %{
        run_id: "test-run-123",
        subject: "Acme s.r.o.",
        options: %{sources: [:internal, :osint]}
      }

      assert {:ok, _} = SignalCollector.collect(ctx)

      assert_receive {:source_stop, m1, meta1}, 200
      assert_receive {:source_stop, m2, meta2}, 200

      kinds = Enum.sort([meta1.kind, meta2.kind])
      assert kinds == [:internal, :osint]

      for {m, meta} <- [{m1, meta1}, {m2, meta2}] do
        assert is_integer(m.duration_ms) and m.duration_ms >= 0
        assert meta.run_id == "test-run-123"
        assert meta.status in [:ok, :skipped, :unavailable, :error, :unknown]
        assert is_binary(meta.source_name)
      end

      :telemetry.detach(handler_id)
    end
  end

  describe "collect/1 with custom adapter" do
    setup do
      previous = Application.get_env(:prismatic_core, :due_diligence_adapter)

      Application.put_env(
        :prismatic_core,
        :due_diligence_adapter,
        Prismatic.DueDiligence.SignalCollectorTest.FakeAdapter
      )

      on_exit(fn ->
        if previous do
          Application.put_env(:prismatic_core, :due_diligence_adapter, previous)
        else
          Application.delete_env(:prismatic_core, :due_diligence_adapter)
        end
      end)

      :ok
    end

    test "delegates to configured adapter" do
      ctx = %{subject: "Acme", options: %{sources: [:internal]}}

      assert {:ok, %{signals: [signal]}} = SignalCollector.collect(ctx)
      assert signal.source == "fake_adapter"
    end

    test "converts adapter exceptions into error tuples" do
      Application.put_env(
        :prismatic_core,
        :due_diligence_adapter,
        Prismatic.DueDiligence.SignalCollectorTest.CrashingAdapter
      )

      ctx = %{subject: "Acme", options: %{sources: [:internal]}}

      assert {:error, {:adapter_crashed, _}} = SignalCollector.collect(ctx)
    end
  end

  defmodule FakeAdapter do
    @moduledoc false
    def collect(_ctx) do
      {:ok,
       %{
         signals: [
           %{
             id: "fake-1",
             type: :test,
             label: "fake signal",
             value: nil,
             weight: 0.5,
             confidence: 0.5,
             source: "fake_adapter",
             evidence: [],
             flags: []
           }
         ],
         sources: [],
         flags: []
       }}
    end
  end

  defmodule CrashingAdapter do
    @moduledoc false
    def collect(_ctx), do: raise("adapter boom")
  end
end
