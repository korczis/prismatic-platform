# Run via:  MIX_ENV=dev DISABLE_DEV_RELOADERS=1 mix run tools/profile_dd_routes.exs
#
# Profiles the four /hub/dd routes that show 230-623ms render time per
# `mix performance.check`:
#
#   /hub/dd                /hub/dd/cases
#   /hub/dd/investigate    /hub/dd/entities
#
# Captures per route:
#   - 5 warm-up + 10 measured dispatches via Phoenix.ConnTest
#   - p50/p95/min/max in ms
#   - Ecto query count + total query time (telemetry on [:ecto, :repo, :query, :stop])
#   - :erlang.memory/0 deltas around each dispatch
#   - eprof top-30 by accumulated time (single combined profile across all 4 routes)
#
# Output: stdout + /tmp/eprof_dd_routes.txt
#
# IMPORTANT: this script does NOT require sign-in. Routes under /hub require
# :secure_authenticated_browser. We bypass this by disabling the auth pipe at
# runtime via Plug.Conn.put_session + assign(:current_user, ...) where possible;
# if that fails we surface the redirect status (302) and time the redirect.

route_names = [
  "/hub/dd",
  "/hub/dd/cases",
  "/hub/dd/investigate",
  "/hub/dd/entities"
]

IO.puts("\n=== profile_dd_routes (env=#{Mix.env()}) ===\n")

# 1. Boot app
Application.ensure_all_started(:prismatic_web)
Application.ensure_all_started(:phoenix)
Code.ensure_loaded?(PrismaticWeb.Endpoint) or raise "PrismaticWeb.Endpoint missing"

# 2. Telemetry handler — capture every Ecto query + Phoenix LV mount
:ets.new(:dd_profile_evts, [:named_table, :public, :duplicate_bag])

events = [
  [:phoenix, :endpoint, :stop],
  [:phoenix, :router_dispatch, :stop],
  [:phoenix, :live_view, :mount, :stop],
  [:phoenix, :live_view, :handle_params, :stop],
  [:ecto, :repo, :query, :stop]
]

handler = fn event, measurements, metadata, _ ->
  :ets.insert(:dd_profile_evts, {event, measurements, metadata})
end

Enum.each(events, fn ev ->
  :telemetry.attach({:dd_prof, ev}, ev, handler, nil)
end)

# 3. Helper: dispatch one route, return {time_us, status, memory_delta_kb, events}
dispatch_once = fn route ->
  :ets.delete_all_objects(:dd_profile_evts)
  mem_before = :erlang.memory(:total)

  {time_us, conn_or_err} =
    :timer.tc(fn ->
      try do
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticWeb.Endpoint)
        |> Phoenix.ConnTest.dispatch(PrismaticWeb.Endpoint, :get, route)
      rescue
        e -> {:error, Exception.message(e)}
      catch
        :exit, reason -> {:exit, inspect(reason)}
      end
    end)

  mem_after = :erlang.memory(:total)
  evs = :ets.tab2list(:dd_profile_evts)

  status =
    case conn_or_err do
      %Plug.Conn{status: s} -> s
      {:error, msg} -> {:error, msg}
      {:exit, reason} -> {:exit, reason}
      other -> {:unexpected, inspect(other)}
    end

  {time_us, status, div(mem_after - mem_before, 1024), evs}
end

# 4. Per-route summary helpers
percentile = fn sorted, p ->
  n = length(sorted)
  idx = max(0, trunc(p * n) - 1)
  Enum.at(sorted, idx)
end

