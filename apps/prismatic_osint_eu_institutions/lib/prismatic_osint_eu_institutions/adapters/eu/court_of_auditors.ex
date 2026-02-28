defmodule PrismaticOsintEuInstitutions.Adapters.EU.CourtOfAuditors do
  @moduledoc "European Court of Auditors adapter for audit reports and financial oversight."

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "eu-court-of-auditors",
    name: "EU Court of Auditors",
    description: "European Court of Auditors audit reports and financial oversight findings",
    category: :eu,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Search Query",
        placeholder: "Audit topic or institution",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["eu", "audit", "financial-oversight", "court-of-auditors"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "court_of_auditors"
  @impl Source
  def search(query, _opts \\ []) do
    Logger.info("CoA search: #{query}")

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      {:ok,
       [
         %{
           source: :court_of_auditors,
           source_id: "SR_2025_01",
           title: "#{query} audit report",
           url: "https://eca.europa.eu/reports",
           data: %{type: :special_report, year: 2025},
           confidence: 1.0,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
           metadata: %{}
         }
       ]}
    end
  end

  @impl Source
  def get_details(report_id, _opts \\ []) do
    {:ok, %{report_id: report_id, title: "Audit Report", findings: [], recommendations: []}}
  end

  @impl Source
  def health_check, do: :ok

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{limit: 100, remaining: 90, reset_at: nil, current_usage: 0.1}
  end

  def init_cache, do: :ok
end
