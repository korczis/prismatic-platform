# Run via:  MIX_ENV=dev DISABLE_DEV_RELOADERS=1 mix run tools/profile_home_labs.exs
#
# REAL profiling of /home and /labs LiveView routes that show ~15ms render time
# vs <1ms peer routes after CodeReloader gating. Also profiles /perimeter and
# /api/v1/health as fast-peer comparisons.
#
# Captures per route:
#   - 5 warm-up + 10 measured dispatches via Phoenix.ConnTest
#   - p50/p95/min/max/mean in ms
#   - LiveView mount duration via [:phoenix, :live_view, :mount, :stop]
#   - Endpoint duration via [:phoenix, :endpoint, :stop]
#   - Ecto query count + total time
#   - :erlang.memory/0 deltas
#   - eprof top-30 by %time across /home + /labs only (the two suspect routes)
#
# Output: stdout + /tmp/eprof_home.txt

routes = [
  {"/home", :live},
  {"/labs", :live},
  # Fast-peer controls
  {"/perimeter", :live},
  {"/api/v1/health", :http}
]

IO.puts("\n=== profile_home_labs (env=#{Mix.env()}) ===\n")

# 1. Boot
Application.ensure_all_started(:prismatic_web)
Application.ensure_all_started(:phoenix)
Code.ensure_loaded?(PrismaticWeb.Endpoint) or raise "PrismaticWeb.Endpoint missing"

# 2. Telemetry
:ets.new(:hl_profile_evts, [:named_table, :public, :duplicate_bag])

events = [
  [:phoenix, :endpoint, :stop],
  [:phoenix, :router_dispatch, :stop],
  [:phoenix, :live_view, :mount, :stop],
  [:phoenix, :live_view, :handle_params, :stop],
  [:ecto, :repo, :query, :stop]
]

handler = fn event, measurements, metadata, _ ->
  :ets.insert(:hl_profile_evts, {event, measurements, metadata})
end

Enum.each(events, fn ev ->
  :telemetry.attach({:hl_prof, ev}, ev, handler, nil)
end)

# 3. Helper
dispatch_once = fn route ->
  :ets.delete_all_objects(:hl_profile_evts)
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
  evs = :ets.tab2list(:hl_profile_evts)

  status =
    case conn_or_err do
      %Plug.Conn{status: s} -> s
      {:error, msg} -> {:error, msg}
      {:exit, reason} -> {:exit, reason}
      other -> {:unexpected, inspect(other)}
    end

  {time_us, status, div(mem_after - mem_before, 1024), evs}
end

# 4. Helpers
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
    ecto_total_ms: Float.round(ecto_total_us / 1000, 3),
    mount_ms: Float.round(mount_us / 1000, 3),
    endpoint_ms: Float.round(render_us / 1000, 3)
  }
end

# 5. Per-route runs
IO.puts("\n--- Phase 1: per-route latency + telemetry ---\n")
header =
  String.pad_trailing("route", 22) <>
  "  status  p50ms   p95ms   min    max    mean   ecto# eMS    mountMS  endptMS  memKB"

IO.puts(header)
IO.puts(String.duplicate("-", String.length(header)))

per_route_results =
  for {route, _kind} <- routes do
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

    all_evts = Enum.flat_map(samples, fn {_, _, _, evs} -> evs end)
    s = summarize_events.(all_evts)
    ecto_per_req = Float.round(s.ecto_count / 10, 1)
    ecto_ms_per_req = Float.round(s.ecto_total_ms / 10, 3)
    mount_per_req = Float.round(s.mount_ms / 10, 3)
    endpt_per_req = Float.round(s.endpoint_ms / 10, 3)

    IO.puts(
      String.pad_trailing(route, 22) <>
        "  " <>
        String.pad_leading(inspect(primary_status), 6) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(p50, decimals: 2), 6) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(p95, decimals: 2), 6) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(min_ms, decimals: 2), 5) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(max_ms, decimals: 2), 5) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(mean, decimals: 2), 5) <>
        "  " <>
        String.pad_leading("#{ecto_per_req}", 5) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(ecto_ms_per_req, decimals: 2), 6) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(mount_per_req, decimals: 2), 7) <>
        "  " <>
        String.pad_leading(:erlang.float_to_binary(endpt_per_req, decimals: 2), 7) <>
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
      endpoint_ms_per_req: endpt_per_req,
      mem_avg_kb: mem_avg_kb
    }}
  end