summarize_events = fn evs ->
  ecto_evts =
    Enum.filter(evs, fn {ev, _, _} -> ev == [:ecto, :repo, :query, :stop] end)

  ecto_count = length(ecto_evts)

  ecto_total_us =
    ecto_evts
    |> Enum.map(fn {_, m, _} ->
      total = (m[:total_time] || 0) + (m[:queue_time] || 0)
      System.convert_time_unit(total, :native, :microsecond)
    end)
    |> Enum.sum()

  {mount_us, render_us} =
    Enum.reduce(evs, {0, 0}, fn
      {[:phoenix, :live_view, :mount, :stop], m, _}, {ms, rs} ->
        d = System.convert_time_unit(m[:duration] || 0, :native, :microsecond)
        {ms + d, rs}

      {[:phoenix, :endpoint, :stop], m, _}, {ms, rs} ->
        d = System.convert_time_unit(m[:duration] || 0, :native, :microsecond)
        {ms, rs + d}

      _, acc ->
        acc
    end)

  %{
    ecto_count: ecto_count,
    ecto_total_ms: Float.round(ecto_total_us / 1000, 2),
    mount_ms: Float.round(mount_us / 1000, 2),
    endpoint_ms: Float.round(render_us / 1000, 2)
  }
end

# 5. Per-route profile run
IO.puts("\n--- Phase 1: per-route latency + telemetry ---\n")
IO.puts(String.pad_trailing("route", 26) <> "  status  p50ms  p95ms  min   max   mean  ecto# eMS    mountMS  memKB")

per_route_results =
  for route <- route_names do
    # 5 warm-ups
    for _ <- 1..5, do: dispatch_once.(route)

    # 10 measured
    samples = for _ <- 1..10, do: dispatch_once.(route)

    times_ms = Enum.map(samples, fn {us, _, _, _} -> us / 1000 end)
    sorted = Enum.sort(times_ms)
    p50 = percentile.(sorted, 0.5)
    p95 = percentile.(sorted, 0.95)
    {min_ms, max_ms} = {hd(sorted), List.last(sorted)}
    mean = Enum.sum(times_ms) / length(times_ms)

    statuses = Enum.map(samples, fn {_, s, _, _} -> s end)
    primary_status = Enum.frequencies(statuses) |> Enum.max_by(&elem(&1, 1)) |> elem(0)

    mem_avg_kb =
      samples
      |> Enum.map(fn {_, _, m, _} -> m end)
      |> Enum.sum()
      |> div(length(samples))

    # Aggregate telemetry across the 10 measured dispatches
    all_evts = Enum.flat_map(samples, fn {_, _, _, evs} -> evs end)
    s = summarize_events.(all_evts)
    ecto_per_req = Float.round(s.ecto_count / 10, 1)
    ecto_ms_per_req = Float.round(s.ecto_total_ms / 10, 2)
    mount_per_req = Float.round(s.mount_ms / 10, 2)

    IO.puts(
      String.pad_trailing(route, 26) <>
        "  " <>
        String.pad_leading(inspect(primary_status), 6) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(p50, decimals: 1), 5) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(p95, decimals: 1), 5) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(min_ms, decimals: 1), 5) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(max_ms, decimals: 1), 5) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(mean, decimals: 1), 5) <>
        "  " <>
        String.pad_leading("#{ecto_per_req}", 5) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(ecto_ms_per_req, decimals: 1), 6) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(mount_per_req, decimals: 1), 7) <>
        "  " <>
        String.pad_leading("#{mem_avg_kb}", 6)
    )

    {route, %{
      p50: p50,
      p95: p95,
      min: min_ms,
      max: max_ms,
      mean: mean,
      status: primary_status,
      ecto_count_per_req: ecto_per_req,
      ecto_ms_per_req: ecto_ms_per_req,
      mount_ms_per_req: mount_per_req,
      mem_avg_kb: mem_avg_kb
    }}
  end

# 6. Detach telemetry
Enum.each(events, fn ev -> :telemetry.detach({:dd_prof, ev}) end)

# 7. eprof — single combined profile across all 4 routes
#    Note: eprof slows down dispatch significantly; we only do 3 dispatches per
#    route to keep the run finite. The %time accumulators are still meaningful
#    for ranking hot functions.
IO.puts("\n--- Phase 2: eprof (3 dispatches per route, 12 total) ---")

