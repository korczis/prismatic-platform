#!/usr/bin/env elixir

# Navigation Crash Diagnostic Script
# Run with: mix run scripts/diagnose_nav_crash.exs

IO.puts """
🏹 ARCHER SUPREME - Navigation Crash Diagnostics
==================================================
"""

# Check 1: Database connectivity
IO.puts "\n[CHECK 1] Database Connectivity"
IO.puts "================================"

try do
  case PrismaticWeb.Repo.query("SELECT 1", []) do
    {:ok, _} ->
      IO.puts "✅ Database connection: OK"
    {:error, error} ->
      IO.puts "❌ Database connection: FAILED"
      IO.puts "   Error: #{inspect(error)}"
  end
rescue
  e ->
    IO.puts "❌ Database connection: ERROR"
    IO.puts "   #{inspect(e)}"
end

# Check 2: Required tables exist
IO.puts "\n[CHECK 2] Required Tables"
IO.puts "========================="

required_tables = [
  "investigations",
  "osint_reports",
  "due_diligence_investigations"
]

Enum.each(required_tables, fn table ->
  try do
    query = """
    SELECT EXISTS (
      SELECT FROM information_schema.tables
      WHERE table_schema = 'public'
      AND table_name = $1
    )
    """

    case PrismaticWeb.Repo.query(query, [table]) do
      {:ok, %{rows: [[true]]}} ->
        IO.puts "✅ Table '#{table}': EXISTS"
      {:ok, %{rows: [[false]]}} ->
        IO.puts "❌ Table '#{table}': MISSING"
      {:error, error} ->
        IO.puts "❌ Table '#{table}': CHECK FAILED"
        IO.puts "   Error: #{inspect(error)}"
    end
  rescue
    e ->
      IO.puts "❌ Table '#{table}': ERROR"
      IO.puts "   #{inspect(e)}"
  end
end)

# Check 3: Context modules loadable
IO.puts "\n[CHECK 3] Context Modules"
IO.puts "========================="

contexts = [
  PrismaticWeb.Contexts.Investigations,
  PrismaticWeb.Contexts.Osint,
  PrismaticWeb.Contexts.OsintPersistent
]

Enum.each(contexts, fn context ->
  try do
    Code.ensure_loaded(context)
    IO.puts "✅ #{inspect(context)}: LOADED"
  rescue
    e ->
      IO.puts "❌ #{inspect(context)}: FAILED TO LOAD"
      IO.puts "   #{inspect(e)}"
  end
end)

# Check 4: LiveView modules loadable
IO.puts "\n[CHECK 4] LiveView Modules"
IO.puts "=========================="

liveviews = [
  PrismaticWeb.InvestigationsDashboardLive,
  PrismaticWeb.DueDiligenceLive,
  PrismaticWeb.OsintLive,
  PrismaticWeb.OsintAnalyzeLive,
  PrismaticWeb.OsintGraphLive,
  PrismaticWeb.EuOsintProvidersLive
]

Enum.each(liveviews, fn liveview ->
  try do
    Code.ensure_loaded(liveview)
    IO.puts "✅ #{inspect(liveview)}: LOADED"
  rescue
    e ->
      IO.puts "❌ #{inspect(liveview)}: FAILED TO LOAD"
      IO.puts "   #{inspect(e)}"
  end
end)

# Check 5: Test mount functions
IO.puts "\n[CHECK 5] Mount Function Tests"
IO.puts "=============================="

test_mounts = [
  {PrismaticWeb.InvestigationsDashboardLive, "/investigations"},
  {PrismaticWeb.OsintLive, "/osint"}
]

Enum.each(test_mounts, fn {module, route} ->
  try do
    # Create a minimal socket structure
    socket = %Phoenix.LiveView.Socket{
      assigns: %{},
      endpoint: PrismaticWeb.Endpoint
    }

    case module.mount(%{}, %{}, socket) do
      {:ok, _} ->
        IO.puts "✅ #{inspect(module)}.mount: OK"
      {:error, error} ->
        IO.puts "❌ #{inspect(module)}.mount: FAILED"
        IO.puts "   Error: #{inspect(error)}"
      other ->
        IO.puts "⚠️  #{inspect(module)}.mount: UNEXPECTED"
        IO.puts "   Result: #{inspect(other)}"
    end
  rescue
    e ->
      IO.puts "❌ #{inspect(module)}.mount: CRASHED"
      IO.puts "   #{inspect(e)}"
      IO.puts "   #{Exception.format_stacktrace(__STACKTRACE__)}"
  end
end)

# Check 6: Routes registered
IO.puts "\n[CHECK 6] Route Registration"
IO.puts "==========================="

routes = [
  "/investigations",
  "/hub/dd",
  "/osint",
  "/osint/analyze",
  "/osint/graph",
  "/osint/eu/providers"
]

Enum.each(routes, fn route ->
  try do
    case Phoenix.Router.route_info(PrismaticWeb.Router, "GET", route, nil) do
      %{plug: plug} ->
        IO.puts "✅ Route '#{route}': #{inspect(plug)}"
      _ ->
        IO.puts "❌ Route '#{route}': NOT FOUND"
    end
  rescue
    e ->
      IO.puts "❌ Route '#{route}': ERROR"
      IO.puts "   #{inspect(e)}"
  end
end)

# Summary
IO.puts """

==================================================
DIAGNOSTIC COMPLETE

Next Steps:
-----------
1. If database connection failed:
   → Check PostgreSQL is running
   → Verify config/dev.exs database settings

2. If tables are missing:
   → Run: mix ecto.migrate

3. If modules failed to load:
   → Run: mix compile --force

4. If mount functions crashed:
   → Check the error details above
   → Review the specific module's mount/3 function

5. Run the fix script:
   → ./scripts/fix_intelligence_nav.sh

For detailed fixes, see: INTELLIGENCE_NAV_FIX.md
==================================================
"""
