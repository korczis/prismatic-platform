defmodule PrismaticWeb.Services.EnterpriseDataService do
  @moduledoc """
  Service layer for enterprise data operations.
  Provides business logic and data transformation for LiveView components.
  """

  alias PrismaticWeb.Contexts.Enterprise
  alias PrismaticWeb.Schemas.EnterpriseEntity

  @doc """
  Gets comprehensive dashboard data for an enterprise entity.
  """
  @spec get_dashboard_data(term()) :: {:ok, term()} | {:error, term()}
  def get_dashboard_data(entity_id) when is_binary(entity_id) do
    case Enterprise.get_enterprise_dashboard_data(entity_id) do
      %{entity: entity} = data when not is_nil(entity) ->
        {:ok, format_dashboard_data(data)}

      _ ->
        {:error, :entity_not_found}
    end
  end

  def get_dashboard_data(_), do: {:error, :invalid_entity_id}

  @doc """
  Gets financial overview data for the financial dashboard.
  """
  @spec get_financial_overview(term()) :: {:ok, term()} | {:error, term()}
  def get_financial_overview(entity_id) do
    case Enterprise.get_latest_financial_data(entity_id) do
      nil ->
        get_demo_financial_overview()

      financial_data ->
        format_financial_overview(financial_data)
    end
  end

  @doc """
  Gets revenue analytics data for charts and metrics.
  """
  @spec get_revenue_analytics(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_revenue_analytics(entity_id, period \\ :last_30_days) do
    {start_date, end_date} = get_date_range(period)

    analytics = Enterprise.get_revenue_analytics(entity_id, start_date, end_date)
    trends = Enterprise.get_monthly_revenue_trends(entity_id, 12)
    segments = Enterprise.get_revenue_by_segment(entity_id, start_date, end_date)

    %{
      summary: format_revenue_summary(analytics),
      trends: format_revenue_trends(trends),
      segments: format_revenue_segments(segments),
      chart_data: generate_revenue_chart_data(trends)
    }
  end

  @doc """
  Gets risk assessment data and metrics.
  """
  @spec get_risk_assessment(term()) :: {:ok, term()} | {:error, term()}
  def get_risk_assessment(entity_id) do
    dashboard_data = Enterprise.get_risk_dashboard(entity_id)
    top_risks = Enterprise.get_top_risks(entity_id, 10)
    overdue_reviews = Enterprise.get_overdue_risk_reviews(entity_id)

    %{
      dashboard: format_risk_dashboard(dashboard_data),
      top_risks: format_risk_list(top_risks),
      overdue_reviews: length(overdue_reviews),
      overall_score: calculate_overall_risk_score(top_risks),
      chart_data: generate_risk_chart_data(dashboard_data)
    }
  end

  @doc """
  Gets market intelligence and competitive analysis.
  """
  @spec get_market_intelligence(term()) :: {:ok, term()} | {:error, term()}
  def get_market_intelligence(entity_id) do
    positioning = Enterprise.get_market_positioning(entity_id)
    trends = Enterprise.get_market_trends(entity_id, 12)

    %{
      positioning: format_market_positioning(positioning),
      trends: format_market_trends(trends),
      chart_data: generate_market_chart_data(positioning, trends)
    }
  end

  @doc """
  Gets dependency mapping and health data.
  """
  @spec get_dependencies_analysis(term()) :: {:ok, term()} | {:error, term()}
  def get_dependencies_analysis(entity_id) do
    critical_deps = Enterprise.get_critical_dependencies(entity_id)
    health_overview = Enterprise.get_dependency_health_overview(entity_id)
    vendor_risks = Enterprise.get_vendor_risk_analysis(entity_id)

    %{
      critical_dependencies: format_dependencies_list(critical_deps),
      health_overview: format_dependency_health(health_overview),
      vendor_risks: format_vendor_risks(vendor_risks),
      total_dependencies: length(critical_deps),
      chart_data: generate_dependencies_chart_data(health_overview)
    }
  end

  @doc """
  Gets consolidation tracking and M&A data.
  """
  @spec get_consolidation_data(term()) :: {:ok, term()} | {:error, term()}
  def get_consolidation_data(entity_id) do
    active_consolidations = Enterprise.get_active_consolidations(entity_id)
    performance = Enterprise.get_consolidation_performance(entity_id)
    timeline = Enterprise.get_consolidation_timeline(entity_id)

    %{
      active_consolidations: format_consolidations_list(active_consolidations),
      performance: format_consolidation_performance(performance),
      timeline: format_consolidation_timeline(timeline),
      chart_data: generate_consolidation_chart_data(performance)
    }
  end

  @doc """
  Gets list of available entities for selection.
  """
  @spec get_available_entities() :: {:ok, term()} | {:error, term()}
  def get_available_entities do
    Enum.map(Enterprise.list_entities(), &format_entity_option/1)
  end

  @doc """
  Searches entities by query string.
  """
  @spec search_entities(term()) :: term()
  def search_entities(query) when byte_size(query) >= 2 do
    query
    |> Enterprise.search_entities()
    |> Enum.map(&format_entity_option/1)
  end

  def search_entities(_), do: []

  ## Private Helper Functions

  defp format_dashboard_data(data) do
    %{
      entity: format_entity_summary(data.entity),
      financial_summary: format_financial_summary(data.latest_financial),
      revenue_summary: format_revenue_summary(data.revenue_analytics),
      risk_summary: format_risk_summary(data.top_risks),
      market_summary: format_market_summary(data.market_positioning),
      dependencies_summary: format_dependencies_summary(data.critical_dependencies),
      consolidation_summary: format_consolidation_summary(data.active_consolidations)
    }
  end

  defp format_entity_summary(%EnterpriseEntity{} = entity) do
    %{
      id: entity.id,
      name: entity.name,
      industry: entity.industry_sector,
      entity_type: humanize_atom(entity.entity_type),
      employee_count: entity.employee_count,
      annual_revenue: format_currency(entity.annual_revenue),
      status: humanize_atom(entity.status)
    }
  end

  defp format_financial_overview(financial_data) when is_nil(financial_data) do
    get_demo_financial_overview()
  end

  defp format_financial_overview(financial_data) do
    %{
      total_revenue: format_currency(financial_data.total_revenue),
      revenue_growth: format_percentage(financial_data.revenue_growth_rate),
      gross_profit: format_currency(financial_data.gross_profit),
      profit_margin: format_percentage(financial_data.profit_margin),
      net_income: format_currency(financial_data.net_profit),
      ebitda: format_currency(financial_data.ebitda),
      financial_health_score: format_score(financial_data.financial_health_score),
      last_updated: financial_data.updated_at
    }
  end

  defp get_demo_financial_overview do
    %{
      total_revenue: "$2,450,000",
      revenue_growth: "+12.3%",
      gross_profit: "$1,680,000",
      profit_margin: "18.5%",
      net_income: "$420,000",
      ebitda: "$580,000",
      financial_health_score: 85,
      last_updated: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  defp format_financial_summary(nil), do: %{status: "No data available"}

  defp format_financial_summary(financial_data) do
    %{
      revenue: format_currency(financial_data.total_revenue),
      profit_margin: format_percentage(financial_data.profit_margin),
      health_score: format_score(financial_data.financial_health_score),
      period: financial_data.reporting_period
    }
  end

  defp format_revenue_summary(nil), do: %{total: "$0", growth: "0%"}

  defp format_revenue_summary(%{total_revenue: total, transaction_count: count} = data) do
    growth_rate = calculate_growth_rate(data)

    %{
      total: format_currency(total),
      transactions: count || 0,
      avg_deal_size:
        if(total && count && count > 0,
          do: format_currency(Decimal.div(total, count)),
          else: "$0"
        ),
      growth: format_growth_rate(growth_rate)
    }
  end

  defp calculate_growth_rate(%{total_revenue: current, previous_revenue: previous}) when not is_nil(previous) do
    if Decimal.gt?(previous, 0) do
      current_val = Decimal.to_float(current || Decimal.new(0))
      previous_val = Decimal.to_float(previous)
      growth = (current_val - previous_val) / previous_val * 100
      Float.round(growth, 1)
    else
      0.0
    end
  end

  defp calculate_growth_rate(_), do: 0.0

  defp format_growth_rate(rate) when rate > 0, do: "+#{rate}%"
  defp format_growth_rate(rate) when rate < 0, do: "#{rate}%"
  defp format_growth_rate(_), do: "0.0%"

  defp format_revenue_trends(trends) when is_list(trends) do
    Enum.map(trends, fn %{period: period, total_revenue: revenue} ->
      %{
        period: format_period(period),
        revenue: format_currency(revenue),
        raw_amount: Decimal.to_float(revenue || Decimal.new(0))
      }
    end)
  end

  defp format_revenue_trends(_), do: []

  defp format_revenue_segments(segments) when is_list(segments) do
    Enum.map(segments, fn segment ->
      %{
        segment: humanize_atom(segment.segment),
        revenue: format_currency(segment.total_revenue),
        customers: segment.customer_count || 0,
        avg_deal: format_currency(segment.average_deal_size)
      }
    end)
  end

  defp format_revenue_segments(_), do: []

  defp generate_revenue_chart_data(trends) when is_list(trends) do
    labels = Enum.map(trends, & &1.period)
    data = Enum.map(trends, &Decimal.to_float(&1.total_revenue || Decimal.new(0)))

    %{
      labels: labels,
      datasets: [
        %{
          label: "Monthly Revenue",
          data: data,
          borderColor: "rgb(34, 197, 94)",
          backgroundColor: "rgba(34, 197, 94, 0.1)",
          fill: true,
          tension: 0.4
        }
      ]
    }
  end

  defp generate_revenue_chart_data(_), do: %{labels: [], datasets: []}

  defp format_risk_dashboard(dashboard_data) when is_list(dashboard_data) do
    dashboard_data
    |> Enum.group_by(& &1.risk_level)
    |> Enum.map(fn {level, risks} ->
      %{
        level: humanize_atom(level),
        count: length(risks),
        avg_score: calculate_avg_score(risks)
      }
    end)
  end

  defp format_risk_dashboard(_), do: []

  defp format_risk_list(risks) when is_list(risks) do
    Enum.map(risks, fn risk ->
      %{
        id: risk.id,
        name: risk.risk_name,
        category: humanize_atom(risk.risk_category),
        level: humanize_atom(risk.risk_level),
        score: format_score(risk.risk_score),
        status: humanize_atom(risk.status)
      }
    end)
  end

  defp format_risk_list(_), do: []

  defp calculate_overall_risk_score(risks) when is_list(risks) and length(risks) > 0 do
    total_score =
      risks
      |> Enum.map(& &1.risk_score)
      |> Enum.filter(& &1)
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)

    if Decimal.gt?(total_score, 0) do
      total_score
      |> Decimal.div(length(risks))
      |> Decimal.to_float()
      |> Float.round(1)
    else
      0
    end
  end

  defp calculate_overall_risk_score(_), do: 0

  # ARCHER SUPREME: Safe risk level mapping (memory safety - no dynamic atom creation)
  @risk_level_mapping %{"Low" => :low, "Medium" => :medium, "High" => :high, "Critical" => :critical}

  defp generate_risk_chart_data(dashboard_data) when is_list(dashboard_data) do
    risk_levels = ["Low", "Medium", "High", "Critical"]

    data =
      Enum.map(risk_levels, fn level ->
        level_atom = Map.get(@risk_level_mapping, level, :low)

        count =
          dashboard_data
          |> Enum.filter(&(&1.risk_level == level_atom))
          |> length()

        count
      end)

    %{
      labels: risk_levels,
      datasets: [
        %{
          label: "Risk Distribution",
          data: data,
          backgroundColor: ["#10b981", "#f59e0b", "#ef4444", "#dc2626"]
        }
      ]
    }
  end

  defp generate_risk_chart_data(_), do: %{labels: [], datasets: []}

  # More formatting functions...

  defp format_entity_option(%EnterpriseEntity{} = entity) do
    %{
      id: entity.id,
      name: entity.name,
      industry: entity.industry_sector,
      value: entity.id,
      label: "#{entity.name} (#{entity.industry_sector})"
    }
  end

  defp get_date_range(:last_30_days) do
    end_date = Date.utc_today()
    start_date = Date.add(end_date, -30)
    {start_date, end_date}
  end

  defp get_date_range(:last_90_days) do
    end_date = Date.utc_today()
    start_date = Date.add(end_date, -90)
    {start_date, end_date}
  end

  defp get_date_range(:last_year) do
    end_date = Date.utc_today()
    start_date = Date.add(end_date, -365)
    {start_date, end_date}
  end

  # Utility formatting functions

  defp format_currency(nil), do: "$0"

  defp format_currency(%Decimal{} = amount) do
    amount
    |> Decimal.to_float()
    |> :erlang.float_to_binary(decimals: 0)
    |> String.to_integer()
    |> Number.Currency.number_to_currency()
  end

  defp format_currency(amount) when is_number(amount) do
    Number.Currency.number_to_currency(amount)
  end

  defp format_percentage(nil), do: "0%"

  defp format_percentage(%Decimal{} = percent) do
    "#{Decimal.to_float(percent)}%"
  end

  defp format_percentage(percent) when is_number(percent) do
    "#{percent}%"
  end

  defp format_score(nil), do: 0

  defp format_score(%Decimal{} = score) do
    score |> Decimal.to_float() |> Float.round(1)
  end

  defp format_score(score) when is_number(score), do: score

  defp format_period(period) when is_binary(period) do
    case String.split(period, "-") do
      [year, month] ->
        month_int = String.to_integer(month)
        month_name = Calendar.strftime(Date.new!(String.to_integer(year), month_int, 1), "%B")
        "#{month_name} #{year}"

      _ ->
        period
    end
  end

  defp humanize_atom(nil), do: ""

  defp humanize_atom(atom) when is_atom(atom) do
    atom
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp calculate_avg_score(items) when is_list(items) do
    scores =
      items
      |> Enum.map(&(&1.avg_score || &1.risk_score))
      |> Enum.filter(& &1)

    if length(scores) > 0 do
      scores
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
      |> Decimal.div(length(scores))
      |> Decimal.to_float()
      |> Float.round(1)
    else
      0
    end
  end

  defp calculate_avg_score(_), do: 0

  # Placeholder implementations for remaining format functions
  # These would be implemented based on specific data structure requirements

  defp format_market_positioning(_), do: %{}
  defp format_market_trends(_), do: []
  defp format_dependencies_list(_), do: []
  defp format_dependency_health(_), do: %{}
  defp format_vendor_risks(_), do: []
  defp format_consolidations_list(_), do: []
  defp format_consolidation_performance(_), do: %{}
  defp format_consolidation_timeline(_), do: []
  defp format_risk_summary(_), do: %{}
  defp format_market_summary(_), do: %{}
  defp format_dependencies_summary(_), do: %{}
  defp format_consolidation_summary(_), do: %{}
  defp generate_market_chart_data(_, _), do: %{}
  defp generate_dependencies_chart_data(_), do: %{}
  defp generate_consolidation_chart_data(_), do: %{}
end
