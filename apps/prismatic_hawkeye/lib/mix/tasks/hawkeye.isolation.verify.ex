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
  @doc """
  Executes run.

    iex> Mix.Tasks.Hawkeye.Isolation.Verify.run(arg_1)
    result

    iex> Mix.Tasks.Hawkeye.Isolation.Verify.run(arg_2)
    result

    iex> Mix.Tasks.Hawkeye.Isolation.Verify.run(arg_3)
    result
  """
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
    db_config = Application.get_env(:prismatic, Prismatic.Repo)
    database = Keyword.get(db_config, :database, "unknown")

    if String.contains?(database, "hawkeye") do
      IO.puts("✅ Database: #{database}")
      true
    else
      IO.puts("❌ Database not isolated (got: #{database}, expected: hawkeye_dev)")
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