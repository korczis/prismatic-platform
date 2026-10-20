defmodule PrismaticCer.CacheTtlSecondsTest do
  @moduledoc """
  `PrismaticCer.Cache.put/4` takes `:ttl` in seconds (GitLab #2120). A TTL built with
  `:timer.hours/1` or `to_timeout/1` is in milliseconds, so "6 hours" kept an entry for about
  250 days: a "read, not listed" unreliable-payer answer, a sanctions list or a vetting stayed
  cached until the node restarted. This guard reads every module under `lib/` and refuses a
  millisecond TTL handed to the cache, directly or through a module attribute.
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.Cache

  @lib Path.expand("../../lib", __DIR__)

  @millisecond_builder ~S"(?::timer\.(?:hours|minutes|seconds)\(|to_timeout\()"

  # The offending `ttl:` expressions in `source`: a millisecond builder written at the call
  # site, or a module attribute defined with one and passed as `ttl: @attribute`.
  defp millisecond_ttls(source) do
    direct =
      ~r/ttl:\s*#{@millisecond_builder}[^)]*\)/
      |> Regex.scan(source)
      |> Enum.map(&hd/1)

    via_attribute =
      ~r/^\s*@(\w+)\s+#{@millisecond_builder}/m
      |> Regex.scan(source, capture: :all_but_first)
      |> Enum.map(&hd/1)
      |> Enum.filter(&(source =~ ~r/ttl:\s*@#{&1}\b/))
      |> Enum.map(&"ttl: @#{&1}")

    direct ++ via_attribute
  end

  test "no module hands the cache a TTL in milliseconds" do
    files = Path.wildcard(Path.join(@lib, "**/*.ex"))
    assert length(files) > 20, "expected the prismatic_cer lib modules under #{@lib}"

    offenders =
      for file <- files,
          ttl <- millisecond_ttls(File.read!(file)) do
        "#{Path.relative_to(file, @lib)}: #{ttl}"
      end

    assert offenders == []
  end

  test "positive control: the detector finds both shapes, and accepts seconds" do
    assert millisecond_ttls("Cache.put(:t, k, v, ttl: :timer.hours(6))") == ["ttl: :timer.hours(6)"]
    assert millisecond_ttls("Cache.put(:t, k, v, ttl: to_timeout(hour: 4))") == ["ttl: to_timeout(hour: 4)"]

    assert millisecond_ttls("""
             @list_ttl to_timeout(hour: 6)
             def f, do: Cache.put(:t, k, v, ttl: @list_ttl)
           """) == ["ttl: @list_ttl"]

    assert millisecond_ttls("@ttl 6 * 60 * 60\ndef f, do: Cache.put(:t, k, v, ttl: @ttl)") == []
    assert millisecond_ttls("@timeout to_timeout(second: 5)\ndef f, do: Task.await(t, @timeout)") == []
  end

  test "Cache.put/4 reads the TTL in seconds" do
    key = {__MODULE__, make_ref()}
    :ok = Cache.put(:cer_cache, key, :value, ttl: 6 * 60 * 60)
    on_exit(fn -> Cache.delete(:cer_cache, key) end)

    [{^key, :value, expires_at}] = :ets.lookup(:cer_cache, key)
    remaining = expires_at - System.monotonic_time(:second)

    assert remaining > 6 * 60 * 60 - 60
    assert remaining <= 6 * 60 * 60
  end
end
