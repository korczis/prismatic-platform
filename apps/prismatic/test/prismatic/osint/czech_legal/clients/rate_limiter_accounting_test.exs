defmodule Prismatic.OSINT.CzechLegal.Clients.RateLimiterAccountingTest do
  @moduledoc """
  Regression (GitLab #2115): `Clients.RateLimiter` kept the token accounting
  that !131 fixed in `PrismaticOsintCore.Infrastructure.RateLimiter`.

  - `check_rate/2` was a lookup followed by a separate `:ets.update_element/3`,
    so two callers reading the same count could both take the same token.
  - A caller that found no row wrote a full bucket over whatever another first
    caller had created and spent from in the meantime.
  - The refill folded over the table and wrote back
    `min(max_tokens, tokens + refill_rate)` computed from the row it had read,
    so a token spent between that read and the write came back.
  - A 429 (`handle_rate_limit_hit/1`) wrote the whole row back from a lookup,
    token count included, with the same effect.

  The races are concurrent, so the tests that show them run many overlapping
  operations and check the totals: exact ones, or bounds that leave room only
  for the limiter's own refill tick. On the fixed code the totals hold every
  time; on the old code they come out wrong as soon as two writers interleave
  once, so these tests can only pass there by chance.

  The refill and the 429 handling under test are run by calling the limiter's
  callbacks from a task, not by messaging the limiter: each handled
  `:refill_tokens` schedules the next one, so a message sent to the shared
  limiter would leave it an extra refill timer for the rest of the run. The
  table is public, so the task changes the same rows the limiter does.

  The limiter registers under its module name and owns the named table, so
  this module is synchronous. Every row it adds is deleted on exit.
  """
  use ExUnit.Case, async: false

  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter

  @table :osint_czech_legal_rate_limits
  @spenders 32
  @attempts_per_spender 50
  # Rounds of first checks racing on a client that has no row. The race needs
  # two callers to miss the row before either creates it, so one round can
  # pass on the old code by chance; many rounds make that unlikely.
  @first_check_rounds 50
  @first_check_attempts 4
  # Spends made while the refill or the 429 handling runs over and over.
  @background_spends 20_000
  @max_refills 20_000
  @max_hits 2_000
  # The limiter's own refill tick, which also runs during these tests.
  @tick_ms 1_000

  setup do
    Process.whereis(RateLimiter) || start_supervised!(RateLimiter)
    :ok
  end

  describe "tokens spent at the same time" do
    test "are each granted once" do
      client = Issue2115.ConcurrentSpend
      tokens = 200

      # Refill rate 0, so the limiter's own refill adds nothing during the test.
      put_row({client, tokens, tokens, 0})

      granted =
        race(@spenders, fn ->
          Enum.count(1..@attempts_per_spender, fn _attempt ->
            RateLimiter.check_rate(client, {1, :minute}) == :ok
          end)
        end)

      # 32 x 50 attempts against 200 tokens: every token is granted, none twice.
      assert Enum.sum(granted) == tokens
      assert [{^client, 0, ^tokens, 0}] = :ets.lookup(@table, client)
    end
  end

  describe "the first checks of a client that has no row yet" do
    test "do not reset the bucket another of them created" do
      client = Issue2115.FirstCheck
      on_exit(fn -> delete_rows([client]) end)

      # {1, :minute} is a refill rate of 0 tokens per second, so a round grants
      # exactly the default bucket of 10 plus the first check, which is let
      # through without spending. On the old code every caller that found no
      # row wrote a full bucket over whatever was there and was let through.
      granted_per_round =
        for _round <- 1..@first_check_rounds do
          :ets.delete(@table, client)

          @spenders
          |> race(fn ->
            Enum.count(1..@first_check_attempts, fn _attempt ->
              RateLimiter.check_rate(client, {1, :minute}) == :ok
            end)
          end)
          |> Enum.sum()
        end

      assert Enum.uniq(granted_per_round) == [11]
    end
  end

  describe "a refill running while tokens are spent" do
    test "adds to the tokens the bucket holds, never back to what it read" do
      client = Issue2115.RefillDuringSpends
      start_tokens = 1_000_000
      rate = 1_000

      # The maximum is far out of reach, so every refill adds exactly `rate`
      # and every spend takes exactly one token. A rate of 1_000 keeps the two
      # apart in the total: a spent token written back by the refill leaves
      # it off a multiple of 1_000, a refill overwritten by a spender that
      # read the count before it takes a whole 1_000 away.
      put_row({client, start_tokens, 1_000_000_000, rate})

      started = System.monotonic_time(:millisecond)
      refills = Task.async(fn -> refill_until_stopped(0) end)
      spends = Task.async(fn -> spend(client, @background_spends) end)

      spent = Task.await(spends, 60_000)
      send(refills.pid, :stop)
      refilled = Task.await(refills, 60_000)
      elapsed_ms = System.monotonic_time(:millisecond) - started

      assert spent == @background_spends
      assert refilled > 0

      [{^client, tokens, _max, ^rate}] = :ets.lookup(@table, client)
      added = tokens - start_tokens + spent

      # The limiter's own ticks add `rate` too, at most once per second.
      assert rem(added, rate) == 0, "#{rem(added, rate)} spent token(s) were given back"
      assert div(added, rate) >= refilled, "a refill was lost to a stale spend"
      assert div(added, rate) <= refilled + div(elapsed_ms, @tick_ms) + 1
    end
  end

  describe "a 429 handled while tokens are spent" do
    @tag :capture_log
    test "changes the limits and leaves the spent tokens spent" do
      client = Issue2115.HitDuringSpends
      start_tokens = 1_000_000
      max_tokens = 1_000_000_000

      # Refill rate 0. Each 429 cuts the maximum by 20% and raises the rate to
      # its floor of 1; the task puts both back after every hit, so the
      # maximum stays far above the count and only a limiter tick that lands
      # between a hit and that reset can add a token (one per tick).
      put_row({client, start_tokens, max_tokens, 0})

      started = System.monotonic_time(:millisecond)
      hits = Task.async(fn -> hit_until_stopped(client, max_tokens, 0) end)
      spends = Task.async(fn -> spend(client, @background_spends) end)

      spent = Task.await(spends, 60_000)
      send(hits.pid, :stop)
      hit = Task.await(hits, 60_000)
      elapsed_ms = System.monotonic_time(:millisecond) - started

      assert spent == @background_spends
      assert hit > 0

      [{^client, tokens, ^max_tokens, 0}] = :ets.lookup(@table, client)
      given_back = tokens - (start_tokens - spent)

      assert given_back >= 0
      assert given_back <= div(elapsed_ms, @tick_ms) + 1, "#{given_back} spent tokens came back"
    end
  end

  # Inserts `row`, replacing a leftover from an earlier run, and deletes it when
  # the test exits.
  defp put_row({client, _tokens, _max, _rate} = row) do
    :ets.insert(@table, row)
    on_exit(fn -> delete_rows([client]) end)
  end

  # Runs `fun` in `count` tasks released together, so their calls overlap as
  # much as they can, and returns their results.
  defp race(count, fun) do
    test_pid = self()

    tasks =
      for _task <- 1..count do
        Task.async(fn ->
          send(test_pid, {:ready, self()})

          receive do
            :go -> fun.()
          end
        end)
      end

    for %Task{pid: pid} <- tasks, do: assert_receive({:ready, ^pid}, 5_000)
    for %Task{pid: pid} <- tasks, do: send(pid, :go)
    Task.await_many(tasks, 60_000)
  end

  # Spends `count` tokens one check at a time and returns how many were granted.
  defp spend(client, count) do
    Enum.count(1..count, fn _attempt -> RateLimiter.check_rate(client, {1, :second}) == :ok end)
  end

  # Runs the refill callback until told to stop (or @max_refills times) and
  # returns how many refills ran.
  defp refill_until_stopped(@max_refills), do: @max_refills

  defp refill_until_stopped(done) do
    receive do
      :stop -> done
    after
      0 ->
        {:noreply, _state} = RateLimiter.handle_info(:refill_tokens, %{reservations: %{}})
        refill_until_stopped(done + 1)
    end
  end

  # Runs the 429 callback until told to stop (or @max_hits times), putting the
  # maximum and the rate back after each hit, and returns how many hits ran.
  defp hit_until_stopped(_client, _max_tokens, @max_hits), do: @max_hits

  defp hit_until_stopped(client, max_tokens, done) do
    receive do
      :stop -> done
    after
      0 ->
        {:noreply, _state} =
          RateLimiter.handle_cast({:rate_limit_hit, client}, %{reservations: %{}})

        true = :ets.update_element(@table, client, [{3, max_tokens}, {4, 0}])
        hit_until_stopped(client, max_tokens, done + 1)
    end
  end

  defp delete_rows(clients) do
    if :ets.whereis(@table) != :undefined do
      Enum.each(clients, &:ets.delete(@table, &1))
    end
  end
end
