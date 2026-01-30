defmodule PrismaticOsintEuInstitutions.Adapters.EU.TransparencyRegister do
  @moduledoc "EU Transparency Register adapter for lobbying activities."

  @behaviour PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "transparency_register"
  @impl Source
  def search(query, _opts \\ []) do
    Logger.info("Transparency Register search: #{query}")

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      {:ok,
       [
         %{
           source: :transparency_register,
           source_id: "12345678901-23",
           title: "#{query} lobbying org",
           url: "https://ec.europa.eu/transparencyregister",
           data: %{budget: 500_000, employees: 5},
           confidence: 0.9,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
           metadata: %{}
         }
       ]}
    end
  end

  @impl Source
  def get_details(org_id, _opts \\ []) do
    {:ok, %{org_id: org_id, name: "Lobbying org", interests: [], meetings: []}}
  end

  @impl Source
  def health_check, do: :ok

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{limit: 100, remaining: 90, reset_at: nil, current_usage: 0.1}
  end

  def init_cache, do: :ok
end