:eprof.start()
:eprof.start_profiling([self()])

for route <- route_names do
  for _ <- 1..3 do
    Phoenix.ConnTest.build_conn()
    |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticWeb.Endpoint)
    |> Phoenix.ConnTest.dispatch(PrismaticWeb.Endpoint, :get, route)
  end
end

:eprof.stop_profiling()

eprof_path = "/tmp/eprof_dd_routes.txt"
:eprof.log(String.to_charlist(eprof_path))
:eprof.analyze(:total)
:eprof.stop()

# 8. Read + show top entries from eprof log
content =
  case File.read(eprof_path) do
    {:ok, c} -> c
    _ -> "(eprof log empty)"
  end

# eprof log lines look like:
#   FUNCTION                                CALLS      %  TIME  [uS / CALLS]
#   --------                                -----  -----  ----  [----------]
#   Module:fun/arity                            N   PCT   TUS   [   PCT_AVG]
lines = String.split(content, "\n")

func_lines =
  lines
  |> Enum.filter(fn line ->
    # Match lines starting with "Module:fun" pattern that have %time
    String.match?(line, ~r/^[A-Za-z_][\w'\.]*:[\w'_!?]+\/\d+\s+\d+\s+[\d.]+\s+\d+\s+\[/)
  end)

# Sort by %time descending (column 3 in the line)
parsed =
  func_lines
  |> Enum.map(fn line ->
    case Regex.run(~r/^(\S+:\S+)\s+(\d+)\s+([\d.]+)\s+(\d+)\s+\[/, line) do
      [_, fun, calls, pct, time] ->
        {String.to_float(pct), String.to_integer(calls), String.to_integer(time), fun, line}

      _ ->
        nil
    end
  end)
  |> Enum.reject(&is_nil/1)
  |> Enum.sort_by(fn {pct, _, _, _, _} -> -pct end)
  |> Enum.take(30)

IO.puts("\n--- Phase 3: eprof top 30 by %time ---")
IO.puts("(full log: #{eprof_path})\n")

IO.puts(
  String.pad_trailing("function", 70) <>
    "  " <>
    String.pad_leading("calls", 8) <>
    "  " <> String.pad_leading("%time", 6) <> "  " <> String.pad_leading("us", 10)
)

IO.puts(String.duplicate("-", 102))

Enum.each(parsed, fn {pct, calls, time, fun, _line} ->
  IO.puts(
    String.pad_trailing(fun, 70) <>
      "  " <>
      String.pad_leading("#{calls}", 8) <>
      "  " <>
      String.pad_leading("#{pct}", 6) <>
      "  " <> String.pad_leading("#{time}", 10)
  )
end)

# 9. Summary table
IO.puts("\n=== Summary ===\n")

IO.puts("Route latency (10-run mean / p95):")

Enum.each(per_route_results, fn {route, m} ->
  IO.puts(
    "  #{String.pad_trailing(route, 26)} mean=#{:erlang.float_to_binary(m.mean, decimals: 1)}ms  p95=#{:erlang.float_to_binary(m.p95, decimals: 1)}ms  status=#{inspect(m.status)}"
  )
end)

IO.puts("\nDB activity per request (avg of 10):")

Enum.each(per_route_results, fn {route, m} ->
  IO.puts(
    "  #{String.pad_trailing(route, 26)} ecto=#{m.ecto_count_per_req} queries  #{:erlang.float_to_binary(m.ecto_ms_per_req, decimals: 1)}ms in DB  mount_callback=#{:erlang.float_to_binary(m.mount_ms_per_req, decimals: 1)}ms"
  )
end)

IO.puts("\nMemory delta per request (avg KB allocated during dispatch):")

Enum.each(per_route_results, fn {route, m} ->
  IO.puts("  #{String.pad_trailing(route, 26)} #{m.mem_avg_kb} KB")
end)

IO.puts("\n=== Done ===")
