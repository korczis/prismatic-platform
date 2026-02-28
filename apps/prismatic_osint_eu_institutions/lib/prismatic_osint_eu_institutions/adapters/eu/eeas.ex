defmodule PrismaticOsintEuInstitutions.Adapters.EU.EEAS do
  @moduledoc "European External Action Service adapter for diplomatic intelligence."

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "eu-eeas",
    name: "EU External Action Service",
    description: "European External Action Service diplomatic activities and foreign policy",
    category: :eu,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Search Query",
        placeholder: "Country or policy topic",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["eu", "diplomacy", "foreign-policy", "eeas", "external-action"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "eeas"
  @impl Source
  def search(query, _opts \\ []) do
    Logger.info("EEAS search: #{query}")

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      {:ok,
       [
         %{
           source: :eeas,
           source_id: "EEAS_2025_001",
           title: "#{query} foreign policy statement",
           url: "https://www.eeas.europa.eu/statements",
           data: %{region: "Asia", type: :statement},
           confidence: 0.95,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
           metadata: %{}
         }
       ]}
    end
  end

  @impl Source
  def get_details(statement_id, _opts \\ []) do
    {:ok,
     %{statement_id: statement_id, title: "Foreign policy statement", region: "Asia", content: ""}}
  end

  @impl Source
  def health_check, do: :ok

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{limit: 100, remaining: 90, reset_at: nil, current_usage: 0.1}
  end

  def init_cache, do: :ok
end
