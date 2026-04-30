defmodule Mix.Tasks.Flatzone.TestConnection do
  @shortdoc "Test connection + auth against Flat Zone GraphQL API"

  @moduledoc """
  Manual diagnostic task: ověří dosažitelnost Flat Zone GraphQL endpointu
  a (volitelně) provede live login mutation.

  ## Examples

      # Anonymous health check (žádné credentials potřeba)
      mix flatzone.test_connection

      # Full auth check (vyžaduje FLATZONE_USERNAME + FLATZONE_PASSWORD env)
      mix flatzone.test_connection --auth

      # Custom endpoint (override base_url)
      FLATZONE_BASE_URL=https://staging.flatzone.cz mix flatzone.test_connection

  ## Output

  Vrátí pass/fail report s:

  * Reachability check (anonymous introspection ping)
  * (Pokud --auth) login mutation roundtrip + JWT decode
  * Konfigurace endpoint, timeout, http_client
  """

  use Mix.Task

  alias PrismaticFlatzone.AuthManager
  alias PrismaticFlatzone.Client
  alias PrismaticFlatzone.Reports

  @impl Mix.Task
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: [auth: :boolean])

    Mix.Task.run("app.start")

    print_config()
    health_result = run_health_check()
    auth_result = if opts[:auth], do: run_auth_check(), else: :skipped

    print_summary(health_result, auth_result)
  end

  defp print_config do
    base = Application.get_env(:prismatic_flatzone, :base_url, "https://api.flatzone.cz")
    path = Application.get_env(:prismatic_flatzone, :graphql_path, "/graphql/")
    client = Application.get_env(:prismatic_flatzone, :http_client)
    timeout = Application.get_env(:prismatic_flatzone, :timeout_ms, 15_000)

    IO.puts("=== Flat Zone Connection Test ===\n")
    IO.puts("Endpoint:    #{base}#{path}")
    IO.puts("HTTP client: #{inspect(client)}")
    IO.puts("Timeout:     #{timeout}ms\n")
  end

  defp run_health_check do
    IO.write("[1] Health check (anonymous introspection)... ")

    case Reports.health() do
      :ok ->
        IO.puts("OK")
        :ok

      {:error, reason} ->
        IO.puts("FAIL: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp run_auth_check do
    user =
      Application.get_env(:prismatic_flatzone, :username) || System.get_env("FLATZONE_USERNAME")

    pass =
      Application.get_env(:prismatic_flatzone, :password) || System.get_env("FLATZONE_PASSWORD")

    cond do
      is_nil(user) or user == "" ->
        IO.puts("[2] Auth check: SKIPPED (FLATZONE_USERNAME not set)")
        :skipped

      is_nil(pass) or pass == "" ->
        IO.puts("[2] Auth check: SKIPPED (FLATZONE_PASSWORD not set)")
        :skipped

      true ->
        do_auth_check(user, pass)
    end
  end

  defp do_auth_check(user, pass) do
    IO.write("[2] Login mutation as #{user}... ")

    case Client.login(user, pass) do
      {:ok, %{token: token, refresh_token: refresh}} when is_binary(token) ->
        IO.puts("OK")
        IO.puts("    token (first 20 chars):   #{String.slice(token, 0, 20)}...")
        IO.puts("    refresh (first 20 chars): #{String.slice(refresh || "", 0, 20)}...")

        case AuthManager.decode_jwt_expiry(token) do
          {:ok, exp} ->
            now = System.system_time(:second)
            ttl = exp - now
            IO.puts("    JWT exp claim: #{exp} (ttl ~#{ttl}s = #{div(ttl, 60)}min)")

          {:error, reason} ->
            IO.puts(
              "    JWT exp decode: #{inspect(reason)} (will use fallback token_lifetime_ms)"
            )
        end

        :ok

      {:ok, other} ->
        IO.puts("FAIL: empty/malformed payload #{inspect(other)}")
        {:error, :empty_payload}

      {:error, reason} ->
        IO.puts("FAIL: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp print_summary(:ok, :ok) do
    IO.puts("\n=== Result: PASS ===")
    IO.puts("Connection healthy + authentication working.")
  end

  defp print_summary(:ok, :skipped) do
    IO.puts("\n=== Result: PARTIAL ===")
    IO.puts("Connection healthy. Run with --auth and FLATZONE_USERNAME/PASSWORD to verify login.")
  end

  defp print_summary(:ok, {:error, _}) do
    IO.puts("\n=== Result: FAIL ===")
    IO.puts("Connection healthy but authentication failed. Check credentials.")
    exit({:shutdown, 1})
  end

  defp print_summary({:error, _}, _) do
    IO.puts("\n=== Result: FAIL ===")
    IO.puts("Cannot reach Flat Zone GraphQL endpoint.")
    exit({:shutdown, 1})
  end
end
