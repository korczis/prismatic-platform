# Focused timing of command_palette.nav_items() and a few suspected hot
# helpers, vs. dispatching one /hub/dd request.
#
# Run via: MIX_ENV=dev DISABLE_DEV_RELOADERS=1 mix run tools/profile_dd_focus.exs

Application.ensure_all_started(:prismatic_web)
alias PrismaticWeb.Components.CommandPalette

IO.puts("\n=== Focused DD micro-bench ===\n")

# 1. Time CommandPalette internals
nav_items_time = fn ->
  {us, _} = :timer.tc(fn -> apply(CommandPalette, :__info__, [:functions]) end)
  us
end

# Call private nav_items via the only public function global_command_palette/1
# (which calls nav_items internally). We can't call defp directly, so simulate
# what the caller sees by rendering the assigns once.
warm = fn ->
  try do
    assigns = %{__changed__: nil, id: "global-command-palette"}
    CommandPalette.global_command_palette(assigns)
  rescue
    _ -> :ok
  end
end

# Warmup
for _ <- 1..3, do: warm.()

# Measured: 20 calls
samples =
  for _ <- 1..20 do
    {us, _} =
      :timer.tc(fn ->
        assigns = %{__changed__: nil, id: "global-command-palette"}

        try do
          CommandPalette.global_command_palette(assigns)
        rescue
          _ -> nil
        end
      end)

    us
  end

sorted = Enum.sort(samples)
n = length(sorted)
p50 = Enum.at(sorted, div(n, 2))
p95 = Enum.at(sorted, max(0, trunc(0.95 * n) - 1))
mean = Enum.sum(samples) / n

IO.puts(
  "global_command_palette/1 (20 calls): mean=#{Float.round(mean / 1000, 2)}ms p50=#{Float.round(p50 / 1000, 2)}ms p95=#{Float.round(p95 / 1000, 2)}ms"
)

# 2. Same for AgentRegistry.list_agents/0 + GlossaryContext.list_glossary_terms/0
ar_samples =
  for _ <- 1..20 do
    {us, _} =
      :timer.tc(fn ->
        try do
          PrismaticWeb.Contexts.AgentRegistry.list_agents()
        rescue
          _ -> []
        end
      end)

    us
  end

ar_mean = Enum.sum(ar_samples) / length(ar_samples)
ar_max = Enum.max(ar_samples)

IO.puts(
  "AgentRegistry.list_agents/0 (20 calls): mean=#{Float.round(ar_mean / 1000, 2)}ms max=#{Float.round(ar_max / 1000, 2)}ms"
)

gx_samples =
  for _ <- 1..20 do
    {us, _} =
      :timer.tc(fn ->
        try do
          PrismaticWeb.Contexts.GlossaryContext.list_glossary_terms()
        rescue
          _ -> []
        end
      end)

    us
  end

gx_mean = Enum.sum(gx_samples) / length(gx_samples)
gx_max = Enum.max(gx_samples)

IO.puts(
  "GlossaryContext.list_glossary_terms/0 (20 calls): mean=#{Float.round(gx_mean / 1000, 2)}ms max=#{Float.round(gx_max / 1000, 2)}ms"
)

# 3. Same for Jason.encode! of a 150-item nav_items list (approximates the
#    HTML attribute encoding cost in command_palette).
fake_items =
  for i <- 1..150 do
    %{
      label: "Item ##{i} with some longer label and description text",
      path: "/hub/dd/some/long/path/here/#{i}",
      section: "Navigate",
      icon: "🔍"
    }
  end

je_samples =
  for _ <- 1..20 do
    {us, _} = :timer.tc(fn -> Jason.encode!(fake_items) end)
    us
  end

je_mean = Enum.sum(je_samples) / length(je_samples)

IO.puts(
  "Jason.encode!(150 nav items): mean=#{Float.round(je_mean / 1000, 2)}ms"
)

# 4. For comparison: full /hub/dd dispatch
dispatch_samples =
  for _ <- 1..10 do
    {us, _} =
      :timer.tc(fn ->
        Phoenix.ConnTest.build_conn()
        |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticWeb.Endpoint)
        |> Phoenix.ConnTest.dispatch(PrismaticWeb.Endpoint, :get, "/hub/dd")
      end)

    us
  end

d_mean = Enum.sum(dispatch_samples) / length(dispatch_samples)
d_p95 = Enum.at(Enum.sort(dispatch_samples), max(0, trunc(0.95 * 10) - 1))

IO.puts(
  "/hub/dd dispatch (10 calls): mean=#{Float.round(d_mean / 1000, 2)}ms p95=#{Float.round(d_p95 / 1000, 2)}ms"
)

# 5. Memoize check: does AgentRegistry.list_agents/0 return identical refs across calls?
[a1, a2] =
  for _ <- 1..2 do
    PrismaticWeb.Contexts.AgentRegistry.list_agents()
  end

IO.puts(
  "AgentRegistry.list_agents/0 returns #{length(a1)} agents; identical between calls: #{a1 == a2}"
)
