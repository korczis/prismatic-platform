defmodule PrismaticOsintCore.Infrastructure.RateLimiterAccountingTest do
  @moduledoc """
  Regression (GitLab #2115, item 1): the refill read the whole table with
  `:ets.tab2list/1` and then wrote every row back whole, computed from that
  snapshot. A token spent after the snapshot and before the refill reached its
  row came back: the bucket was set to its snapshot level, as if the request
  had never been made. Spends were a lookup followed by a separate
  `:ets.update_element/3`, so two callers reading the same count could both
  take the same token.

  The refill now updates each bucket by compare-and-swap on the row as it reads
  it, and a spend takes its token with one conditional `:ets.select_replace/2`.

  The refill under test is run by calling `handle_info(:refill_tokens, state)`
  from a task, not by sending `:refill_tokens` to the limiter: each handled
  `:refill_tokens` schedules the next one, so a message sent to the shared
  limiter would leave it an extra refill timer for the rest of the run. The
  table is public, so the task refills the same rows the limiter does.

  The limiter registers under its module name and owns the named table
  `:osint_rate_limits` (see `RateLimiterTest`), so this module is synchronous.
  Every row it adds has a key of its own and is deleted on exit.
  """
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Infrastructure.RateLimiter

  @table :osint_rate_limits
  # Enough rows that the refill is still working through them long after the
  # test has seen it start: the spends below take microseconds, the rows
  # between the first and the last one of this test take milliseconds.
  @rows 50_000
  @spenders 32
  @attempts_per_spender 50
  # Rounds of first requests racing on a fresh source. The race needs two
  # callers to miss the row before either creates it, so one round can pass on
  # the old code by chance; many rounds make that unlikely.
  @first_touch_rounds 50
  @first_touch_attempts 4

  setup do
    limiter = Process.whereis(RateLimiter) || start_supervised!(RateLimiter)
    %{limiter: limiter}
  end

  describe "a refill running while tokens are spent" do
    test "does not give back a token spent after it started" do
      prefix = "issue-2115-refill-#{System.unique_integer([:positive])}-"
      keys = for i <- 1..@rows, do: prefix <> Integer.to_string(i)
      stale = System.monotonic_time(:millisecond) - 60_000

      # Full buckets with refill rate 0: a refill only restamps last_refill and
      # adds nothing, so a spent bucket that holds tokens again after the
      # refill can only have been written back from a copy read before the
      # spend.
      :ets.insert(@table, Enum.map(keys, &{&1, 10.0, 10, 0, stale}))
      on_exit(fn -> delete_rows(keys) end)

      # The refill visits rows in table order. The first of this test's rows
      # tells the test the refill has started; the last is spent from while
      # the refill is still on the rows in between.
      ours = MapSet.new(keys)

      in_refill_order =
        for {key, _tokens, _max, _rate, _last} <- :ets.tab2list(@table),
            MapSet.member?(ours, key),
            do: key

      first = List.first(in_refill_order)
      target = List.last(in_refill_order)

      # The limiter's own 1 s refill restamps these rows too. A stamp taken
      # before this point can come from a refill that has already finished
      # with every row, so only a stamp at or after it shows a refill that is
      # still working through them.
      refill_started = System.monotonic_time(:millisecond)
      refill = Task.async(fn -> RateLimiter.handle_info(:refill_tokens, %{}) end)

      await_restamped(first, refill_started, deadline(10_000))

      for _token <- 1..10 do
        assert :ok = RateLimiter.check_rate_limit(target)
      end

      assert {:error, :rate_limited} = RateLimiter.check_rate_limit(target)
      assert {:noreply, %{}} = Task.await(refill, 30_000)

      # The snapshot refill wrote 10.0 back here.
      assert [{^target, +0.0, 10, 0, refilled_at}] = :ets.lookup(@table, target)
      assert refilled_at > stale
      assert {:error, :rate_limited} = RateLimiter.check_rate_limit(target)
    end
  end

  describe "tokens spent at the same time" do
    test "are each granted once" do
      source = "issue-2115-spend-#{System.unique_integer([:positive])}"
      tokens = 200

      # Refill rate 0, so the limiter's own refill adds nothing during the test.
      :ets.insert(@table, {source, tokens * 1.0, tokens, 0, System.monotonic_time(:millisecond)})
      on_exit(fn -> delete_rows([source]) end)

      test_pid = self()

      spenders =
        for _spender <- 1..@spenders do
          Task.async(fn ->
            send(test_pid, {:ready, self()})

            # Released together, so the spends overlap as much as they can.
            receive do
              :go -> :ok
            end

            Enum.count(1..@attempts_per_spender, fn _attempt ->
              RateLimiter.check_rate_limit(source) == :ok
            end)
          end)
        end

      for %Task{pid: pid} <- spenders, do: assert_receive({:ready, ^pid}, 5_000)
      for %Task{pid: pid} <- spenders, do: send(pid, :go)

      granted = spenders |> Task.await_many(30_000) |> Enum.sum()

      # 32 x 50 attempts against 200 tokens: every token is granted, none twice.
      assert granted == tokens
      assert [{^source, +0.0, ^tokens, 0, _last_refill}] = :ets.lookup(@table, source)
    end
  end

  describe "each refill tick" do
    test "reports the buckets it visited and the ones it could not refill" do
      source = "issue-2115-telemetry-#{System.unique_integer([:positive])}"
      :ets.insert(@table, {source, 0.0, 10, 0, System.monotonic_time(:millisecond)})
      on_exit(fn -> delete_rows([source]) end)

      handler = "issue-2115-refill-telemetry-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler,
          [:prismatic_osint_core, :rate_limiter, :refill],
          &__MODULE__.forward_refill_tick/4,
          self()
        )

      on_exit(fn -> :telemetry.detach(handler) end)

      # Run in this process, so only this tick's event is matched below; the
      # limiter's own ticks report from the limiter process.
      assert {:noreply, %{}} = RateLimiter.handle_info(:refill_tokens, %{})
      me = self()

      assert_received {:refill_tick, ^me, %{buckets: buckets, contended: contended},
                       %{contended_sources: contended_sources}}

      assert buckets >= 1
      assert contended == length(contended_sources)
      refute source in contended_sources
    end
  end

  describe "the first requests for a source that has no row yet" do
    test "do not reset the bucket another of them created" do
      # Unknown sources get the default bucket: 10 tokens, 2 per second. The
      # first request is let through without spending one, so a round may grant
      # 10 + 1 plus what the refill adds while it runs. On the old code every
      # caller that found no row wrote a full bucket over whatever was there,
      # giving back the tokens spent from it, and was let through itself.
      over_limit =
        for round <- 1..@first_touch_rounds, reduce: [] do
          acc ->
            source = "issue-2115-first-#{System.unique_integer([:positive])}-#{round}"
            on_exit(fn -> delete_rows([source]) end)

            {granted, elapsed_ms} = race_first_requests(source)
            # +1 ms either side: the bucket is stamped in whole milliseconds.
            allowed = 10 + 1 + div(2 * (elapsed_ms + 2), 1000)

            if granted > allowed, do: [{source, granted, allowed} | acc], else: acc
        end

      assert over_limit == []
    end
  end

  defp race_first_requests(source) do
    test_pid = self()

    callers =
      for _caller <- 1..@spenders do
        Task.async(fn ->
          send(test_pid, {:ready, self()})

          receive do
            :go -> :ok
          end

          Enum.count(1..@first_touch_attempts, fn _attempt ->
            RateLimiter.check_rate_limit(source) == :ok
          end)
        end)
      end

    for %Task{pid: pid} <- callers, do: assert_receive({:ready, ^pid}, 5_000)
    started = System.monotonic_time(:millisecond)
    for %Task{pid: pid} <- callers, do: send(pid, :go)
    granted = callers |> Task.await_many(30_000) |> Enum.sum()
    {granted, System.monotonic_time(:millisecond) - started}
  end

  @doc false
  def forward_refill_tick(_event, measurements, metadata, test_pid) do
    send(test_pid, {:refill_tick, self(), measurements, metadata})
  end

  defp deadline(ms), do: System.monotonic_time(:millisecond) + ms

  # Spins until a refill that started at or after `since` has restamped `key`,
  # i.e. it has read the table and is working through the rows. No sleep: the
  # window the test needs is the time the refill spends on the rows after `key`.
  defp await_restamped(key, since, deadline) do
    case :ets.lookup(@table, key) do
      [{^key, _tokens, _max, _rate, refilled_at}] when refilled_at >= since ->
        :ok

      [{^key, _tokens, _max, _rate, _older}] ->
        if System.monotonic_time(:millisecond) > deadline do
          flunk("the refill did not reach #{key} within 10 s")
        end

        await_restamped(key, since, deadline)
    end
  end

  defp delete_rows(keys) do
    if :ets.whereis(@table) != :undefined do
      Enum.each(keys, &:ets.delete(@table, &1))
    end
  end
end
