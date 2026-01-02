defmodule Mix.Tasks.Hawkeye.VerifyConfig do
  @moduledoc """
  Hawkeye Configuration Verification Task

  Verifies runtime configuration for Hawkeye deployment, particularly
  environment variables required for production deployments.

  ## Usage

      mix hawkeye.verify_config
      mix hawkeye.verify_config --env prod

  ## Environment Behavior

  * **Development**: Prints warnings for missing env vars, no failures
  * **Test**: Prints warnings for missing env vars, no failures
  * **Production**: Validates required env vars, fails on missing critical configs

  ## Verified Configuration

  * `HAWKEYE_PUBLIC_BASE_URL` - Required in production for legacy redirects
  * `HAWKEYE_BASE_URL` - Optional in dev/test, defaults to http://127.0.0.1:4001
  * Database configuration validation
  * Session secret verification
  """
  use Mix.Task

  require Logger

  @shortdoc "Verify Hawkeye runtime configuration"

  @impl Mix.Task
  @spec run(list()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Hawkeye.VerifyConfig.run(arg_1)
    result

    iex> Mix.Tasks.Hawkeye.VerifyConfig.run(arg_2)
    result

    iex> Mix.Tasks.Hawkeye.VerifyConfig.run(arg_3)
    result
  """
  def run(args) do
    {opts, _argv, _errors} = OptionParser.parse(args,
      switches: [env: :string],
      aliases: [e: :env]
    )

    env = opts[:env] || to_string(Mix.env())

    print_header(env)

    exit_code = verify_configuration(env)

    if exit_code != 0 do
      System.halt(exit_code)
    end
  end

  defp print_header(env) do
    IO.puts("""
    ┌─────────────────────────────────────────────────────────────────────┐
    │                   HAWKEYE CONFIGURATION VERIFICATION                │
    │                         Environment: #{String.pad_leading(env, 4)}                           │
    └─────────────────────────────────────────────────────────────────────┘
    """)
  end

  defp verify_configuration(env) do
    checks = [
      {"Legacy Redirect Base URL", &check_legacy_redirect_base_url/1},
      {"Database Configuration", &check_database_config/1},
      {"Session Security", &check_session_config/1}
    ]

    IO.puts("Running configuration checks...\n")

    results = Enum.map(checks, fn {name, check_fn} ->
      result = check_fn.(env)
      print_check_result(name, result)
      result
    end)

    failures = Enum.count(results, &(&1.status == :error))
    warnings = Enum.count(results, &(&1.status == :warning))

    print_summary(env, failures, warnings)

    cond do
      failures > 0 and env == "prod" -> 1
      true -> 0
    end
  end

  defp check_legacy_redirect_base_url(env) do
    case env do
      "prod" ->
        case System.get_env("HAWKEYE_PUBLIC_BASE_URL") do
          nil ->
            %{
              status: :error,
              message: "HAWKEYE_PUBLIC_BASE_URL required in production",
              details: "Set: export HAWKEYE_PUBLIC_BASE_URL=\"https://your-domain.com\""
            }
          url ->
            %{
              status: :ok,
              message: "HAWKEYE_PUBLIC_BASE_URL configured",
              details: "Resolved URL: #{url}"
            }
        end

      _ ->
        hawkeye_base_url = System.get_env("HAWKEYE_BASE_URL", "http://127.0.0.1:4001")

        %{
          status: :ok,
          message: "Using HAWKEYE_BASE_URL",
          details: "Resolved URL: #{hawkeye_base_url}"
        }
    end
  end

  defp check_database_config(_env) do
    try do
      config = Application.get_env(:prismatic_hawkeye, PrismaticHawkeye.Repo)

      if config do
        %{
          status: :ok,
          message: "Database configuration found",
          details: "Host: #{config[:hostname] || "default"}"
        }
      else
        %{
          status: :warning,
          message: "Database configuration missing",
          details: "PrismaticHawkeye.Repo configuration not found"
        }
      end
    rescue
      _e ->
        %{
          status: :warning,
          message: "Database configuration check skipped",
          details: "Unable to verify database configuration"
        }
    end
  end

  defp check_session_config(env) do
    try do
      endpoint_config = Application.get_env(:prismatic_hawkeye_web, PrismaticHawkeyeWeb.Endpoint)
      secret_key_base = endpoint_config[:secret_key_base]

      cond do
        is_nil(secret_key_base) ->
          %{
            status: :error,
            message: "secret_key_base missing",
            details: "Endpoint configuration requires secret_key_base"
          }

        String.length(secret_key_base) < 64 and env == "prod" ->
          %{
            status: :error,
            message: "secret_key_base too short for production",
            details: "Production secret_key_base should be at least 64 characters"
          }

        true ->
          %{
            status: :ok,
            message: "Session security configured",
            details: "secret_key_base present (#{String.length(secret_key_base)} chars)"
          }
      end
    rescue
      _e ->
        %{
          status: :warning,
          message: "Session configuration check skipped",
          details: "Unable to verify session configuration"
        }
    end
  end

  defp print_check_result(name, %{status: status, message: message, details: details}) do
    icon = case status do
      :ok -> "✅"
      :warning -> "⚠️ "
      :error -> "❌"
    end

    IO.puts("#{icon} #{String.pad_trailing(name, 30)} #{message}")

    if details && String.trim(details) != "" do
      details
      |> String.split("\n")
      |> Enum.each(fn line ->
        if String.trim(line) != "" do
          IO.puts("   #{line}")
        end
      end)
    end

    IO.puts("")
  end

  defp print_summary(env, failures, warnings) do
    IO.puts("""
    ┌─────────────────────────────────────────────────────────────────────┐
    │                            SUMMARY                                  │
    └─────────────────────────────────────────────────────────────────────┘
    """)

    IO.puts("Environment: #{env}")
    IO.puts("Failures: #{failures}")
    IO.puts("Warnings: #{warnings}")

    cond do
      failures > 0 and env == "prod" ->
        IO.puts("\n🚨 CRITICAL: Production deployment blocked due to configuration failures.")

      failures > 0 ->
        IO.puts("\n⚠️  Configuration issues detected (non-blocking in #{env}).")

      warnings > 0 ->
        IO.puts("\n✅ Configuration check passed with warnings.")

      true ->
        IO.puts("\n✅ All configuration checks passed.")
        IO.puts("   Hawkeye is ready for deployment.")
    end

    IO.puts("")
  end
end