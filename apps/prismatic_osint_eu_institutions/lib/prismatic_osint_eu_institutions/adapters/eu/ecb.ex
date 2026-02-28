defmodule PrismaticOsintEuInstitutions.Adapters.EU.ECB do
  @moduledoc "European Central Bank adapter for monetary policy and financial supervision."

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "eu-ecb",
    name: "European Central Bank",
    description: "European Central Bank monetary policy decisions and financial supervision data",
    category: :eu,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Search Query",
        placeholder: "Interest rate or policy topic",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["eu", "central-bank", "ecb", "monetary-policy", "financial"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "ecb"
  @impl Source
  def search(query, _opts \\ []) do
    Logger.info("ECB search: #{query}")

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      {:ok,
       [
         %{
           source: :ecb,
           source_id: "ECB_2025_001",
           title: "#{query} monetary policy decision",
           url: "https://www.ecb.europa.eu/press",
           data: %{type: :interest_rate, rate: 4.5},
           confidence: 1.0,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
           metadata: %{}
         }
       ]}
    end
  end

  @impl Source
  def get_details(decision_id, _opts \\ []) do
    {:ok, %{decision_id: decision_id, title: "ECB decision", rate: 4.5, date: Date.utc_today()}}
  end

  @impl Source
  def health_check, do: :ok

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{limit: 200, remaining: 190, reset_at: nil, current_usage: 0.05}
  end

  def init_cache, do: :ok
end
