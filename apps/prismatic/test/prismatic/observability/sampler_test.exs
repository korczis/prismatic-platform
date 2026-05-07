defmodule Prismatic.Observability.SamplerTest do
  use ExUnit.Case, async: false

  alias Prismatic.Observability.LogEvent
  alias Prismatic.Observability.Sampler

  setup do
    # Ensure the Sampler GenServer is running with predictable config
    case GenServer.whereis(Sampler) do
      nil -> {:ok, _} = Sampler.start_link([])
      _ -> :ok
    end

    Sampler.reset()

    on_exit(fn ->
      if pid = GenServer.whereis(Sampler), do: Sampler.reset()
      _ = pid
    end)

    :ok
  end

  defp event(level \\ :info, fp \\ "fp-" <> Integer.to_string(:rand.uniform(1_000_000))) do
    %LogEvent{level: level, message: "x", fingerprint: fp, timestamp: DateTime.utc_now()}
  end

  describe "should_persist?/1" do
    test "always passes events without a fingerprint" do
      e = %{event(:error, nil) | fingerprint: nil}
      assert Sampler.should_persist?(e)
    end

    test "always passes :critical level regardless of count" do
      fp = "critical-fp"

      Enum.each(1..1_000, fn _ ->
        assert Sampler.should_persist?(%LogEvent{
                 level: :critical,
                 message: "boom",
                 fingerprint: fp,
                 timestamp: DateTime.utc_now()
               })
      end)
    end

    test "first :info event passes" do
      assert Sampler.should_persist?(event(:info, "fp-info-1"))
    end

    test "first 100 errors of a fingerprint all pass" do
      fp = "fp-error-burst"

      Enum.each(1..100, fn _ ->
        assert Sampler.should_persist?(event(:error, fp)) == true
      end)
    end

    test "after sample_after, sampling kicks in (1-in-rate passes)" do
      fp = "fp-error-sampled"

      # Burn through the first 100 (full rate).
      Enum.each(1..100, fn _ -> Sampler.should_persist?(event(:error, fp)) end)

      # Next 1000 events: at sample_rate=10, we expect roughly 10% passes.
      passes =
        Enum.count(1..1000, fn _ -> Sampler.should_persist?(event(:error, fp)) end)

      assert passes < 200, "expected sampling to drop most events; got #{passes}/1000"
      assert passes > 50, "expected some passes; got #{passes}/1000"
    end

    test "stats include tracked_fingerprints" do
      Enum.each(1..5, fn i -> Sampler.should_persist?(event(:warning, "fp-#{i}")) end)
      stats = Sampler.stats()
      assert stats.alive
      assert stats.tracked_fingerprints >= 5
    end
  end
end
