# Run via:  mix run tools/profile_request.exs [route]
# Default route: /api/v1/health
#
# Captures:
#   - Per-stage telemetry (endpoint, router_dispatch, plug.telemetry events)
#   - 5 warmup + 10 measured dispatches
#   - eprof top-20 functions by accumulated time
#   - Cold vs warm comparison (just the very first request)
#
# Output is plain text to stdout. Run with `MIX_ENV=dev`.

route =
  case System.argv() do
    [] -> "/api/v1/health"
    [r | _] -> r
  end

IO.puts("\n=== Profiling route: #{route} (env=#{Mix.env()}) ===\n")

# --- 1. Warm up + boot ---
Application.ensure_all_started(:prismatic_web)
Application.ensure_all_started(:phoenix)

# Make sure the endpoint compiled
Code.ensure_loaded?(PrismaticWeb.Endpoint) or raise "PrismaticWeb.Endpoint missing"

# --- 2. Telemetry handler that captures every event we care about ---
:ets.new(:profile_events, [:named_table, :public, :duplicate_bag])

events_to_capture = [
  [:phoenix, :endpoint, :start],
  [:phoenix, :endpoint, :stop],
  [:phoenix, :router_dispatch, :start],
  [:phoenix, :router_dispatch, :stop],
  [:phoenix, :error_rendered],
  [:phoenix, :live_view, :mount, :start],
  [:phoenix, :live_view, :mount, :stop],
  [:phoenix, :controller_render, :start],
  [:phoenix, :controller_render, :stop]
]

handler = fn event, measurements, metadata, _ ->
  :ets.insert(:profile_events, {event, measurements, metadata, System.monotonic_time()})
end

for ev <- events_to_capture do
  :telemetry.attach({:profile, ev}, ev, handler, nil)
end

# --- 3. Helper: dispatch one request, return total micros ---
dispatch_once = fn route ->
  :ets.delete_all_objects(:profile_events)

  {time_us, _result} =
    :timer.tc(fn ->
      try do
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticWeb.Endpoint)
        |> Phoenix.ConnTest.dispatch(PrismaticWeb.Endpoint, :get, route)
      rescue
        e ->
          IO.puts("  request crashed: #{Exception.message(e)}")
          {:error, :crash}
      end
    end)

  events = :ets.tab2list(:profile_events)
  {time_us, events}
end

# --- 4. COLD measurement (very first request only) ---
IO.puts("--- COLD request (no warm-up) ---")
{cold_us, cold_events} = dispatch_once.(route)
IO.puts("  cold total: #{Float.round(cold_us / 1000, 2)} ms (#{length(cold_events)} telemetry events)")

# Show the cold breakdown
defmodule ProfHelpers do
  def event_summary(events) do
    # group by event name; pair start+stop
    by_name =
      Enum.group_by(events, fn {name, _, _, _} -> Enum.join(Enum.map(name, &Atom.to_string/1), ".") end)

    Enum.flat_map(by_name, fn {name, evs} ->
      durs =
        evs
        |> Enum.map(fn {_, m, _, _} -> m[:duration] end)
        |> Enum.reject(&is_nil/1)

      cond do
        durs == [] -> []
        true -> [{name, length(evs), Enum.sum(durs)}]
      end
    end)
  end
end

IO.puts("\n  cold telemetry breakdown (event -> count, total native):")

cold_events
|> ProfHelpers.event_summary()
|> Enum.sort_by(fn {_, _, t} -> -t end)
|> Enum.each(fn {name, count, total_native} ->
  ms = System.convert_time_unit(total_native, :native, :microsecond) / 1000
  IO.puts("    #{String.pad_trailing(name, 50)} count=#{count}  total=#{Float.round(ms, 2)}ms")
end)

# --- 5. Warmup ---
IO.puts("\n--- Warming up (5 dispatches) ---")
for _ <- 1..5, do: dispatch_once.(route)

# --- 6. Measured runs ---
IO.puts("\n--- Measured (10 dispatches) ---")

samples =
  for i <- 1..10 do
    {us, events} = dispatch_once.(route)
    {i, us, events}
  end

times_us = Enum.map(samples, fn {_, us, _} -> us end)

defmodule Stats do
  def percentile(sorted, p) do
    n = length(sorted)
    idx = max(0, trunc(p * n) - 1)
    Enum.at(sorted, idx)
  end
end

sorted = Enum.sort(times_us)
{min_us, max_us} = {hd(sorted), List.last(sorted)}
p50 = Stats.percentile(sorted, 0.5)
p95 = Stats.percentile(sorted, 0.95)
mean = Enum.sum(times_us) / length(times_us)

IO.puts(
  "  N=10  min=#{Float.round(min_us / 1000, 2)}ms  p50=#{Float.round(p50 / 1000, 2)}ms  p95=#{Float.round(p95 / 1000, 2)}ms  max=#{Float.round(max_us / 1000, 2)}ms  mean=#{Float.round(mean / 1000, 2)}ms"
)

IO.puts("  cold/warm-p50 ratio: #{Float.round(cold_us / p50, 2)}x")

# --- 7. Aggregate telemetry across measured runs ---
all_events = Enum.flat_map(samples, fn {_, _, evs} -> evs end)

IO.puts("\n  Aggregate telemetry across 10 runs (total native, then per-request avg ms):")

all_events
|> ProfHelpers.event_summary()
|> Enum.sort_by(fn {_, _, t} -> -t end)
|> Enum.each(fn {name, count, total_native} ->
  total_ms = System.convert_time_unit(total_native, :native, :microsecond) / 1000
  per_req = total_ms / 10
  IO.puts(
    "    #{String.pad_trailing(name, 50)} count=#{count}  total=#{Float.round(total_ms, 2)}ms  per-req=#{Float.round(per_req, 2)}ms"
  )
end)

# Detach handlers
for ev <- events_to_capture do
  :telemetry.detach({:profile, ev})
end

# --- 8. eprof top-20 by accumulated time over 10 runs ---
IO.puts("\n--- eprof top functions (10 dispatches) ---")

:eprof.start()
:eprof.start_profiling([self()])

for _ <- 1..10 do
  Phoenix.ConnTest.build_conn()
  |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticWeb.Endpoint)
  |> Phoenix.ConnTest.dispatch(PrismaticWeb.Endpoint, :get, route)
end

:eprof.stop_profiling()

# Capture eprof analysis output
{:ok, file} = StringIO.open("")

# eprof prints to group_leader; we redirect by using Mix.shell or just use :eprof.analyze with own output

eprof_path = "/tmp/eprof_request.txt"
:eprof.log(String.to_charlist(eprof_path))
:eprof.analyze(:total)
:eprof.stop()

content =
  case File.read(eprof_path) do
    {:ok, c} -> c
    _ -> "(eprof log empty)"
  end

# Show top 30 lines after the header
lines = String.split(content, "\n")

show =
  lines
  |> Enum.with_index()
  |> Enum.filter(fn {l, _} ->
    String.contains?(l, "%") or String.match?(l, ~r/[0-9]+\s+[0-9]+\s+\[/)
  end)
  |> Enum.take(40)

# Easier: dump top 60 lines of full file
IO.puts("(top 60 lines of #{eprof_path}:)")

lines
|> Enum.take(60)
|> Enum.each(&IO.puts("  " <> &1))

IO.puts("\n=== Done ===")
