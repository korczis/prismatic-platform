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
  @spec get_revenue_analytics(term(), term()) :: map()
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
  @spec get_risk_assessment(term()) :: map()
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
  @spec get_dependencies_analysis(term()) :: map()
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
  @spec get_available_entities() :: [map()]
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

  defp calculate_overall_risk_score(risks) when is_list(risks) and risks != [] do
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
    |> PrismaticWeb.Helpers.NumberFormat.number_to_currency()
  end

  defp format_currency(amount) when is_number(amount) do
    PrismaticWeb.Helpers.NumberFormat.number_to_currency(amount)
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

    if scores == [] do
      0
    else
      scores
      |> Enum.reduce(Decimal.new(0), &Decimal.add/2)
      |> Decimal.div(length(scores))
      |> Decimal.to_float()
      |> Float.round(1)
    end
  end

  defp calculate_avg_score(_), do: 0

  # Market Intelligence Formatting

  defp format_market_positioning(nil), do: %{status: :no_data}

  defp format_market_positioning(positioning) when is_map(positioning) do
    %{
      market_share: format_percentage(Map.get(positioning, :market_share)),
      market_rank: Map.get(positioning, :market_rank, 0),
      competitive_index: format_score(Map.get(positioning, :competitive_index)),
      brand_strength: format_score(Map.get(positioning, :brand_strength)),
      growth_potential: humanize_atom(Map.get(positioning, :growth_potential, :moderate)),
      market_segment: humanize_atom(Map.get(positioning, :market_segment)),
      key_differentiators: Map.get(positioning, :key_differentiators, []),
      competitive_advantages: Map.get(positioning, :competitive_advantages, []),
      market_threats: Map.get(positioning, :market_threats, []),
      last_assessed: Map.get(positioning, :assessed_at)
    }
  end

  defp format_market_positioning(positioning) when is_list(positioning) do
    # Handle case where positioning is returned as a list of records
    case positioning do
      [first | _] -> format_market_positioning(first)
      [] -> %{status: :no_data}
    end
  end

  defp format_market_trends(nil), do: []

  defp format_market_trends(trends) when is_list(trends) do
    Enum.map(trends, fn trend ->
      %{
        period: format_period(Map.get(trend, :period, "")),
        market_size: format_currency(Map.get(trend, :market_size)),
        growth_rate: format_percentage(Map.get(trend, :growth_rate)),
        market_share: format_percentage(Map.get(trend, :market_share)),
        competitor_activity: humanize_atom(Map.get(trend, :competitor_activity, :stable)),
        trend_direction: Map.get(trend, :trend_direction, :stable),
        confidence_score: format_score(Map.get(trend, :confidence_score))
      }
    end)
  end

  defp format_market_trends(_), do: []

  # Dependency Analysis Formatting

  defp format_dependencies_list(nil), do: []

  defp format_dependencies_list(dependencies) when is_list(dependencies) do
    dependencies
    |> Enum.map(fn dep ->
      %{
        id: Map.get(dep, :id),
        name: Map.get(dep, :name, Map.get(dep, :dependency_name, "Unknown")),
        type: humanize_atom(Map.get(dep, :dependency_type, :vendor)),
        criticality: humanize_atom(Map.get(dep, :criticality_level, :medium)),
        health_score: format_score(Map.get(dep, :health_score)),
        risk_level: humanize_atom(Map.get(dep, :risk_level, :low)),
        contract_value: format_currency(Map.get(dep, :contract_value)),
        contract_end_date: Map.get(dep, :contract_end_date),
        last_review_date: Map.get(dep, :last_review_date),
        alternative_available: Map.get(dep, :alternative_available, false)
      }
    end)
    |> Enum.sort_by(& &1.criticality, :desc)
  end

  defp format_dependencies_list(_), do: []

  defp format_dependency_health(nil), do: %{status: :no_data}

  defp format_dependency_health(health) when is_map(health) do
    %{
      overall_health_score: format_score(Map.get(health, :overall_score)),
      healthy_count: Map.get(health, :healthy_count, 0),
      at_risk_count: Map.get(health, :at_risk_count, 0),
      critical_count: Map.get(health, :critical_count, 0),
      total_dependencies: Map.get(health, :total_count, 0),
      average_health: format_score(Map.get(health, :average_health)),
      renewal_upcoming: Map.get(health, :renewals_upcoming, 0),
      review_overdue: Map.get(health, :reviews_overdue, 0),
      last_assessment: Map.get(health, :last_assessment_date)
    }
  end

  defp format_dependency_health(health) when is_list(health) do
    # Aggregate health metrics from list of dependencies
    total = length(health)

    if total == 0 do
      %{status: :no_data}
    else
      healthy = Enum.count(health, &(Map.get(&1, :health_score, 0) >= 80))
      at_risk = Enum.count(health, &(Map.get(&1, :health_score, 0) in 50..79))
      critical = Enum.count(health, &(Map.get(&1, :health_score, 0) < 50))

      avg_score =
        health
        |> Enum.map(&Map.get(&1, :health_score, 0))
        |> Enum.sum()
        |> Kernel./(total)
        |> Float.round(1)

      %{
        overall_health_score: avg_score,
        healthy_count: healthy,
        at_risk_count: at_risk,
        critical_count: critical,
        total_dependencies: total,
        average_health: avg_score,
        health_distribution: %{healthy: healthy, at_risk: at_risk, critical: critical}
      }
    end
  end

  defp format_dependency_health(_), do: %{status: :no_data}

  defp format_vendor_risks(nil), do: []

  defp format_vendor_risks(risks) when is_list(risks) do
    Enum.map(risks, fn risk ->
      %{
        id: Map.get(risk, :id),
        vendor_name: Map.get(risk, :vendor_name, Map.get(risk, :name, "Unknown")),
        risk_category: humanize_atom(Map.get(risk, :risk_category, :operational)),
        risk_level: humanize_atom(Map.get(risk, :risk_level, :medium)),
        risk_score: format_score(Map.get(risk, :risk_score)),
        impact: humanize_atom(Map.get(risk, :potential_impact, :moderate)),
        mitigation_status: humanize_atom(Map.get(risk, :mitigation_status, :in_progress)),
        mitigation_plan: Map.get(risk, :mitigation_plan, ""),
        deadline: Map.get(risk, :mitigation_deadline),
        owner: Map.get(risk, :risk_owner, "Unassigned")
      }
    end)
  end

  defp format_vendor_risks(_), do: []

  # Consolidation/M&A Formatting

  defp format_consolidations_list(nil), do: []

  defp format_consolidations_list(consolidations) when is_list(consolidations) do
    Enum.map(consolidations, fn consolidation ->
      %{
        id: Map.get(consolidation, :id),
        name: Map.get(consolidation, :name, Map.get(consolidation, :consolidation_name, "Unknown")),
        type: humanize_atom(Map.get(consolidation, :consolidation_type, :acquisition)),
        status: humanize_atom(Map.get(consolidation, :status, :in_progress)),
        target_entity: Map.get(consolidation, :target_entity_name),
        deal_value: format_currency(Map.get(consolidation, :deal_value)),
        expected_synergies: format_currency(Map.get(consolidation, :expected_synergies)),
        completion_percentage: format_percentage(Map.get(consolidation, :completion_percentage)),
        start_date: Map.get(consolidation, :start_date),
        target_completion: Map.get(consolidation, :target_completion_date),
        integration_lead: Map.get(consolidation, :integration_lead, "Unassigned"),
        risk_level: humanize_atom(Map.get(consolidation, :risk_level, :medium))
      }
    end)
  end

  defp format_consolidations_list(_), do: []

  defp format_consolidation_performance(nil), do: %{status: :no_data}

  defp format_consolidation_performance(performance) when is_map(performance) do
    %{
      total_deals: Map.get(performance, :total_deals, 0),
      completed_deals: Map.get(performance, :completed_deals, 0),
      active_deals: Map.get(performance, :active_deals, 0),
      total_deal_value: format_currency(Map.get(performance, :total_deal_value)),
      realized_synergies: format_currency(Map.get(performance, :realized_synergies)),
      synergy_realization_rate: format_percentage(Map.get(performance, :synergy_realization_rate)),
      average_integration_time: "#{Map.get(performance, :avg_integration_months, 0)} months",
      success_rate: format_percentage(Map.get(performance, :success_rate)),
      roi_average: format_percentage(Map.get(performance, :average_roi))
    }
  end

  defp format_consolidation_performance(performance) when is_list(performance) do
    if performance == [] do
      %{status: :no_data}
    else
      total_deals = length(performance)
      completed = Enum.count(performance, &(Map.get(&1, :status) == :completed))
      active = Enum.count(performance, &(Map.get(&1, :status) in [:in_progress, :active]))

      total_value =
        performance
        |> Enum.map(&(Map.get(&1, :deal_value) || Decimal.new(0)))
        |> Enum.reduce(Decimal.new(0), &Decimal.add/2)

      %{
        total_deals: total_deals,
        completed_deals: completed,
        active_deals: active,
        total_deal_value: format_currency(total_value),
        success_rate: format_percentage(if(total_deals > 0, do: completed / total_deals * 100, else: 0))
      }
    end
  end

  defp format_consolidation_performance(_), do: %{status: :no_data}

  defp format_consolidation_timeline(nil), do: []

  defp format_consolidation_timeline(timeline) when is_list(timeline) do
    timeline
    |> Enum.map(fn event ->
      %{
        id: Map.get(event, :id),
        date: Map.get(event, :event_date, Map.get(event, :date)),
        milestone: Map.get(event, :milestone, Map.get(event, :event_name, "Unknown")),
        status: humanize_atom(Map.get(event, :status, :pending)),
        description: Map.get(event, :description, ""),
        responsible_party: Map.get(event, :responsible_party, ""),
        completion_date: Map.get(event, :actual_completion_date),
        dependencies: Map.get(event, :dependencies, []),
        risk_flags: Map.get(event, :risk_flags, [])
      }
    end)
    |> Enum.sort_by(& &1.date)
  end

  defp format_consolidation_timeline(_), do: []

  # Summary Formatting Functions

  defp format_risk_summary(nil), do: %{status: :no_data, total_risks: 0}

  defp format_risk_summary(risks) when is_list(risks) do
    if risks == [] do
      %{status: :no_data, total_risks: 0}
    else
      total = length(risks)
      high_risks = Enum.count(risks, &(Map.get(&1, :risk_level) in [:high, :critical]))
      avg_score = calculate_avg_score(risks)

      %{
        total_risks: total,
        high_risk_count: high_risks,
        average_score: avg_score,
        status:
          cond do
            high_risks > 5 -> :critical
            high_risks > 2 -> :elevated
            avg_score < 50 -> :moderate
            true -> :healthy
          end,
        trend: Map.get(List.first(risks), :trend, :stable)
      }
    end
  end

  defp format_risk_summary(risks) when is_map(risks) do
    %{
      total_risks: Map.get(risks, :total_count, 0),
      high_risk_count: Map.get(risks, :high_risk_count, 0),
      average_score: format_score(Map.get(risks, :average_score)),
      status: humanize_atom(Map.get(risks, :overall_status, :healthy))
    }
  end

  defp format_risk_summary(_), do: %{status: :no_data, total_risks: 0}

  defp format_market_summary(nil), do: %{status: :no_data}

  defp format_market_summary(market_data) when is_map(market_data) do
    %{
      market_position: humanize_atom(Map.get(market_data, :market_position, :unknown)),
      market_share: format_percentage(Map.get(market_data, :market_share)),
      growth_rate: format_percentage(Map.get(market_data, :growth_rate)),
      competitive_index: format_score(Map.get(market_data, :competitive_index)),
      trend: Map.get(market_data, :trend, :stable)
    }
  end

  defp format_market_summary(market_data) when is_list(market_data) do
    case market_data do
      [first | _] -> format_market_summary(first)
      [] -> %{status: :no_data}
    end
  end

  defp format_market_summary(_), do: %{status: :no_data}

  defp format_dependencies_summary(nil), do: %{status: :no_data, total: 0}

  defp format_dependencies_summary(deps) when is_list(deps) do
    if deps == [] do
      %{status: :no_data, total: 0}
    else
      total = length(deps)
      critical = Enum.count(deps, &(Map.get(&1, :criticality_level) == :critical))
      at_risk = Enum.count(deps, &(Map.get(&1, :health_score, 100) < 70))

      %{
        total: total,
        critical_count: critical,
        at_risk_count: at_risk,
        healthy_count: total - at_risk,
        status:
          cond do
            critical > 3 -> :critical
            at_risk > total / 2 -> :elevated
            at_risk > 0 -> :moderate
            true -> :healthy
          end
      }
    end
  end

  defp format_dependencies_summary(deps) when is_map(deps) do
    %{
      total: Map.get(deps, :total_count, 0),
      critical_count: Map.get(deps, :critical_count, 0),
      at_risk_count: Map.get(deps, :at_risk_count, 0),
      healthy_count: Map.get(deps, :healthy_count, 0),
      status: humanize_atom(Map.get(deps, :overall_status, :healthy))
    }
  end

  defp format_dependencies_summary(_), do: %{status: :no_data, total: 0}

  defp format_consolidation_summary(nil), do: %{status: :no_data, total: 0}

  defp format_consolidation_summary(consolidations) when is_list(consolidations) do
    if consolidations == [] do
      %{status: :no_data, total: 0}
    else
      total = length(consolidations)
      active = Enum.count(consolidations, &(Map.get(&1, :status) in [:active, :in_progress]))
      completed = Enum.count(consolidations, &(Map.get(&1, :status) == :completed))

      total_value =
        consolidations
        |> Enum.map(&(Map.get(&1, :deal_value) || Decimal.new(0)))
        |> Enum.reduce(Decimal.new(0), &Decimal.add/2)

      %{
        total: total,
        active_count: active,
        completed_count: completed,
        pending_count: total - active - completed,
        total_value: format_currency(total_value),
        status: if(active > 0, do: :active, else: :idle)
      }
    end
  end

  defp format_consolidation_summary(consolidations) when is_map(consolidations) do
    %{
      total: Map.get(consolidations, :total_count, 0),
      active_count: Map.get(consolidations, :active_count, 0),
      completed_count: Map.get(consolidations, :completed_count, 0),
      total_value: format_currency(Map.get(consolidations, :total_value)),
      status: humanize_atom(Map.get(consolidations, :overall_status, :idle))
    }
  end

  defp format_consolidation_summary(_), do: %{status: :no_data, total: 0}

  # Chart Data Generation Functions

  defp generate_market_chart_data(nil, _), do: %{labels: [], datasets: []}
  defp generate_market_chart_data(_, nil), do: %{labels: [], datasets: []}

  defp generate_market_chart_data(positioning, trends) do
    # Generate market position chart
    position_data =
      if is_map(positioning) do
        %{
          market_share: Map.get(positioning, :market_share) || 0,
          competitive_index: Map.get(positioning, :competitive_index) || 0,
          brand_strength: Map.get(positioning, :brand_strength) || 0
        }
      else
        %{market_share: 0, competitive_index: 0, brand_strength: 0}
      end

    # Generate trends data
    trend_labels = if is_list(trends), do: Enum.map(trends, &Map.get(&1, :period, "")), else: []
    trend_data = if is_list(trends), do: Enum.map(trends, &(Map.get(&1, :market_share) || 0)), else: []

    %{
      position: %{
        labels: ["Market Share", "Competitive Index", "Brand Strength"],
        datasets: [
          %{
            label: "Current Position",
            data: [position_data.market_share, position_data.competitive_index, position_data.brand_strength],
            backgroundColor: ["#3b82f6", "#10b981", "#f59e0b"]
          }
        ]
      },
      trends: %{
        labels: trend_labels,
        datasets: [
          %{
            label: "Market Share Trend",
            data: trend_data,
            borderColor: "rgb(59, 130, 246)",
            backgroundColor: "rgba(59, 130, 246, 0.1)",
            fill: true,
            tension: 0.4
          }
        ]
      }
    }
  end

  defp generate_dependencies_chart_data(nil), do: %{labels: [], datasets: []}

  defp generate_dependencies_chart_data(health_overview) when is_map(health_overview) do
    healthy = Map.get(health_overview, :healthy_count, 0)
    at_risk = Map.get(health_overview, :at_risk_count, 0)
    critical = Map.get(health_overview, :critical_count, 0)

    %{
      labels: ["Healthy", "At Risk", "Critical"],
      datasets: [
        %{
          label: "Dependency Health Distribution",
          data: [healthy, at_risk, critical],
          backgroundColor: ["#10b981", "#f59e0b", "#ef4444"]
        }
      ]
    }
  end

  defp generate_dependencies_chart_data(health_overview) when is_list(health_overview) do
    # Aggregate from list
    chart_data = format_dependency_health(health_overview)
    generate_dependencies_chart_data(chart_data)
  end

  defp generate_dependencies_chart_data(_), do: %{labels: [], datasets: []}

  defp generate_consolidation_chart_data(nil), do: %{labels: [], datasets: []}

  defp generate_consolidation_chart_data(performance) when is_map(performance) do
    completed = Map.get(performance, :completed_deals, 0)
    active = Map.get(performance, :active_deals, 0)
    pending = Map.get(performance, :total_deals, 0) - completed - active

    %{
      status_distribution: %{
        labels: ["Completed", "Active", "Pending"],
        datasets: [
          %{
            label: "Consolidation Status",
            data: [completed, active, max(pending, 0)],
            backgroundColor: ["#10b981", "#3b82f6", "#9ca3af"]
          }
        ]
      },
      performance_metrics: %{
        synergy_realization: Map.get(performance, :synergy_realization_rate, 0),
        success_rate: Map.get(performance, :success_rate, 0),
        average_roi: Map.get(performance, :average_roi, 0)
      }
    }
  end

  defp generate_consolidation_chart_data(performance) when is_list(performance) do
    chart_data = format_consolidation_performance(performance)
    generate_consolidation_chart_data(chart_data)
  end

  defp generate_consolidation_chart_data(_), do: %{labels: [], datasets: []}
end
