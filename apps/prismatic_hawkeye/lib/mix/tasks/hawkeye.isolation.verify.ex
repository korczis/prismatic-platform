defmodule Mix.Tasks.Hawkeye.Isolation.Verify do
  @moduledoc """
  Verifies Hawkeye is running in complete isolation from legacy systems.

  Usage:
    mix hawkeye.isolation.verify

  Checks:
    - Port configuration (must be 4001)
    - No port 4000 references in config
    - Database isolation (hawkeye_dev)
    - No legacy redirect routes active
  """
  @shortdoc "Verify Hawkeye isolation from legacy systems"

  use Mix.Task

  @impl Mix.Task
  @spec run(list()) :: term()
  def run(_args) do
    Mix.Task.run("app.start")

    IO.puts("\n🔍 HAWKEYE ISOLATION VERIFICATION")
    IO.puts("=" |> String.duplicate(50))

    results = [
      check_port_configuration(),
      check_no_legacy_references(),
      check_database_isolation(),
      check_mode_configuration()
    ]

    IO.puts("=" |> String.duplicate(50))

    if Enum.all?(results, & &1) do
      IO.puts("✅ Isolation: COMPLETE")
      IO.puts("Hawkeye is running in greenfield mode on port 4001")
    else
      IO.puts("❌ Isolation: INCOMPLETE")
      IO.puts("Fix the issues above before running Hawkeye")
      exit({:shutdown, 1})
    end
  end

  defp check_port_configuration do
    port = System.get_env("PORT", "4000")

    if port == "4001" do
      IO.puts("✅ Port 4001 configuration correct")
      true
    else
      IO.puts("❌ Port configuration incorrect (got: #{port}, expected: 4001)")
      IO.puts("   Set PORT=4001 when starting the server")
      false
    end
  end

  defp check_no_legacy_references do
    # Check for any hardcoded port 4000 references in runtime config
    config_port = Application.get_env(:prismatic_web, PrismaticWeb.Endpoint)[:http][:port]

    case config_port do
      4000 ->
        IO.puts("❌ Legacy port 4000 found in config")
        IO.puts("   Ensure PORT=4001 is set")
        false
      _ ->
        IO.puts("✅ No port 4000 references in config")
        true
    end
  end

  defp check_database_isolation do
    # Check HAWKEYE_DATABASE_URL first (CI sets this explicitly)
    hawkeye_url = System.get_env("HAWKEYE_DATABASE_URL") || System.get_env("DATABASE_URL") || ""

    database_name =
      if String.contains?(hawkeye_url, "/") do
        hawkeye_url |> String.split("/") |> List.last() |> String.split("?") |> hd()
      else
        # Fallback to Application env
        db_config = Application.get_env(:prismatic, Prismatic.Repo) || []
        Keyword.get(db_config, :database, "unknown")
      end

    if String.contains?(database_name, "hawkeye") do
      IO.puts("✅ Database: #{database_name}")
      true
    else
      IO.puts("❌ Database not isolated (got: #{database_name}, expected: hawkeye_dev)")
      IO.puts("   Ensure database is set to hawkeye_dev")
      false
    end
  end

  defp check_mode_configuration do
    mode = System.get_env("PRISMATIC_MODE", "standard")

    if mode == "hawkeye" do
      IO.puts("✅ PRISMATIC_MODE=hawkeye active")
      true
    else
      IO.puts("❌ PRISMATIC_MODE not set to hawkeye (got: #{mode})")
      IO.puts("   Set PRISMATIC_MODE=hawkeye when starting")
      false
    end
  end
end
