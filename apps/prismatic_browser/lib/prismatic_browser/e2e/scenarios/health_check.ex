# TACH:EXEMPT - covered by runner_test.exs
# "HealthCheck scenario unit-style/name and description are stable" plus
# integration through the Runner against a stub HTTP listener.
defmodule PrismaticBrowser.E2E.Scenarios.HealthCheck do
  @moduledoc """
  Smoke scenario: GET /health and assert status is 200.

  Pure HTTP, no browser. Used as the first preflight scenario to detect
  obvious server issues before the heavier LiveView scenarios run.
  """

  @behaviour PrismaticBrowser.E2E.Scenario

  alias PrismaticBrowser.E2E.Runner

  @impl true
  def name, do: "health_check"

  @impl true
  def description, do: "GET /health returns 200"

  @impl true
  def run(%{base_url: base_url}, _opts) do
    url = base_url <> "/health"
    started = System.monotonic_time(:millisecond)

    case Runner.http_get(url) do
      {:ok, status, body} ->
        duration = System.monotonic_time(:millisecond) - started

        assertions = [
          %{
            ok: status == 200,
            label: "GET /health -> 200",
            detail: "got #{status}"
          },
          %{
            ok: is_binary(body) and byte_size(body) > 0,
            label: "response body non-empty",
            detail: "size=#{byte_size(body || "")}"
          }
        ]

        {:ok,
         %{
           url: url,
           status: status,
           assertions: assertions,
           duration_ms: duration,
           response_size: byte_size(body || ""),
           response_preview: String.slice(body || "", 0, 200)
         }}

      {:error, reason} ->
        {:error, {:http_get_failed, %{url: url, reason: inspect(reason)}}}
    end
  end
end
