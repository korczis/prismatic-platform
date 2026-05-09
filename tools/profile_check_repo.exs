# Isolated measurement of Phoenix.Ecto.CheckRepoStatus cost.
# Run via:  MIX_ENV=dev mix run tools/profile_check_repo.exs

Application.ensure_all_started(:prismatic_web)

# Build a conn similar to the request pipeline
make_conn = fn ->
  %Plug.Conn{adapter: {Plug.Adapters.Test.Conn, %{}},
             host: "localhost", method: "GET",
             owner: self(), path_info: ["api", "v1", "health"],
             port: 4000, remote_ip: {127, 0, 0, 1},
             req_headers: [], request_path: "/api/v1/health",
             scheme: :http}
end

opts = Phoenix.Ecto.CheckRepoStatus.init(otp_app: :prismatic_web)

# Warmup
for _ <- 1..3, do: Phoenix.Ecto.CheckRepoStatus.call(make_conn.(), opts)

# 10 measurements
samples =
  for _ <- 1..10 do
    {us, _} = :timer.tc(fn -> Phoenix.Ecto.CheckRepoStatus.call(make_conn.(), opts) end)
    us
  end

sorted = Enum.sort(samples)
n = length(sorted)
p50 = Enum.at(sorted, div(n, 2))
p95 = Enum.at(sorted, max(0, trunc(n * 0.95) - 1))
mean = Enum.sum(samples) / n

IO.puts("\n=== Phoenix.Ecto.CheckRepoStatus.call/2 isolated ===")
IO.puts("N=10 samples (microseconds):")
IO.puts("  values: #{inspect(samples)}")
IO.puts("  min=#{Enum.min(samples)} p50=#{p50} p95=#{p95} max=#{Enum.max(samples)} mean=#{round(mean)}")
IO.puts("  ms: min=#{Enum.min(samples) / 1000}  p50=#{p50 / 1000}  p95=#{p95 / 1000}  max=#{Enum.max(samples) / 1000}  mean=#{Float.round(mean / 1000, 2)}")

# Now measure what happens if we GUARD it (skip in test/profile mode)
guarded =
  for _ <- 1..10 do
    {us, _} = :timer.tc(fn -> make_conn.() end)
    us
  end

IO.puts("\nNo-op control (build conn only): mean=#{Float.round(Enum.sum(guarded)/length(guarded), 1)}us")

# Measure migrations_path computation alone (single repo)
import Ecto.Migrator, only: [migrations_path: 1]
{ms_us, _} = :timer.tc(fn ->
  for _ <- 1..10 do
    Ecto.Migrator.migrations_path(Prismatic.Repo)
  end
end)
IO.puts("migrations_path/1 x10: total=#{ms_us}us  per-call=#{div(ms_us, 10)}us")

# Measure Path.wildcard alone
mig_dir = Ecto.Migrator.migrations_path(Prismatic.Repo)
{wc_us, list} = :timer.tc(fn ->
  Path.join([mig_dir, "**", "*.{ex,exs}"]) |> Path.wildcard()
end)
IO.puts("Path.wildcard #{mig_dir}: #{wc_us}us  found=#{length(list)} files")

# Measure 10 wildcards
{wc10_us, _} = :timer.tc(fn ->
  for _ <- 1..10 do
    Path.join([mig_dir, "**", "*.{ex,exs}"]) |> Path.wildcard()
  end
end)
IO.puts("Path.wildcard x10: total=#{wc10_us}us  per-call=#{div(wc10_us, 10)}us  per-call-ms=#{Float.round(wc10_us / 10000, 2)}")

IO.puts("\n=== Done ===")
