# Per-plug isolated cost measurement
# Run via:  MIX_ENV=dev mix run tools/profile_plugs.exs

Application.ensure_all_started(:prismatic_web)

make_conn = fn ->
  %Plug.Conn{adapter: {Plug.Adapters.Test.Conn, %{}},
             host: "localhost", method: "GET",
             owner: self(), path_info: ["api", "v1", "health"],
             port: 4000, remote_ip: {127, 0, 0, 1},
             req_headers: [], request_path: "/api/v1/health",
             scheme: :http,
             private: %{phoenix_endpoint: PrismaticWeb.Endpoint}}
end

# Warmup
for _ <- 1..3, do: make_conn.()

bench = fn name, fun ->
  for _ <- 1..3, do: fun.()
  samples = for _ <- 1..10, do: elem(:timer.tc(fun), 0)
  sorted = Enum.sort(samples)
  p50 = Enum.at(sorted, 5)
  p95 = Enum.at(sorted, 9)
  mean = round(Enum.sum(samples) / 10)
  IO.puts(
    "#{String.pad_trailing(name, 50)} min=#{Enum.min(samples) |> div(1000)}ms  p50=#{div(p50, 1000)}ms  p95=#{div(p95, 1000)}ms  max=#{Enum.max(samples) |> div(1000)}ms  mean=#{div(mean, 1000)}ms"
  )
  samples
end

IO.puts("\n=== Per-plug isolated timings (warm, 10 samples) ===\n")

# 1. CodeReloader (via Phoenix.CodeReloader.Server.reload!/2)
bench.("Phoenix.CodeReloader.reload! (full)", fn ->
  Phoenix.CodeReloader.reload!(PrismaticWeb.Endpoint, [])
end)

# 2. CheckRepoStatus
opts2 = Phoenix.Ecto.CheckRepoStatus.init(otp_app: :prismatic_web)
bench.("Phoenix.Ecto.CheckRepoStatus.call", fn ->
  Phoenix.Ecto.CheckRepoStatus.call(make_conn.(), opts2)
end)

# 3. Plug.Static (no real assets request, but trivial)
opts3 = Plug.Static.init(at: "/", from: :prismatic_web, only: ~w(assets fonts images favicon.ico robots.txt))
bench.("Plug.Static.call (miss)", fn -> Plug.Static.call(make_conn.(), opts3) end)

# 4. Phoenix.LiveReloader (if loaded)
if Code.ensure_loaded?(Phoenix.LiveReloader) do
  opts4 = Phoenix.LiveReloader.init([])
  bench.("Phoenix.LiveReloader.call", fn ->
    Phoenix.LiveReloader.call(make_conn.(), opts4)
  end)
end

# 5. Plug.Telemetry
opts5 = Plug.Telemetry.init(event_prefix: [:phoenix, :endpoint])
bench.("Plug.Telemetry.call", fn -> Plug.Telemetry.call(make_conn.(), opts5) end)

# 6. PrismaticWeb.Plugs.PerformanceMonitor
if Code.ensure_loaded?(PrismaticWeb.Plugs.PerformanceMonitor) do
  opts6 = PrismaticWeb.Plugs.PerformanceMonitor.init([])
  bench.("PrismaticWeb.Plugs.PerformanceMonitor.call", fn ->
    PrismaticWeb.Plugs.PerformanceMonitor.call(make_conn.(), opts6)
  end)
end

# 7. CSPNonce
if Code.ensure_loaded?(PrismaticWeb.Plugs.CSPNonce) do
  opts7 = PrismaticWeb.Plugs.CSPNonce.init([])
  bench.("PrismaticWeb.Plugs.CSPNonce.call", fn ->
    PrismaticWeb.Plugs.CSPNonce.call(make_conn.(), opts7)
  end)
end

# 8. SecurityHeaders
if Code.ensure_loaded?(PrismaticWeb.Plugs.SecurityHeaders) do
  opts8 = PrismaticWeb.Plugs.SecurityHeaders.init([])
  bench.("PrismaticWeb.Plugs.SecurityHeaders.call", fn ->
    PrismaticWeb.Plugs.SecurityHeaders.call(make_conn.(), opts8)
  end)
end

# 9. ExDocStatic
if Code.ensure_loaded?(PrismaticWeb.Plugs.ExDocStatic) do
  opts9 = PrismaticWeb.Plugs.ExDocStatic.init([])
  bench.("PrismaticWeb.Plugs.ExDocStatic.call", fn ->
    PrismaticWeb.Plugs.ExDocStatic.call(make_conn.(), opts9)
  end)
end

# 10. RateLimiter
if Code.ensure_loaded?(PrismaticWeb.Plugs.RateLimiter) do
  opts10 = PrismaticWeb.Plugs.RateLimiter.init([])
  bench.("PrismaticWeb.Plugs.RateLimiter.call", fn ->
    PrismaticWeb.Plugs.RateLimiter.call(make_conn.(), opts10)
  end)
end

IO.puts("\n=== Done ===")
