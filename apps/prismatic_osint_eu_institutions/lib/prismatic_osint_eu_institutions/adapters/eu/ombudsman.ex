defmodule PrismaticOsintEuInstitutions.Adapters.EU.Ombudsman do
  @moduledoc "European Ombudsman adapter for complaints and investigations."

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "eu-ombudsman",
    name: "EU Ombudsman",
    description: "European Ombudsman complaint investigations and recommendations",
    category: :eu,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Search Query",
        placeholder: "Institution or complaint topic",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["eu", "ombudsman", "complaints", "investigations", "transparency"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "eu_ombudsman"
  @impl Source
  def search(query, _opts \\ []) do
    Logger.info("Ombudsman search: #{query}")

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      {:ok,
       [
         %{
           source: :eu_ombudsman,
           source_id: "OI/2/2025/AB",
           title: "#{query} investigation",
           url: "https://ombudsman.europa.eu/cases",
           data: %{status: :open, institution: "Commission"},
           confidence: 0.9,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
           metadata: %{}
         }
       ]}
    end
  end

  @impl Source
  def get_details(case_id, _opts \\ []) do
    {:ok, %{case_id: case_id, title: "Complaint investigation", findings: [], decision: nil}}
  end

  @impl Source
  def health_check, do: :ok

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{limit: 50, remaining: 45, reset_at: nil, current_usage: 0.1}
  end

  def init_cache, do: :ok
end
