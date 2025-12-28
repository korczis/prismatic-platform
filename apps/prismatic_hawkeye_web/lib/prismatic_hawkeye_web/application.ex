defmodule PrismaticHawkeyeWeb.Application do
  @moduledoc false

  use Application
  require Logger

  @impl true
  def start(_type, _args) do
    # Check if we should start the endpoint
    prismatic_mode = System.get_env("PRISMATIC_MODE", "full")
    start_endpoint? = prismatic_mode == "hawkeye"

    if start_endpoint? do
      port = System.get_env("PORT", "4001") |> String.to_integer()
      Logger.info("[hawkeye-web] endpoint started port=#{port}")

      # DB sanity guard: Prevent database drift by verifying DB identity
      if System.get_env("MIX_ENV", "dev") == "dev" do
        verify_database_identity()
      end
    else
      Logger.info("[PrismaticHawkeyeWeb] Starting Hawkeye Web application (placeholder mode)")
    end

    # Build children list conditionally
    children = if start_endpoint? do
      [
        # Start the endpoint when in hawkeye mode
        PrismaticHawkeyeWeb.Endpoint
      ]
    else
      [
        # No endpoint in placeholder mode
      ]
    end

    opts = [strategy: :one_for_one, name: PrismaticHawkeyeWeb.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Verifies that the Hawkeye database identity matches expectations.
  # This is a critical safety measure to prevent "Invalid email or password"
  # errors caused by database drift between Hawkeye and main Prismatic databases.
  # Only runs in development mode when PRISMATIC_MODE=hawkeye.
  defp verify_database_identity do
    case PrismaticHawkeye.Repo.verify_database_identity() do
      {:ok, db_name} ->
        Logger.info("[hawkeye] current_database=#{db_name}")

        if db_name != "hawkeye_dev" do
          error_message = """
          CRITICAL DB DRIFT DETECTED!

          Expected: hawkeye_dev
          Actual: #{db_name}

          This mismatch will cause "Invalid email or password" errors.
          Please check your database configuration in config/dev.exs.

          Hawkeye startup BLOCKED to prevent data corruption.
          """

          Logger.error(error_message)
          raise RuntimeError, error_message
        else
          Logger.info("[hawkeye] database identity verified: #{db_name} ✅")
        end

      {:error, reason} ->
        error_message = "Failed to verify database identity: #{inspect(reason)}"
        Logger.error("[hawkeye] #{error_message}")
        raise RuntimeError, error_message
    end
  end
end