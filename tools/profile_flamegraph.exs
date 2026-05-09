# Run via:
#   MIX_ENV=dev mix run tools/profile_flamegraph.exs [route]
#
# Default route: /api/v1/health
#
# Captures eflame stack samples for ONE cold dispatch + warm dispatches and
# converts them to SVG using deps/eflame/flamegraph.pl (already vendored).
#
# Outputs to docs/performance/flamegraphs/:
#   - <route>_cold_stacks.out          — raw stack samples (cold/first dispatch)
#   - <route>_cold.svg                  — flamegraph SVG for cold dispatch
#   - <route>_warm_stacks.out          — raw stack samples (warm dispatch, post-warmup)
#   - <route>_warm.svg                  — flamegraph SVG for warm dispatch
#   - reload_only_stacks.out           — direct trace of Phoenix.CodeReloader.reload!
#   - reload_only.svg                   — flamegraph of code-reload work alone
#
# Uses :eflame (already in mix.lock as transitive dev/test dep). NO new deps.

route =
  case System.argv() do
    [] -> "/api/v1/health"
    [r | _] -> r
  end

route_slug =
  route
  |> String.replace(~r/[^a-zA-Z0-9]+/, "_")
  |> String.trim_leading("_")
  |> String.trim_trailing("_")
  |> case do
    "" -> "root"
    s -> s
  end

out_dir = Path.expand("../docs/performance/flamegraphs", __DIR__)
File.mkdir_p!(out_dir)

flamegraph_pl = Path.expand("../deps/eflame/flamegraph.pl", __DIR__)

unless File.exists?(flamegraph_pl) do
  raise "Cannot find #{flamegraph_pl} — eflame dep not vendored?"
end

IO.puts("\n=== eflame flamegraph profile: #{route} (env=#{Mix.env()}) ===")
IO.puts("Output dir: #{out_dir}")
IO.puts("flamegraph.pl: #{flamegraph_pl}\n")

Application.ensure_all_started(:prismatic_web)
Application.ensure_all_started(:phoenix)
Code.ensure_loaded?(PrismaticWeb.Endpoint) or raise "PrismaticWeb.Endpoint missing"
Code.ensure_loaded?(:eflame) or raise "eflame module not available"

# --- helper: dispatch one request ---
dispatch = fn ->
  try do
    Phoenix.ConnTest.build_conn()
    |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticWeb.Endpoint)
    |> Phoenix.ConnTest.dispatch(PrismaticWeb.Endpoint, :get, route)
  rescue
    e -> {:error, Exception.message(e)}
  end
end

# --- helper: shell out to flamegraph.pl ---
# eflame writes one line per stack sample (raw, with leading <pid>;...).
# flamegraph.pl wants `STACK COUNT` lines, so we collate via sort | uniq -c | awk.
# We also strip the leading "<0.NN.0>;" pid prefix for cleaner roots.
to_svg = fn stacks_path, svg_path, title ->
  pipeline =
    "sed -E 's/^<[0-9.]+>;//' #{stacks_path}" <>
      " | sort | uniq -c | awk '{c=$1; $1=\"\"; sub(/^ /, \"\"); print $0, \" \", c}'" <>
      " | #{flamegraph_pl} --title=#{inspect(title)} --width=1600" <>
      " > #{svg_path}"

  {out, status} = System.cmd("sh", ["-c", pipeline], stderr_to_stdout: true)

  if status == 0 and File.exists?(svg_path) and File.stat!(svg_path).size > 0 do
    size = File.stat!(svg_path).size
    IO.puts("  ✓ wrote #{Path.relative_to_cwd(svg_path)} (#{size} bytes)")
    :ok
  else
    IO.puts("  ✗ flamegraph.pl failed (status=#{status}): #{out}")
    :error
  end
end

# ============================================================
# Phase 1 — COLD dispatch (very first request, includes compile cache miss)
# ============================================================
IO.puts("--- Phase 1: COLD dispatch trace ---")

cold_stacks_path = Path.join(out_dir, "#{route_slug}_cold_stacks.out")
cold_svg_path = Path.join(out_dir, "#{route_slug}_cold.svg")

