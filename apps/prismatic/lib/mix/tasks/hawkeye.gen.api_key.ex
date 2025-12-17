defmodule Mix.Tasks.Hawkeye.Gen.ApiKey do
  @moduledoc """
  Generates API keys for the HAWKEYE system.

  ## Usage

      mix hawkeye.gen.api_key CUSTOMER_ID NAME [OPTIONS]

  ## Options

      --rate-minute    Rate limit per minute (default: 100)
      --rate-hour      Rate limit per hour (default: 1000)

  ## Examples

      mix hawkeye.gen.api_key customer_001 "Beta Customer 1"
      mix hawkeye.gen.api_key customer_002 "Beta Customer 2" --rate-minute 200
  """
  use Mix.Task
  alias Prismatic.Auth.ApiKey

  @shortdoc "Generates a HAWKEYE API key"

  @impl Mix.Task
  def run(args) do
    case parse_args(args) do
      {customer_id, name, opts} ->
        Mix.Task.run("app.start")
        generate_key(customer_id, name, opts)

      :error ->
        Mix.shell().error("Usage: mix hawkeye.gen.api_key CUSTOMER_ID NAME [OPTIONS]")
        Mix.shell().error("")
        Mix.shell().error("Options:")
        Mix.shell().error("  --rate-minute N   Rate limit per minute (default: 100)")
        Mix.shell().error("  --rate-hour N     Rate limit per hour (default: 1000)")
    end
  end

  defp parse_args([customer_id, name | rest]) do
    opts = parse_options(rest, [])
    {customer_id, name, opts}
  end

  defp parse_args(_), do: :error

  defp parse_options([], acc), do: acc

  defp parse_options(["--rate-minute", value | rest], acc) do
    case Integer.parse(value) do
      {num, ""} -> parse_options(rest, [{:rate_limit_per_minute, num} | acc])
      _ -> parse_options(rest, acc)
    end
  end

  defp parse_options(["--rate-hour", value | rest], acc) do
    case Integer.parse(value) do
      {num, ""} -> parse_options(rest, [{:rate_limit_per_hour, num} | acc])
      _ -> parse_options(rest, acc)
    end
  end

  defp parse_options([_ | rest], acc), do: parse_options(rest, acc)

  defp generate_key(customer_id, name, opts) do
    case ApiKey.generate(customer_id, name, opts) do
      {:ok, api_key} ->
        Mix.shell().info("")
        Mix.shell().info("✅ API Key Generated Successfully!")
        Mix.shell().info("=====================================")
        Mix.shell().info("Customer ID: #{api_key.customer_id}")
        Mix.shell().info("Name: #{api_key.name}")

        Mix.shell().info(
          "Rate Limits: #{api_key.rate_limit_per_minute}/min, #{api_key.rate_limit_per_hour}/hr"
        )

        Mix.shell().info("")
        Mix.shell().info("🔑 API Key (SAVE THIS - IT CANNOT BE RECOVERED):")
        Mix.shell().info("")
        Mix.shell().info("  #{api_key.raw_key}")
        Mix.shell().info("")
        Mix.shell().info("Usage in curl:")
        Mix.shell().info("  curl -H \"Authorization: Bearer #{api_key.raw_key}\" \\")
        Mix.shell().info("    http://localhost:4000/api/v1/visitors/test-session")
        Mix.shell().info("")

      {:error, changeset} ->
        Mix.shell().error("Failed to generate API key:")

        Enum.each(changeset.errors, fn {field, {msg, _}} ->
          Mix.shell().error("  #{field}: #{msg}")
        end)
    end
  end
end
