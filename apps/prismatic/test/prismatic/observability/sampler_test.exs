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
      # `nil >= 5` is true in term order, so pin the type before the bound (#2110).
      assert is_integer(stats.tracked_fingerprints)
      assert stats.tracked_fingerprints >= 5
    end

    test "concurrent first-burst on a NEW fingerprint counts atomically (no TOCTOU)" do
      # Regression for the P0 race fix in `increment_count/3`. Before
      # the atomic-update_counter rewrite, two concurrent first
      # callers both saw `[]` from `:ets.lookup`, both attempted
      # `:ets.insert_new` (one lost), and both returned `1`. Result:
      # the count stayed pinned at 1 across hundreds of concurrent
      # calls and `sample_after` never tripped — sampler was a no-op
      # on first-burst.
      #
      # With the atomic counter form, 200 concurrent calls on a
      # never-seen fingerprint must increment to exactly 200.
      fp = "fp-toctou-regression-#{:erlang.unique_integer([:positive])}"

      tasks =
        for _ <- 1..200 do
          Task.async(fn ->
            Sampler.should_persist?(%LogEvent{
              level: :error,
              message: "burst",
              fingerprint: fp,
              timestamp: DateTime.utc_now()
            })
          end)
        end

      results = Enum.map(tasks, &Task.await(&1, 5_000))
      assert length(results) == 200

      # First 100 (sample_after for :error) MUST all pass at full rate.
      # The remaining 100: at sample_rate=10 we expect ~10. Combined
      # with the 100 unconditional passes, total passes should be in
      # the ~110 range. The CRITICAL assertion is that we observed
      # AT LEAST 100 distinct counter values implicitly (no all-100
      # passes would mean the counter never advanced past
      # `sample_after`).
      pass_count = Enum.count(results, & &1)
      assert pass_count >= 100, "expected sample_after threshold to pass; got #{pass_count}"
      assert pass_count <= 130, "expected sampler to drop most of the burst; got #{pass_count}"
    end
  end
end