# eflame:apply(normal_with_children, "stacks.out", Module, Fun, Args)
{cold_us, _} =
  :timer.tc(fn ->
    :eflame.apply(:normal_with_children, String.to_charlist(cold_stacks_path), Kernel, :apply, [
      dispatch,
      []
    ])
  end)

cold_lines =
  case File.read(cold_stacks_path) do
    {:ok, c} -> length(String.split(c, "\n", trim: true))
    _ -> 0
  end

IO.puts(
  "  COLD dispatched in #{Float.round(cold_us / 1000, 2)} ms  ->  #{cold_lines} stack samples"
)

to_svg.(cold_stacks_path, cold_svg_path, "#{route} (COLD dispatch — eflame)")

# ============================================================
# Phase 2 — WARMUP (no tracing, just warm the caches)
# ============================================================
IO.puts("\n--- Phase 2: warmup (5 dispatches, no tracing) ---")
for _ <- 1..5, do: dispatch.()

# ============================================================
# Phase 3 — WARM dispatch (single warm trace)
# ============================================================
IO.puts("\n--- Phase 3: WARM dispatch trace ---")

warm_stacks_path = Path.join(out_dir, "#{route_slug}_warm_stacks.out")
warm_svg_path = Path.join(out_dir, "#{route_slug}_warm.svg")

{warm_us, _} =
  :timer.tc(fn ->
    :eflame.apply(:normal_with_children, String.to_charlist(warm_stacks_path), Kernel, :apply, [
      dispatch,
      []
    ])
  end)

warm_lines =
  case File.read(warm_stacks_path) do
    {:ok, c} -> length(String.split(c, "\n", trim: true))
    _ -> 0
  end

IO.puts(
  "  WARM dispatched in #{Float.round(warm_us / 1000, 2)} ms  ->  #{warm_lines} stack samples"
)

to_svg.(warm_stacks_path, warm_svg_path, "#{route} (WARM dispatch — eflame)")

# ============================================================
# Phase 4 — Reload-only flamegraph (the dominant cost in dev)
# ============================================================
IO.puts("\n--- Phase 4: Phoenix.CodeReloader.reload! direct trace ---")

reload_stacks_path = Path.join(out_dir, "reload_only_stacks.out")
reload_svg_path = Path.join(out_dir, "reload_only.svg")

reload_fn = fn ->
  try do
    if function_exported?(Phoenix.CodeReloader, :reload!, 2) do
      Phoenix.CodeReloader.reload!(PrismaticWeb.Endpoint, [])
    else
      apply(Phoenix.CodeReloader, :reload!, [PrismaticWeb.Endpoint])
    end
  rescue
    e -> {:error, Exception.message(e)}
  end
end

{reload_us, _} =
  :timer.tc(fn ->
    :eflame.apply(
      :normal_with_children,
      String.to_charlist(reload_stacks_path),
      Kernel,
      :apply,
      [reload_fn, []]
    )
  end)

reload_lines =
  case File.read(reload_stacks_path) do
    {:ok, c} -> length(String.split(c, "\n", trim: true))
    _ -> 0
  end

IO.puts(
  "  CodeReloader.reload! ran in #{Float.round(reload_us / 1000, 2)} ms  ->  #{reload_lines} stack samples"
)

to_svg.(reload_stacks_path, reload_svg_path, "Phoenix.CodeReloader.reload! (eflame)")

# ============================================================
# Summary
# ============================================================
IO.puts("\n=== Summary ===")
IO.puts("  cold dispatch:   #{Float.round(cold_us / 1000, 2)} ms  -> #{Path.basename(cold_svg_path)}")
IO.puts("  warm dispatch:   #{Float.round(warm_us / 1000, 2)} ms  -> #{Path.basename(warm_svg_path)}")
IO.puts("  reload! direct:  #{Float.round(reload_us / 1000, 2)} ms  -> #{Path.basename(reload_svg_path)}")
IO.puts("\nOpen the SVGs in a browser:")

for f <- [cold_svg_path, warm_svg_path, reload_svg_path] do
  IO.puts("  open #{Path.relative_to_cwd(f)}")
end

IO.puts("")