# 6. Detach
Enum.each(events, fn ev -> :telemetry.detach({:hl_prof, ev}) end)

# 7. eprof — combined across /home + /labs only
# IMPORTANT: profile ALL processes (not just self()) so we catch LiveView
# child processes, async tasks, and GenServer.call bottlenecks.
suspect_routes = ["/home", "/labs"]
IO.puts("\n--- Phase 2: eprof (5 dispatches per suspect route, 10 total — ALL processes) ---")

:eprof.start()
:eprof.start_profiling(Process.list())

for route <- suspect_routes do
  for _ <- 1..5 do
    Phoenix.ConnTest.build_conn()
    |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticWeb.Endpoint)
    |> Phoenix.ConnTest.dispatch(PrismaticWeb.Endpoint, :get, route)
  end
end

:eprof.stop_profiling()

eprof_path = "/tmp/eprof_home.txt"
:eprof.log(String.to_charlist(eprof_path))
:eprof.analyze(:total)
:eprof.stop()

# 8. Top 30
content =
  case File.read(eprof_path) do
    {:ok, c} -> c
    _ -> "(eprof log empty)"
  end

lines = String.split(content, "\n")

func_lines =
  lines
  |> Enum.filter(fn line ->
    String.match?(line, ~r/^[A-Za-z_][\w'\.]*:[\w'_!?]+\/\d+\s+\d+\s+[\d.]+\s+\d+\s+\[/)
  end)

parsed =
  func_lines
  |> Enum.map(fn line ->
    case Regex.run(~r/^(\S+:\S+)\s+(\d+)\s+([\d.]+)\s+(\d+)\s+\[/, line) do
      [_, fun, calls, pct, time] ->
        pct_f =
          case Float.parse(pct) do
            {f, _} -> f
            _ -> 0.0
          end

        {pct_f, String.to_integer(calls), String.to_integer(time), fun, line}

      _ ->
        nil
    end
  end)
  |> Enum.reject(&is_nil/1)
  |> Enum.sort_by(fn {pct, _, _, _, _} -> -pct end)
  |> Enum.take(30)

IO.puts("\n--- Phase 3: eprof top 30 by %time (across /home+/labs) ---")
IO.puts("(full log: #{eprof_path})\n")

IO.puts(
  String.pad_trailing("function", 72) <>
    "  " <>
    String.pad_leading("calls", 8) <>
    "  " <> String.pad_leading("%time", 6) <> "  " <> String.pad_leading("us", 10)
)

IO.puts(String.duplicate("-", 104))

Enum.each(parsed, fn {pct, calls, time, fun, _line} ->
  fun_short = if String.length(fun) > 70, do: String.slice(fun, 0, 67) <> "...", else: fun

  IO.puts(
    String.pad_trailing(fun_short, 72) <>
      "  " <>
      String.pad_leading("#{calls}", 8) <>
      "  " <>
      String.pad_leading("#{pct}", 6) <>
      "  " <> String.pad_leading("#{time}", 10)
  )
end)

# 9. Summary
IO.puts("\n=== Summary ===\n")
IO.puts("Route latency (10-run mean / p95):")

Enum.each(per_route_results, fn {route, m} ->
  IO.puts(
    "  #{String.pad_trailing(route, 22)} mean=#{:erlang.float_to_binary(m.mean, decimals: 2)}ms  p95=#{:erlang.float_to_binary(m.p95, decimals: 2)}ms  status=#{inspect(m.status)}"
  )
end)

IO.puts("\nLiveView mount vs Endpoint duration per request (avg of 10):")

Enum.each(per_route_results, fn {route, m} ->
  IO.puts(
    "  #{String.pad_trailing(route, 22)} mount_callback=#{:erlang.float_to_binary(m.mount_ms_per_req, decimals: 2)}ms  endpoint_total=#{:erlang.float_to_binary(m.endpoint_ms_per_req, decimals: 2)}ms  ecto=#{m.ecto_count_per_req} queries (#{:erlang.float_to_binary(m.ecto_ms_per_req, decimals: 2)}ms)"
  )
end)

IO.puts("\nMemory delta per request (avg KB allocated during dispatch):")

Enum.each(per_route_results, fn {route, m} ->
  IO.puts("  #{String.pad_trailing(route, 22)} #{m.mem_avg_kb} KB")
end)

# 10. Phase 4: explicit timing of suspect functions called from main_navbar +
# layouts. These run on EVERY dead-view render of /home and /labs.
IO.puts("\n--- Phase 4: hot-function micro-bench (1000 iterations each) ---\n")

bench = fn label, fun ->
  # warm-up
  for _ <- 1..50, do: fun.()

  {us, _} =
    :timer.tc(fn ->
      for _ <- 1..1000, do: fun.()
    end)

  per_call_us = us / 1000
  IO.puts("  #{String.pad_trailing(label, 56)} #{:erlang.float_to_binary(per_call_us, decimals: 3)} us/call (1000 iters in #{us} us)")
end

# Endpoint.url() is called multiple times per render in landing.html.heex
bench.("PrismaticWeb.Endpoint.url/0", fn -> PrismaticWeb.Endpoint.url() end)

# SocialMeta.for_route — called by SocialMetaHook on every handle_params
bench.("PrismaticWeb.SocialMeta.for_route(\"/home\")", fn ->
  PrismaticWeb.SocialMeta.for_route("/home")
end)

bench.("PrismaticWeb.SocialMeta.for_route(\"/labs\")", fn ->
  PrismaticWeb.SocialMeta.for_route("/labs")
end)

# Version.to_display - called by main_navbar
bench.("Prismatic.Version.to_display/0", fn -> Prismatic.Version.to_display() end)

# Blackboard calls inside mcp_status_indicator — these are GenServer.call
bench.("Prismatic.MCP.Blackboard.frame_stats(\"agents\")", fn ->
  try do
    Prismatic.MCP.Blackboard.frame_stats("agents")
  rescue
    _ -> :error
  catch
    :exit, _ -> :exit
  end
end)

bench.("Prismatic.MCP.Blackboard.query(coordination, alert)", fn ->
  try do
    Prismatic.MCP.Blackboard.query("coordination", filter: %{"type" => "alert"}, limit: 100)
  rescue
    _ -> :error
  catch
    :exit, _ -> :exit
  end
end)

# JSON-LD encoding per render
bench.("Jason.encode!(%{...10 keys...})", fn ->
  Jason.encode!(%{
    "@context" => "https://schema.org",
    "@type" => "SoftwareApplication",
    "name" => "Prismatic",
    "applicationCategory" => "SecurityApplication",
    "description" => "Decision infrastructure under uncertainty",
    "operatingSystem" => "Web",
    "offers" => %{"@type" => "Offer", "category" => "Enterprise"}
  })
end)

# Single full HEEx render of HomeLive (just the rendered template, not via Phoenix dispatch)
{us_one, _} =
  :timer.tc(fn ->
    assigns = %{
      flash: %{},
      page_title: "Home",
      stats: %{ai_agents: 434, slash_commands: 210, umbrella_apps: 90, elixir_files: 6652}
    }

    PrismaticWeb.HomeLive.render(assigns) |> Phoenix.HTML.Safe.to_iodata()
  end)

IO.puts("  #{String.pad_trailing("PrismaticWeb.HomeLive.render/1 → iodata (1 iter)", 56)} #{us_one} us")

IO.puts("\n=== Done ===")
