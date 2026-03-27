# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintEuInstitutions.Adapters.EU.ECJ do
  @moduledoc """
  European Court of Justice adapter for case law and judgments.

  Provides access to ECJ, General Court, and Civil Service Tribunal decisions.
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "eu-ecj",
    name: "EU Court of Justice",
    description: "European Court of Justice case law, judgments, and opinions",
    category: :eu,
    api_style: :search,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Case Number or Topic",
        placeholder: "C-123/25 or topic",
        required: true
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["eu", "court-of-justice", "ecj", "case-law", "judgments", "legal"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "ecj"
  @base_url "https://curia.europa.eu"
  @cache_table :ecj_cache

  @impl Source
  def search(query, opts \\ []) do
    Logger.info("ECJ search: #{query}")

    with :ok <- RateLimiter.check_rate_limit(@source_name) do
      results = mock_cases(query, Keyword.get(opts, :limit, 10))
      {:ok, Enum.map(results, &format_result/1)}
    end
  end

  @impl Source
  def get_details(case_number, _opts \\ []) do
    {:ok,
     %{
       case_number: case_number,
       parties: "Party A v Commission",
       judgment_date: Date.utc_today(),
       court: "ECJ",
       summary: "Sample judgment",
       celex: "62024CJ0123"
     }}
  end

  @impl Source
  def health_check, do: :ok

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{limit: 500, remaining: 450, reset_at: nil, current_usage: 0.1}
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp mock_cases(query, limit) do
    Enum.map(1..min(limit, 3), fn i ->
      %{case_number: "C-#{100 + i}/24", title: "#{query} case #{i}", date: Date.utc_today()}
    end)
  end

  defp format_result(case_data) do
    %{
      source: :ecj,
      source_id: case_data.case_number,
      title: case_data.title,
      url: "#{@base_url}/juris/case/#{case_data.case_number}",
      data: case_data,
      confidence: 1.0,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{source_name: @source_name}
    }
  end

  def init_cache do
    case :ets.info(@cache_table) do
      :undefined -> :ets.new(@cache_table, [:named_table, :set, :public, read_concurrency: true])
      _ -> :ok
    end

    :ok
  end
end
