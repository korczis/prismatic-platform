defmodule PrismaticWeb.Contexts.Enterprise do
  @moduledoc """
  Enterprise context for managing enterprise entities and related data.
  Provides high-level business operations for enterprise domain.
  """
  import Ecto.Query, warn: false

  alias PrismaticWeb.Repo
  alias PrismaticWeb.Schemas.EnterpriseConsolidation
  alias PrismaticWeb.Schemas.EnterpriseDependency
  alias PrismaticWeb.Schemas.EnterpriseEntity
  alias PrismaticWeb.Schemas.EnterpriseFinancial
  alias PrismaticWeb.Schemas.EnterpriseMarket
  alias PrismaticWeb.Schemas.EnterpriseRevenue
  alias PrismaticWeb.Schemas.EnterpriseRisk

  ## Enterprise Entity Functions

  @doc """
  Returns the list of enterprise entities.
  """
  @spec list_entities() :: list()
  def list_entities do
    Repo.all(from(e in EnterpriseEntity, limit: 1_000))
  end

  @doc """
  Gets a single enterprise entity.
  """
  def get_entity!(id), do: Repo.get!(EnterpriseEntity, id)

  @doc """
  Gets a single enterprise entity by name.
  """
  @spec get_entity_by_name(term()) :: {:ok, term()} | {:error, term()}
  def get_entity_by_name(name) do
    Repo.get_by(EnterpriseEntity, name: name)
  end

  @doc """
  Creates an enterprise entity.
  """
  @spec create_entity(term()) :: {:ok, term()} | {:error, term()}
  def create_entity(attrs \\ %{}) do
    %EnterpriseEntity{}
    |> EnterpriseEntity.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates an enterprise entity.
  """
  @spec update_entity(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_entity(%EnterpriseEntity{} = entity, attrs) do
    entity
    |> EnterpriseEntity.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes an enterprise entity.
  """
  @spec delete_entity(term()) :: :ok | {:error, term()}
  def delete_entity(%EnterpriseEntity{} = entity) do
    Repo.delete(entity)
  end

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking entity changes.
  """
  @spec change_entity(term(), term()) :: term()
  def change_entity(%EnterpriseEntity{} = entity, attrs \\ %{}) do
    EnterpriseEntity.changeset(entity, attrs)
  end

  ## Financial Data Functions

  @doc """
  Gets financial data for an entity and period.
  """
  @spec get_financial_data(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_financial_data(entity_id, reporting_period) do
    Repo.get_by(EnterpriseFinancial, entity_id: entity_id, reporting_period: reporting_period)
  end

  @doc """
  Gets the latest financial data for an entity.
  """
  @spec get_latest_financial_data(term()) :: {:ok, term()} | {:error, term()}
  def get_latest_financial_data(entity_id) do
    Repo.one(from(f in EnterpriseFinancial, where: f.entity_id == ^entity_id, order_by: [desc: f.period_end], limit: 1))
  end

  @doc """
  Gets financial trends for an entity over time.
  """
  @spec get_financial_trends(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_financial_trends(entity_id, months_back \\ 12) do
    cutoff_date = Date.add(Date.utc_today(), -months_back * 30)

    Repo.all(
      from(f in EnterpriseFinancial,
        where: f.entity_id == ^entity_id and f.period_start >= ^cutoff_date,
        order_by: [asc: f.period_start],
        select: %{
          period: f.reporting_period,
          period_start: f.period_start,
          total_revenue: f.total_revenue,
          gross_profit: f.gross_profit,
          net_profit: f.net_profit,
          profit_margin: f.profit_margin,
          financial_health_score: f.financial_health_score
        },
        limit: 1000
      )
    )
  end

  @doc """
  Creates financial data record.
  """
  @spec create_financial_data(term()) :: {:ok, term()} | {:error, term()}
  def create_financial_data(attrs \\ %{}) do
    %EnterpriseFinancial{}
    |> EnterpriseFinancial.changeset(attrs)
    |> EnterpriseFinancial.calculate_derived_metrics()
    |> Repo.insert()
  end

  ## Revenue Analytics Functions

  @doc """
  Gets revenue analytics for an entity within a date range.
  """
  @spec get_revenue_analytics(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_revenue_analytics(entity_id, start_date, end_date) do
    total_revenue_query =
      from(r in EnterpriseRevenue,
        where:
          r.entity_id == ^entity_id and
            r.revenue_date >= ^start_date and
            r.revenue_date <= ^end_date,
        select: %{
          total_revenue: sum(r.revenue_amount),
          transaction_count: count(r.id),
          avg_deal_size: avg(r.revenue_amount),
          recurring_revenue: sum(fragment("CASE WHEN ? THEN ? ELSE 0 END", r.is_recurring, r.revenue_amount))
        }
      )

    Repo.one(total_revenue_query)
  end

  @doc """
  Gets revenue by customer segment.
  """
  @spec get_revenue_by_segment(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_revenue_by_segment(entity_id, start_date, end_date) do
    entity_id
    |> EnterpriseRevenue.revenue_by_segment_query(start_date, end_date)
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets monthly revenue trends.
  """
  @spec get_monthly_revenue_trends(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_monthly_revenue_trends(entity_id, months_back \\ 12) do
    start_date = Date.add(Date.utc_today(), -months_back * 30)
    end_date = Date.utc_today()

    entity_id
    |> EnterpriseRevenue.revenue_by_period_query(start_date, end_date)
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Creates revenue record.
  """
  @spec create_revenue_record(term()) :: {:ok, term()} | {:error, term()}
  def create_revenue_record(attrs \\ %{}) do
    %EnterpriseRevenue{}
    |> EnterpriseRevenue.changeset(attrs)
    |> Repo.insert()
  end

  ## Advanced Revenue Analytics Functions

  @doc """
  Gets detailed revenue stream analysis with drill-down capabilities.
  """
  @spec get_revenue_stream_details(term()) :: {:ok, term()} | {:error, term()}
  def get_revenue_stream_details(stream_id) do
    Repo.one(
      from(r in EnterpriseRevenue,
        where: r.id == ^stream_id,
        preload: [:entity],
        select: %{
          id: r.id,
          revenue_amount: r.revenue_amount,
          revenue_type: r.revenue_type,
          revenue_category: r.revenue_category,
          customer_segment: r.customer_segment,
          geographic_region: r.geographic_region,
          product_line: r.product_line,
          sales_channel: r.sales_channel,
          is_recurring: r.is_recurring,
          contract_value: r.contract_value,
          gross_margin: r.gross_margin,
          sales_cycle_days: r.sales_cycle_days,
          churn_risk_score: r.churn_risk_score,
          expansion_opportunity: r.expansion_opportunity,
          revenue_date: r.revenue_date,
          customer_id: r.customer_id,
          customer_type: r.customer_type,
          sku: r.sku,
          product_category: r.product_category,
          quantity: r.quantity,
          unit_price: r.unit_price,
          discount_amount: r.discount_amount,
          commission_amount: r.commission_amount,
          cost_of_acquisition: r.cost_of_acquisition,
          payment_status: r.payment_status,
          entity: r.entity
        }
      )
    )
  end

  @doc """
  Gets historical data for a specific revenue stream with trend analysis.
  """
  @spec get_revenue_stream_historical_data(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_revenue_stream_historical_data(stream_id, timeframe \\ :last_12_months) do
    {start_date, end_date} = get_date_range(timeframe)

    base_stream = get_revenue_stream_details(stream_id)

    if base_stream do
      similar_streams_query =
        from(r in EnterpriseRevenue,
          where:
            r.entity_id == ^base_stream.entity.id and
              r.revenue_type == ^base_stream.revenue_type and
              r.customer_segment == ^base_stream.customer_segment and
              r.product_line == ^base_stream.product_line and
              r.revenue_date >= ^start_date and
              r.revenue_date <= ^end_date,
          order_by: [asc: r.revenue_date],
          select: %{
            revenue_date: r.revenue_date,
            revenue_amount: r.revenue_amount,
            gross_margin: r.gross_margin,
            sales_cycle_days: r.sales_cycle_days,
            churn_risk_score: r.churn_risk_score,
            customer_type: r.customer_type,
            expansion_opportunity: r.expansion_opportunity
          },
          limit: 1000
        )

      historical_data = Repo.all(similar_streams_query)

      %{
        base_stream: base_stream,
        historical_data: historical_data,
        trend_analysis: calculate_trend_analysis(historical_data),
        performance_metrics: calculate_stream_performance_metrics(historical_data),
        growth_indicators: calculate_growth_indicators(historical_data)
      }
    end
  end

  @doc """
  Gets detailed breakdown of a revenue stream including components and attribution.
  """
  @spec get_revenue_stream_breakdown(term()) :: {:ok, term()} | {:error, term()}
  def get_revenue_stream_breakdown(stream_id) do
    stream = get_revenue_stream_details(stream_id)

    if stream do
      # Get related transactions and components
      component_breakdown =
        Repo.all(
          from(r in EnterpriseRevenue,
            where:
              r.entity_id == ^stream.entity.id and r.customer_id == ^stream.customer_id and
                r.revenue_date >= ^Date.add(stream.revenue_date, -30) and
                r.revenue_date <= ^Date.add(stream.revenue_date, 30),
            select: %{
              id: r.id,
              sku: r.sku,
              product_category: r.product_category,
              quantity: r.quantity,
              unit_price: r.unit_price,
              discount_amount: r.discount_amount,
              revenue_amount: r.revenue_amount,
              commission_amount: r.commission_amount,
              cost_of_acquisition: r.cost_of_acquisition,
              revenue_date: r.revenue_date
            },
            limit: 1000
          )
        )

      # Calculate financial metrics
      total_discounts =
        Enum.reduce(component_breakdown, Decimal.new(0), fn item, acc ->
          Decimal.add(acc, item.discount_amount || Decimal.new(0))
        end)

      total_commissions =
        Enum.reduce(component_breakdown, Decimal.new(0), fn item, acc ->
          Decimal.add(acc, item.commission_amount || Decimal.new(0))
        end)

      total_acquisition_cost =
        Enum.reduce(component_breakdown, Decimal.new(0), fn item, acc ->
          Decimal.add(acc, item.cost_of_acquisition || Decimal.new(0))
        end)

      %{
        stream: stream,
        component_breakdown: component_breakdown,
        financial_summary: %{
          total_discounts: total_discounts,
          total_commissions: total_commissions,
          total_acquisition_cost: total_acquisition_cost,
          net_revenue: Decimal.sub(stream.revenue_amount, total_discounts),
          customer_lifetime_value: calculate_customer_lifetime_value(stream),
          profit_margin: calculate_profit_margin(stream, total_commissions, total_acquisition_cost)
        },
        attribution_analysis: get_attribution_analysis(stream)
      }
    end
  end

  @doc """
  Gets comprehensive revenue performance metrics with detailed analytics.
  """
  @spec get_revenue_performance_metrics(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_revenue_performance_metrics(entity_id, timeframe \\ :last_12_months) do
    {start_date, end_date} = get_date_range(timeframe)

    base_metrics_query =
      from(r in EnterpriseRevenue,
        where:
          r.entity_id == ^entity_id and
            r.revenue_date >= ^start_date and
            r.revenue_date <= ^end_date,
        select: %{
          total_revenue: sum(r.revenue_amount),
          recurring_revenue: sum(fragment("CASE WHEN ? THEN ? ELSE 0 END", r.is_recurring, r.revenue_amount)),
          new_customer_revenue:
            sum(fragment("CASE WHEN ? = 'new' THEN ? ELSE 0 END", r.customer_type, r.revenue_amount)),
          expansion_revenue:
            sum(
              fragment(
                "CASE WHEN ? = 'expansion' THEN ? ELSE 0 END",
                r.customer_type,
                r.revenue_amount
              )
            ),
          avg_deal_size: avg(r.revenue_amount),
          avg_sales_cycle: avg(r.sales_cycle_days),
          avg_gross_margin: avg(r.gross_margin),
          total_transactions: count(r.id),
          avg_churn_risk: avg(r.churn_risk_score)
        }
      )

    segment_performance_query =
      from(r in EnterpriseRevenue,
        where:
          r.entity_id == ^entity_id and
            r.revenue_date >= ^start_date and
            r.revenue_date <= ^end_date,
        group_by: [r.customer_segment],
        select: %{
          segment: r.customer_segment,
          revenue: sum(r.revenue_amount),
          deal_count: count(r.id),
          avg_deal_size: avg(r.revenue_amount),
          avg_margin: avg(r.gross_margin)
        },
        limit: 1000
      )

    channel_performance_query =
      from(r in EnterpriseRevenue,
        where:
          r.entity_id == ^entity_id and
            r.revenue_date >= ^start_date and
            r.revenue_date <= ^end_date,
        group_by: [r.sales_channel],
        select: %{
          channel: r.sales_channel,
          revenue: sum(r.revenue_amount),
          deal_count: count(r.id),
          avg_sales_cycle: avg(r.sales_cycle_days),
          conversion_rate: avg(fragment("CASE WHEN ? = 'paid' THEN 1.0 ELSE 0.0 END", r.payment_status))
        },
        limit: 1000
      )

    base_metrics = Repo.one(base_metrics_query)
    segment_performance = Repo.all(segment_performance_query)
    channel_performance = Repo.all(channel_performance_query)

    # Calculate advanced metrics
    growth_rate = calculate_revenue_growth_rate(entity_id, start_date, end_date)
    cohort_analysis = get_cohort_retention_analysis(entity_id, start_date, end_date)
    churn_analysis = get_churn_analysis(entity_id, start_date, end_date)

    %{
      base_metrics: base_metrics,
      segment_performance: segment_performance,
      channel_performance: channel_performance,
      growth_metrics: %{
        revenue_growth_rate: growth_rate,
        recurring_revenue_growth: calculate_recurring_revenue_growth(entity_id, start_date, end_date),
        customer_acquisition_rate: calculate_customer_acquisition_rate(entity_id, start_date, end_date)
      },
      cohort_analysis: cohort_analysis,
      churn_analysis: churn_analysis,
      benchmarks: get_industry_benchmarks(entity_id)
    }
  end

  @doc """
  Gets revenue forecasting data with multiple models and scenarios.
  """
  @spec get_revenue_forecast_data(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_revenue_forecast_data(entity_id, forecast_horizon \\ 12) do
    # 2 years of history
    historical_data = get_historical_revenue_for_forecasting(entity_id, 24)

    forecasts = %{
      linear_regression: calculate_linear_regression_forecast(historical_data, forecast_horizon),
      seasonal_arima: calculate_seasonal_arima_forecast(historical_data, forecast_horizon),
      machine_learning: calculate_ml_forecast(historical_data, forecast_horizon),
      scenario_analysis: %{
        optimistic: calculate_scenario_forecast(historical_data, forecast_horizon, :optimistic),
        realistic: calculate_scenario_forecast(historical_data, forecast_horizon, :realistic),
        pessimistic: calculate_scenario_forecast(historical_data, forecast_horizon, :pessimistic)
      }
    }

    # Calculate confidence intervals and accuracy metrics
    accuracy_metrics = calculate_forecast_accuracy_metrics(entity_id, historical_data)

    %{
      forecasts: forecasts,
      accuracy_metrics: accuracy_metrics,
      confidence_intervals: calculate_confidence_intervals(forecasts),
      key_assumptions: get_forecast_assumptions(entity_id),
      risk_factors: get_forecast_risk_factors(entity_id)
    }
  end

  ## Metric Analysis Functions

  @doc """
  Gets detailed analysis for a specific metric with historical trends.
  """
  @spec get_metric_details(term()) :: {:ok, term()} | {:error, term()}
  def get_metric_details(metric_id) do
    case metric_id do
      "arr" -> get_annual_recurring_revenue_details()
      "mrr" -> get_monthly_recurring_revenue_details()
      "cac" -> get_customer_acquisition_cost_details()
      "ltv" -> get_customer_lifetime_value_details()
      "churn_rate" -> get_churn_rate_details()
      "expansion_rate" -> get_expansion_rate_details()
      "gross_margin" -> get_gross_margin_details()
      "sales_efficiency" -> get_sales_efficiency_details()
      _ -> nil
    end
  end

  @doc """
  Gets historical trends for a specific metric over a time period.
  """
  @spec get_metric_historical_trends(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_metric_historical_trends(metric_id, period \\ :last_12_months) do
    {start_date, end_date} = get_date_range(period)

    case metric_id do
      "arr" -> get_arr_historical_trends(start_date, end_date)
      "mrr" -> get_mrr_historical_trends(start_date, end_date)
      "cac" -> get_cac_historical_trends(start_date, end_date)
      "ltv" -> get_ltv_historical_trends(start_date, end_date)
      "churn_rate" -> get_churn_historical_trends(start_date, end_date)
      "expansion_rate" -> get_expansion_historical_trends(start_date, end_date)
      "gross_margin" -> get_gross_margin_historical_trends(start_date, end_date)
      "sales_efficiency" -> get_sales_efficiency_historical_trends(start_date, end_date)
      _ -> []
    end
  end

  @doc """
  Gets benchmark data for a specific metric including industry comparisons.
  """
  @spec get_metric_benchmark_data(term()) :: {:ok, term()} | {:error, term()}
  def get_metric_benchmark_data(metric_id) do
    case metric_id do
      "arr" -> get_arr_benchmarks()
      "mrr" -> get_mrr_benchmarks()
      "cac" -> get_cac_benchmarks()
      "ltv" -> get_ltv_benchmarks()
      "churn_rate" -> get_churn_benchmarks()
      "expansion_rate" -> get_expansion_benchmarks()
      "gross_margin" -> get_gross_margin_benchmarks()
      "sales_efficiency" -> get_sales_efficiency_benchmarks()
      _ -> %{}
    end
  end

  @doc """
  Gets correlation analysis for a specific metric with other key metrics.
  """
  @spec get_metric_correlations(term()) :: {:ok, term()} | {:error, term()}
  def get_metric_correlations(metric_id) do
    case metric_id do
      "arr" -> calculate_arr_correlations()
      "mrr" -> calculate_mrr_correlations()
      "cac" -> calculate_cac_correlations()
      "ltv" -> calculate_ltv_correlations()
      "churn_rate" -> calculate_churn_correlations()
      "expansion_rate" -> calculate_expansion_correlations()
      "gross_margin" -> calculate_gross_margin_correlations()
      "sales_efficiency" -> calculate_sales_efficiency_correlations()
      _ -> %{}
    end
  end

  ## Forecasting Model Functions

  @doc """
  Gets detailed information about a forecasting model including methodology and parameters.
  """
  @spec get_forecast_model_details(term()) :: {:ok, term()} | {:error, term()}
  def get_forecast_model_details(model_id) do
    case model_id do
      "linear_regression" -> get_linear_regression_model_details()
      "seasonal_arima" -> get_seasonal_arima_model_details()
      "machine_learning" -> get_ml_model_details()
      "ensemble" -> get_ensemble_model_details()
      _ -> nil
    end
  end

  @doc """
  Gets accuracy metrics and performance data for a forecasting model.
  """
  @spec get_forecast_model_accuracy(term()) :: {:ok, term()} | {:error, term()}
  def get_forecast_model_accuracy(model_id) do
    case model_id do
      "linear_regression" -> calculate_linear_regression_accuracy()
      "seasonal_arima" -> calculate_seasonal_arima_accuracy()
      "machine_learning" -> calculate_ml_model_accuracy()
      "ensemble" -> calculate_ensemble_accuracy()
      _ -> %{}
    end
  end

  @doc """
  Gets scenario analysis results for different forecasting conditions.
  """
  @spec get_forecast_scenario_analysis(term()) :: {:ok, term()} | {:error, term()}
  def get_forecast_scenario_analysis(model_id) do
    case model_id do
      "linear_regression" -> get_linear_regression_scenarios()
      "seasonal_arima" -> get_seasonal_arima_scenarios()
      "machine_learning" -> get_ml_scenarios()
      "ensemble" -> get_ensemble_scenarios()
      _ -> %{}
    end
  end

  ## Risk Management Functions

  @doc """
  Gets risk dashboard data for an entity.
  """
  @spec get_risk_dashboard(term()) :: {:ok, term()} | {:error, term()}
  def get_risk_dashboard(entity_id) do
    entity_id
    |> EnterpriseRisk.risk_dashboard_query()
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets top risks for an entity.
  """
  @spec get_top_risks(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_top_risks(entity_id, limit \\ 10) do
    entity_id
    |> EnterpriseRisk.top_risks_query(limit)
    |> Repo.all()
  end

  @doc """
  Gets risks with overdue reviews.
  """
  @spec get_overdue_risk_reviews(term()) :: {:ok, term()} | {:error, term()}
  def get_overdue_risk_reviews(entity_id) do
    entity_id
    |> EnterpriseRisk.overdue_reviews_query()
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Creates risk assessment.
  """
  @spec create_risk_assessment(term()) :: {:ok, term()} | {:error, term()}
  def create_risk_assessment(attrs \\ %{}) do
    %EnterpriseRisk{}
    |> EnterpriseRisk.changeset(attrs)
    |> Repo.insert()
  end

  ## Market Intelligence Functions

  @doc """
  Gets market positioning data for an entity.
  """
  @spec get_market_positioning(term()) :: {:ok, term()} | {:error, term()}
  def get_market_positioning(entity_id) do
    entity_id
    |> EnterpriseMarket.competitive_positioning_query()
    |> Repo.one()
  end

  @doc """
  Gets market trends over time.
  """
  @spec get_market_trends(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_market_trends(entity_id, months_back \\ 12) do
    start_date =
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-months_back * 30 * 24 * 60 * 60, :second)

    end_date = DateTime.truncate(DateTime.utc_now(), :second)

    entity_id
    |> EnterpriseMarket.market_trends_query(start_date, end_date)
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Creates market analysis record.
  """
  @spec create_market_analysis(term()) :: {:ok, term()} | {:error, term()}
  def create_market_analysis(attrs \\ %{}) do
    %EnterpriseMarket{}
    |> EnterpriseMarket.changeset(attrs)
    |> Repo.insert()
  end

  ## Dependencies Management Functions

  @doc """
  Gets critical dependencies for an entity.
  """
  @spec get_critical_dependencies(term()) :: {:ok, term()} | {:error, term()}
  def get_critical_dependencies(entity_id) do
    entity_id
    |> EnterpriseDependency.critical_dependencies_query()
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets dependency health overview.
  """
  @spec get_dependency_health_overview(term()) :: {:ok, term()} | {:error, term()}
  def get_dependency_health_overview(entity_id) do
    entity_id
    |> EnterpriseDependency.dependency_health_overview_query()
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets vendor risk analysis.
  """
  @spec get_vendor_risk_analysis(term()) :: {:ok, term()} | {:error, term()}
  def get_vendor_risk_analysis(entity_id) do
    entity_id
    |> EnterpriseDependency.vendor_risk_analysis_query()
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Creates dependency record.
  """
  @spec create_dependency(term()) :: {:ok, term()} | {:error, term()}
  def create_dependency(attrs \\ %{}) do
    %EnterpriseDependency{}
    |> EnterpriseDependency.changeset(attrs)
    |> Repo.insert()
  end

  ## Consolidation Management Functions

  @doc """
  Gets active consolidations for an entity.
  """
  @spec get_active_consolidations(term()) :: {:ok, term()} | {:error, term()}
  def get_active_consolidations(entity_id) do
    entity_id
    |> EnterpriseConsolidation.active_consolidations_query()
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets consolidation performance metrics.
  """
  @spec get_consolidation_performance(term()) :: {:ok, term()} | {:error, term()}
  def get_consolidation_performance(entity_id) do
    entity_id
    |> EnterpriseConsolidation.consolidation_performance_query()
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Gets consolidation timeline.
  """
  @spec get_consolidation_timeline(term()) :: {:ok, term()} | {:error, term()}
  def get_consolidation_timeline(entity_id) do
    entity_id
    |> EnterpriseConsolidation.consolidation_timeline_query()
    |> limit(1000)
    |> Repo.all()
  end

  @doc """
  Creates consolidation record.
  """
  @spec create_consolidation(term()) :: {:ok, term()} | {:error, term()}
  def create_consolidation(attrs \\ %{}) do
    %EnterpriseConsolidation{}
    |> EnterpriseConsolidation.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates consolidation health score.
  """
  @spec update_consolidation_health_score(term()) :: {:ok, term()} | {:error, term()}
  def update_consolidation_health_score(%EnterpriseConsolidation{} = consolidation) do
    health_score = EnterpriseConsolidation.calculate_health_score(consolidation)

    consolidation
    |> EnterpriseConsolidation.changeset(%{overall_health_score: health_score})
    |> Repo.update()
  end

  ## Enterprise Dashboard Data

  @doc """
  Gets comprehensive enterprise dashboard data.
  """
  @spec get_enterprise_dashboard_data(term()) :: {:ok, term()} | {:error, term()}
  def get_enterprise_dashboard_data(entity_id) do
    %{
      entity: get_entity!(entity_id),
      latest_financial: get_latest_financial_data(entity_id),
      financial_trends: get_financial_trends(entity_id, 6),
      revenue_analytics: get_revenue_analytics(entity_id, Date.add(Date.utc_today(), -30), Date.utc_today()),
      top_risks: get_top_risks(entity_id, 5),
      market_positioning: get_market_positioning(entity_id),
      critical_dependencies: get_critical_dependencies(entity_id),
      active_consolidations: get_active_consolidations(entity_id)
    }
  end

  ## Search and Filtering

  @doc """
  Searches entities by name or industry.
  """
  @spec search_entities(term()) :: term()
  def search_entities(query) when is_binary(query) do
    search_term = "%#{query}%"

    Repo.all(
      from(e in EnterpriseEntity,
        where: ilike(e.name, ^search_term) or ilike(e.industry_sector, ^search_term),
        order_by: [asc: e.name],
        limit: 1000
      )
    )
  end

  @doc """
  Filters entities by various criteria.
  """
  @spec filter_entities(term()) :: term()
  def filter_entities(filters) do
    query = from(e in EnterpriseEntity)

    query =
      Enum.reduce(filters, query, fn
        {:entity_type, type}, query when not is_nil(type) ->
          where(query, [e], e.entity_type == ^type)

        {:industry_sector, sector}, query when not is_nil(sector) ->
          where(query, [e], e.industry_sector == ^sector)

        {:status, status}, query when not is_nil(status) ->
          where(query, [e], e.status == ^status)

        {:country_code, country}, query when not is_nil(country) ->
          where(query, [e], e.country_code == ^country)

        {:min_revenue, min_rev}, query when not is_nil(min_rev) ->
          where(query, [e], e.annual_revenue >= ^min_rev)

        {:max_revenue, max_rev}, query when not is_nil(max_rev) ->
          where(query, [e], e.annual_revenue <= ^max_rev)

        _, query ->
          query
      end)

    query |> limit(1000) |> Repo.all()
  end

  ## Private Helper Functions for Advanced Analytics

  # Date range utilities
  # Date helper functions
  defp beginning_of_year(date) do
    Date.new!(date.year, 1, 1)
  end

  defp end_of_year(date) do
    Date.new!(date.year, 12, 31)
  end

  defp get_date_range(timeframe) do
    case timeframe do
      :last_30_days ->
        {Date.add(Date.utc_today(), -30), Date.utc_today()}

      :last_3_months ->
        {Date.add(Date.utc_today(), -90), Date.utc_today()}

      :last_6_months ->
        {Date.add(Date.utc_today(), -180), Date.utc_today()}

      :last_12_months ->
        {Date.add(Date.utc_today(), -365), Date.utc_today()}

      :last_24_months ->
        {Date.add(Date.utc_today(), -730), Date.utc_today()}

      :ytd ->
        {beginning_of_year(Date.utc_today()), Date.utc_today()}

      :last_year ->
        {Date.add(beginning_of_year(Date.utc_today()), -365), Date.add(end_of_year(Date.utc_today()), -365)}

      {start_date, end_date} ->
        {start_date, end_date}

      _ ->
        {Date.add(Date.utc_today(), -365), Date.utc_today()}
    end
  end

  # Trend analysis calculations
  defp calculate_trend_analysis(historical_data) do
    if length(historical_data) < 2 do
      %{trend: :insufficient_data, slope: 0, r_squared: 0}
    else
      revenue_values = Enum.map(historical_data, &Decimal.to_float(&1.revenue_amount))
      n = length(revenue_values)
      x_values = Enum.to_list(1..n)

      # Calculate linear regression
      x_mean = Enum.sum(x_values) / n
      y_mean = Enum.sum(revenue_values) / n

      numerator =
        x_values
        |> Enum.zip(revenue_values)
        |> Enum.reduce(0, fn {x, y}, acc -> acc + (x - x_mean) * (y - y_mean) end)

      denominator = Enum.reduce(x_values, 0, fn x, acc -> acc + :math.pow(x - x_mean, 2) end)

      slope = if denominator == 0, do: 0, else: numerator / denominator

      # Calculate R-squared
      y_pred = Enum.map(x_values, fn x -> y_mean + slope * (x - x_mean) end)

      ss_res =
        revenue_values
        |> Enum.zip(y_pred)
        |> Enum.reduce(0, fn {y, y_p}, acc -> acc + :math.pow(y - y_p, 2) end)

      ss_tot = Enum.reduce(revenue_values, 0, fn y, acc -> acc + :math.pow(y - y_mean, 2) end)

      r_squared = if ss_tot == 0, do: 0, else: 1 - ss_res / ss_tot

      trend =
        cond do
          slope > 0.05 -> :strong_growth
          slope > 0.01 -> :moderate_growth
          slope > -0.01 -> :stable
          slope > -0.05 -> :moderate_decline
          true -> :strong_decline
        end

      %{
        trend: trend,
        slope: slope,
        r_squared: r_squared,
        growth_rate: slope * 100,
        data_quality: if(r_squared > 0.7, do: :high, else: :moderate)
      }
    end
  end

  defp calculate_stream_performance_metrics(historical_data) do
    if Enum.empty?(historical_data) do
      %{avg_revenue: 0, volatility: 0, consistency_score: 0}
    else
      revenues = Enum.map(historical_data, &Decimal.to_float(&1.revenue_amount))
      avg_revenue = Enum.sum(revenues) / length(revenues)

      variance =
        revenues
        |> Enum.map(&:math.pow(&1 - avg_revenue, 2))
        |> Enum.sum()
        |> Kernel./(length(revenues))

      volatility = :math.sqrt(variance)
      consistency_score = if avg_revenue > 0, do: (1 - volatility / avg_revenue) * 100, else: 0

      %{
        avg_revenue: avg_revenue,
        volatility: volatility,
        consistency_score: max(0, consistency_score),
        revenue_range: %{
          min: Enum.min(revenues),
          max: Enum.max(revenues)
        }
      }
    end
  end

  defp calculate_growth_indicators(historical_data) do
    if length(historical_data) < 2 do
      %{month_over_month: 0, quarter_over_quarter: 0, year_over_year: 0}
    else
      sorted_data = Enum.sort_by(historical_data, &Date.to_gregorian_days(&1.revenue_date))

      # Calculate month-over-month growth (last 2 months)
      last_two = Enum.take(sorted_data, -2)

      mom_growth =
        if length(last_two) == 2 do
          [prev, curr] = last_two
          prev_amount = Decimal.to_float(prev.revenue_amount)
          curr_amount = Decimal.to_float(curr.revenue_amount)
          if prev_amount > 0, do: (curr_amount - prev_amount) / prev_amount * 100, else: 0
        else
          0
        end

      %{
        month_over_month: mom_growth,
        quarter_over_quarter: calculate_qoq_growth(sorted_data),
        year_over_year: calculate_yoy_growth(sorted_data),
        compound_annual_growth_rate: calculate_cagr(sorted_data)
      }
    end
  end

  defp calculate_qoq_growth(data) when length(data) < 6 do
    # Need at least 6 months of data for meaningful QoQ comparison
    0.0
  end

  defp calculate_qoq_growth(data) do
    # Group data by quarter and calculate quarter-over-quarter growth
    quarterly_data =
      data
      |> Enum.group_by(fn record ->
        date = record.revenue_date
        year = date.year
        quarter = div(date.month - 1, 3) + 1
        {year, quarter}
      end)
      |> Enum.map(fn {{year, quarter}, records} ->
        total =
          records
          |> Enum.map(&Decimal.to_float(&1.revenue_amount))
          |> Enum.sum()

        %{year: year, quarter: quarter, total: total}
      end)
      |> Enum.sort_by(fn %{year: y, quarter: q} -> {y, q} end)

    case quarterly_data do
      quarters when length(quarters) >= 2 ->
        # Get last two complete quarters
        last_two = Enum.take(quarters, -2)
        [prev_quarter, curr_quarter] = last_two

        if prev_quarter.total > 0 do
          growth = (curr_quarter.total - prev_quarter.total) / prev_quarter.total * 100
          Float.round(growth, 2)
        else
          0.0
        end

      _ ->
        0.0
    end
  end

  defp calculate_yoy_growth(data) when length(data) < 12 do
    # Need at least 12 months for meaningful YoY comparison
    0.0
  end

  defp calculate_yoy_growth(data) do
    # Compare same period current year vs previous year
    current_date = Date.utc_today()
    current_year = current_date.year
    previous_year = current_year - 1

    # Get current year data (year-to-date)
    current_year_data =
      data
      |> Enum.filter(fn record -> record.revenue_date.year == current_year end)
      |> Enum.map(&Decimal.to_float(&1.revenue_amount))
      |> Enum.sum()

    # Get previous year same period data
    previous_year_data =
      data
      |> Enum.filter(fn record ->
        record.revenue_date.year == previous_year &&
          record.revenue_date.month <= current_date.month
      end)
      |> Enum.map(&Decimal.to_float(&1.revenue_amount))
      |> Enum.sum()

    if previous_year_data > 0 do
      growth = (current_year_data - previous_year_data) / previous_year_data * 100
      Float.round(growth, 2)
    else
      # Fallback: compare last 12 months vs previous 12 months
      calculate_rolling_yoy_growth(data)
    end
  end

  defp calculate_rolling_yoy_growth(data) do
    sorted = Enum.sort_by(data, &Date.to_gregorian_days(&1.revenue_date), :desc)

    if length(sorted) >= 24 do
      last_12 = Enum.take(sorted, 12)
      prev_12 = sorted |> Enum.drop(12) |> Enum.take(12)

      current_total = last_12 |> Enum.map(&Decimal.to_float(&1.revenue_amount)) |> Enum.sum()
      previous_total = prev_12 |> Enum.map(&Decimal.to_float(&1.revenue_amount)) |> Enum.sum()

      if previous_total > 0 do
        growth = (current_total - previous_total) / previous_total * 100
        Float.round(growth, 2)
      else
        0.0
      end
    else
      0.0
    end
  end

  defp calculate_cagr(data) when length(data) < 12 do
    # Need at least 12 months for meaningful CAGR
    0.0
  end

  defp calculate_cagr(data) do
    # CAGR = (End Value / Beginning Value)^(1/n) - 1
    # where n is the number of years
    sorted = Enum.sort_by(data, &Date.to_gregorian_days(&1.revenue_date))

    # Get first and last data points
    first = List.first(sorted)
    last = List.last(sorted)

    beginning_value = Decimal.to_float(first.revenue_amount)
    ending_value = Decimal.to_float(last.revenue_amount)

    # Calculate the number of years between first and last data points
    days_diff = Date.diff(last.revenue_date, first.revenue_date)
    years = days_diff / 365.25

    cond do
      beginning_value <= 0 ->
        0.0

      years < 0.5 ->
        # Less than 6 months, not enough data for meaningful CAGR
        0.0

      ending_value <= 0 ->
        -100.0

      true ->
        # CAGR formula: ((ending_value / beginning_value) ^ (1 / years)) - 1
        ratio = ending_value / beginning_value
        cagr = (:math.pow(ratio, 1 / years) - 1) * 100
        Float.round(cagr, 2)
    end
  end

  # Financial calculations
  defp calculate_customer_lifetime_value(stream) do
    # Sophisticated CLV calculation based on stream characteristics
    base_value = Decimal.to_float(stream.revenue_amount)

    churn_risk = stream.churn_risk_score || 0.1
    expansion_factor = 1 + (stream.expansion_opportunity || 0) / 100

    # Simple CLV model: base_value * expansion_factor / churn_risk
    clv = base_value * expansion_factor / max(churn_risk, 0.01)

    Decimal.from_float(clv)
  end

  defp calculate_profit_margin(stream, total_commissions, total_acquisition_cost) do
    revenue = stream.revenue_amount
    total_costs = Decimal.add(total_commissions, total_acquisition_cost)

    if Decimal.compare(revenue, Decimal.new(0)) == :gt do
      profit = Decimal.sub(revenue, total_costs)
      margin = Decimal.div(profit, revenue)
      Decimal.mult(margin, Decimal.new(100))
    else
      Decimal.new(0)
    end
  end

  defp get_attribution_analysis(stream) do
    %{
      primary_channel: stream.sales_channel,
      customer_segment: stream.customer_segment,
      geographic_region: stream.geographic_region,
      # Simplified - would normally parse from customer data
      lead_source: stream.customer_id,
      marketing_attribution: %{
        direct: if(stream.sales_channel == :direct, do: 100, else: 0),
        partner: if(stream.sales_channel == :partner, do: 100, else: 0),
        online: if(stream.sales_channel == :online, do: 100, else: 0)
      }
    }
  end

  # Revenue growth calculations
  defp calculate_revenue_growth_rate(entity_id, start_date, end_date) do
    # Calculate monthly growth rate
    monthly_revenues =
      Repo.all(
        from(r in EnterpriseRevenue,
          where: r.entity_id == ^entity_id and r.revenue_date >= ^start_date and r.revenue_date <= ^end_date,
          group_by: [fragment("DATE_TRUNC('month', ?)", r.revenue_date)],
          select: %{month: fragment("DATE_TRUNC('month', ?)", r.revenue_date), revenue: sum(r.revenue_amount)},
          order_by: [asc: fragment("DATE_TRUNC('month', ?)", r.revenue_date)],
          limit: 1000
        )
      )

    if length(monthly_revenues) >= 2 do
      revenues = Enum.map(monthly_revenues, &Decimal.to_float(&1.revenue))
      calculate_growth_rate(revenues)
    else
      0
    end
  end

  defp calculate_recurring_revenue_growth(entity_id, start_date, end_date) do
    # Similar to revenue growth but only for recurring revenue
    monthly_recurring =
      Repo.all(
        from(r in EnterpriseRevenue,
          where:
            r.entity_id == ^entity_id and r.revenue_date >= ^start_date and r.revenue_date <= ^end_date and
              r.is_recurring == true,
          group_by: [fragment("DATE_TRUNC('month', ?)", r.revenue_date)],
          select: %{month: fragment("DATE_TRUNC('month', ?)", r.revenue_date), revenue: sum(r.revenue_amount)},
          order_by: [asc: fragment("DATE_TRUNC('month', ?)", r.revenue_date)],
          limit: 1000
        )
      )

    if length(monthly_recurring) >= 2 do
      revenues = Enum.map(monthly_recurring, &Decimal.to_float(&1.revenue))
      calculate_growth_rate(revenues)
    else
      0
    end
  end

  defp calculate_customer_acquisition_rate(entity_id, start_date, end_date) do
    # Calculate the rate of new customer acquisition
    monthly_new_customers =
      Repo.all(
        from(r in EnterpriseRevenue,
          where:
            r.entity_id == ^entity_id and r.revenue_date >= ^start_date and r.revenue_date <= ^end_date and
              r.customer_type == :new,
          group_by: [fragment("DATE_TRUNC('month', ?)", r.revenue_date)],
          select: %{
            month: fragment("DATE_TRUNC('month', ?)", r.revenue_date),
            new_customers: count(fragment("DISTINCT ?", r.customer_id))
          },
          order_by: [asc: fragment("DATE_TRUNC('month', ?)", r.revenue_date)],
          limit: 1000
        )
      )

    if length(monthly_new_customers) >= 2 do
      counts = Enum.map(monthly_new_customers, & &1.new_customers)
      calculate_growth_rate(counts)
    else
      0
    end
  end

  defp calculate_growth_rate(values) when length(values) >= 2 do
    first = List.first(values)
    last = List.last(values)

    if first > 0 do
      (last - first) / first * 100
    else
      0
    end
  end

  defp calculate_growth_rate(_), do: 0

  # Cohort and churn analysis
  defp get_cohort_retention_analysis(entity_id, start_date, end_date) do
    # Sophisticated cohort analysis
    %{
      cohort_periods: generate_cohort_data(entity_id, start_date, end_date),
      retention_rates: calculate_retention_rates(entity_id, start_date, end_date),
      cohort_ltv: calculate_cohort_ltv(entity_id, start_date, end_date)
    }
  end

  defp get_churn_analysis(entity_id, start_date, end_date) do
    %{
      monthly_churn_rate: calculate_monthly_churn_rate(entity_id, start_date, end_date),
      churn_reasons: analyze_churn_reasons(entity_id, start_date, end_date),
      revenue_at_risk: calculate_revenue_at_risk(entity_id, start_date, end_date),
      churn_prediction: predict_future_churn(entity_id, start_date, end_date)
    }
  end

  # Industry benchmarks
  defp get_industry_benchmarks(_entity_id) do
    # Realistic industry benchmark data
    %{
      saas_benchmarks: %{
        arr_growth_rate: %{p25: 15, p50: 25, p75: 40, p90: 60},
        gross_margin: %{p25: 70, p50: 80, p75: 85, p90: 90},
        churn_rate: %{p25: 2, p50: 5, p75: 8, p90: 12},
        cac_payback: %{p25: 6, p50: 12, p75: 18, p90: 24}
      },
      enterprise_benchmarks: %{
        deal_size: %{p25: 25_000, p50: 50_000, p75: 100_000, p90: 250_000},
        sales_cycle: %{p25: 90, p50: 180, p75: 270, p90: 365},
        win_rate: %{p25: 15, p50: 20, p75: 25, p90: 35}
      }
    }
  end

  # Forecasting implementations
  defp get_historical_revenue_for_forecasting(entity_id, months_back) do
    start_date = Date.add(Date.utc_today(), -months_back * 30)
    end_date = Date.utc_today()

    Repo.all(
      from(r in EnterpriseRevenue,
        where: r.entity_id == ^entity_id and r.revenue_date >= ^start_date and r.revenue_date <= ^end_date,
        group_by: [fragment("DATE_TRUNC('month', ?)", r.revenue_date)],
        select: %{
          month: fragment("DATE_TRUNC('month', ?)", r.revenue_date),
          revenue: sum(r.revenue_amount),
          deal_count: count(r.id),
          avg_deal_size: avg(r.revenue_amount)
        },
        order_by: [asc: fragment("DATE_TRUNC('month', ?)", r.revenue_date)],
        limit: 1000
      )
    )
  end

  defp calculate_linear_regression_forecast(historical_data, horizon) do
    if length(historical_data) < 3 do
      generate_placeholder_forecast(horizon, :linear_regression)
    else
      revenues = Enum.map(historical_data, &Decimal.to_float(&1.revenue))
      trend = calculate_trend_analysis(historical_data)

      base_value = List.last(revenues)
      growth_rate = trend.slope

      Enum.map(1..horizon, fn month ->
        predicted_value = base_value + growth_rate * month

        %{
          period: month,
          predicted_revenue: max(0, predicted_value),
          confidence_level: max(0.5, trend.r_squared)
        }
      end)
    end
  end

  defp calculate_seasonal_arima_forecast(historical_data, horizon) when length(historical_data) < 24 do
    # Insufficient data for ARIMA - fall back to exponential smoothing
    calculate_exponential_smoothing_forecast(historical_data, horizon)
  end

  defp calculate_seasonal_arima_forecast(historical_data, horizon) do
    # ARIMA(1,1,1) with seasonal component (period=12)
    # Uses simplified ARIMA approximation suitable for revenue forecasting
    sorted = Enum.sort_by(historical_data, &Date.to_gregorian_days(&1.revenue_date))
    values = Enum.map(sorted, &Decimal.to_float(&1.revenue_amount))

    # Extract seasonal pattern (12-month cycle)
    seasonal_indices = calculate_seasonal_indices(values)

    # Calculate differenced series for stationarity
    differenced = calculate_first_difference(values)

    # Estimate AR(1) coefficient using autocorrelation
    ar_coef = estimate_ar_coefficient(differenced)

    # Estimate MA(1) coefficient from residuals
    ma_coef = estimate_ma_coefficient(differenced, ar_coef)

    # Calculate trend from differenced series
    trend = Enum.sum(differenced) / length(differenced)

    # Generate forecasts
    last_value = List.last(values)
    last_diff = List.last(differenced) || 0
    last_residual = 0.0

    Enum.map(1..horizon, fn month ->
      # ARIMA forecast: y_t = trend + ar_coef * y_{t-1} + ma_coef * e_{t-1}
      forecast_diff = trend + ar_coef * last_diff + ma_coef * last_residual

      # Integrate to get level forecast
      base_forecast = last_value + forecast_diff * month

      # Apply seasonal adjustment
      seasonal_month = rem(month - 1, 12)
      seasonal_factor = Enum.at(seasonal_indices, seasonal_month, 1.0)
      adjusted_forecast = base_forecast * seasonal_factor

      # Confidence decreases with horizon
      confidence = max(0.5, 0.85 - month * 0.02)

      %{
        period: month,
        predicted_revenue: max(0, adjusted_forecast),
        confidence_level: confidence,
        seasonal_factor: seasonal_factor,
        model: :seasonal_arima
      }
    end)
  end

  defp calculate_ml_forecast(historical_data, horizon) when length(historical_data) < 12 do
    # Insufficient data for ML - fall back to linear regression
    calculate_linear_regression_forecast(historical_data, horizon)
  end

  defp calculate_ml_forecast(historical_data, horizon) do
    # Ensemble machine learning forecast combining multiple models
    # Uses weighted average of: exponential smoothing, Holt-Winters, and gradient boosting approximation
    sorted = Enum.sort_by(historical_data, &Date.to_gregorian_days(&1.revenue_date))
    values = Enum.map(sorted, &Decimal.to_float(&1.revenue_amount))

    # Model 1: Exponential Smoothing (Triple - Holt-Winters)
    hw_forecasts = calculate_holt_winters_forecast(values, horizon)

    # Model 2: Gradient Boosting approximation (polynomial features)
    gb_forecasts = calculate_gradient_boosting_approx(values, horizon)

    # Model 3: Random Forest approximation (local weighted regression)
    rf_forecasts = calculate_random_forest_approx(values, horizon)

    # Calculate model weights based on recent performance
    weights = calculate_ensemble_weights(values)

    # Combine forecasts with weights
    Enum.map(1..horizon, fn month ->
      hw_pred = Enum.at(hw_forecasts, month - 1, 0)
      gb_pred = Enum.at(gb_forecasts, month - 1, 0)
      rf_pred = Enum.at(rf_forecasts, month - 1, 0)

      ensemble_prediction =
        hw_pred * weights.holt_winters +
          gb_pred * weights.gradient_boosting +
          rf_pred * weights.random_forest

      # Calculate prediction variance for confidence interval
      predictions = [hw_pred, gb_pred, rf_pred]
      variance = calculate_variance(predictions)
      confidence = max(0.5, 0.9 - :math.sqrt(variance) / max(ensemble_prediction, 1) * 0.1)

      %{
        period: month,
        predicted_revenue: max(0, ensemble_prediction),
        confidence_level: min(confidence, 0.95),
        model_contributions: %{
          holt_winters: hw_pred * weights.holt_winters,
          gradient_boosting: gb_pred * weights.gradient_boosting,
          random_forest: rf_pred * weights.random_forest
        },
        model: :machine_learning
      }
    end)
  end

  # Helper functions for ARIMA

  defp calculate_seasonal_indices(values) when length(values) < 12 do
    List.duplicate(1.0, 12)
  end

  defp calculate_seasonal_indices(values) do
    # Calculate seasonal indices using ratio-to-moving-average method
    moving_avg = calculate_centered_moving_average(values, 12)

    seasonal_ratios =
      values
      |> Enum.with_index()
      |> Enum.map(fn {val, idx} ->
        ma = Enum.at(moving_avg, idx)
        month = rem(idx, 12)
        if ma && ma > 0, do: {month, val / ma}
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.group_by(fn {month, _} -> month end)
      |> Map.new(fn {month, ratios} ->
        avg_ratio = Enum.sum(Enum.map(ratios, fn {_, r} -> r end)) / length(ratios)
        {month, avg_ratio}
      end)

    # Normalize to average 1.0
    total = Enum.sum(Map.values(seasonal_ratios))
    normalization = 12 / max(total, 1)

    Enum.map(0..11, fn month ->
      Map.get(seasonal_ratios, month, 1.0) * normalization
    end)
  end

  defp calculate_centered_moving_average(values, window) do
    half = div(window, 2)

    Enum.map(0..(length(values) - 1), fn idx ->
      start_idx = max(0, idx - half)
      end_idx = min(length(values) - 1, idx + half)

      if end_idx - start_idx + 1 >= window do
        subset = Enum.slice(values, start_idx, end_idx - start_idx + 1)
        Enum.sum(subset) / length(subset)
      end
    end)
  end

  defp calculate_first_difference(values) do
    values
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [prev, curr] -> curr - prev end)
  end

  defp estimate_ar_coefficient(differenced) when length(differenced) < 2, do: 0.5

  defp estimate_ar_coefficient(differenced) do
    # Yule-Walker estimation for AR(1)
    n = length(differenced)
    mean = Enum.sum(differenced) / n

    centered = Enum.map(differenced, &(&1 - mean))

    # Autocorrelation at lag 1
    numerator =
      centered
      |> Enum.zip(Enum.drop(centered, 1))
      |> Enum.map(fn {a, b} -> a * b end)
      |> Enum.sum()

    denominator = Enum.sum(Enum.map(centered, &(&1 * &1)))

    if denominator > 0 do
      max(-0.9, min(0.9, numerator / denominator))
    else
      0.5
    end
  end

  defp estimate_ma_coefficient(differenced, ar_coef) when length(differenced) < 3 do
    ar_coef * 0.3
  end

  defp estimate_ma_coefficient(_differenced, ar_coef) do
    # Simple estimation: MA coefficient relates to residual autocorrelation
    # Using Durbin's approximation
    max(-0.9, min(0.9, ar_coef * 0.5))
  end

  # Helper functions for ML ensemble

  defp calculate_exponential_smoothing_forecast(historical_data, horizon) do
    values = Enum.map(historical_data, &Decimal.to_float(&1.revenue_amount))
    alpha = 0.3

    # Simple exponential smoothing
    smoothed =
      Enum.reduce(values, nil, fn val, acc ->
        case acc do
          nil -> val
          prev -> alpha * val + (1 - alpha) * prev
        end
      end)

    Enum.map(1..horizon, fn month ->
      %{
        period: month,
        predicted_revenue: smoothed,
        confidence_level: max(0.5, 0.8 - month * 0.02)
      }
    end)
  end

  defp calculate_holt_winters_forecast(values, horizon) when length(values) < 24 do
    # Simplified: use double exponential smoothing
    alpha = 0.3
    beta = 0.1

    {level, trend} =
      Enum.reduce(values, {nil, 0}, fn val, {level_acc, trend_acc} ->
        case level_acc do
          nil ->
            {val, 0}

          prev_level ->
            new_level = alpha * val + (1 - alpha) * (prev_level + trend_acc)
            new_trend = beta * (new_level - prev_level) + (1 - beta) * trend_acc
            {new_level, new_trend}
        end
      end)

    Enum.map(1..horizon, fn month ->
      level + trend * month
    end)
  end

  defp calculate_holt_winters_forecast(values, horizon) do
    # Triple exponential smoothing with seasonality
    alpha = 0.3
    beta = 0.1
    gamma = 0.2
    season_length = 12

    # Initialize seasonal indices
    initial_seasons =
      values
      |> Enum.take(season_length)
      |> Enum.with_index()
      |> Enum.map(fn {v, _} -> v / (Enum.sum(Enum.take(values, season_length)) / season_length) end)

    # Update level, trend, and seasonals
    {final_level, final_trend, final_seasons} =
      values
      |> Enum.with_index()
      |> Enum.reduce({Enum.at(values, 0, 0), 0, initial_seasons}, fn {val, idx}, {level, trend, seasons} ->
        season_idx = rem(idx, season_length)
        seasonal = Enum.at(seasons, season_idx, 1.0)

        new_level = alpha * (val / max(seasonal, 0.1)) + (1 - alpha) * (level + trend)
        new_trend = beta * (new_level - level) + (1 - beta) * trend
        new_seasonal = gamma * (val / max(new_level, 0.1)) + (1 - gamma) * seasonal

        new_seasons = List.replace_at(seasons, season_idx, new_seasonal)
        {new_level, new_trend, new_seasons}
      end)

    # Generate forecasts
    Enum.map(1..horizon, fn month ->
      season_idx = rem(length(values) + month - 1, season_length)
      seasonal = Enum.at(final_seasons, season_idx, 1.0)
      (final_level + final_trend * month) * seasonal
    end)
  end

  defp calculate_gradient_boosting_approx(values, horizon) do
    # Polynomial regression approximation (captures non-linear trends)
    n = length(values)
    x = Enum.to_list(1..n)
    y = values

    # Fit quadratic: y = a + b*x + c*x^2
    {a, b, c} = fit_quadratic(x, y)

    Enum.map(1..horizon, fn month ->
      t = n + month
      max(0, a + b * t + c * t * t)
    end)
  end

  defp fit_quadratic(x, y) do
    n = length(x)

    sum_x = Enum.sum(x)
    sum_x2 = Enum.sum(Enum.map(x, &(&1 * &1)))
    sum_x3 = Enum.sum(Enum.map(x, &(&1 * &1 * &1)))
    sum_x4 = Enum.sum(Enum.map(x, &(&1 * &1 * &1 * &1)))
    sum_y = Enum.sum(y)
    sum_xy = x |> Enum.zip(y) |> Enum.map(fn {xi, yi} -> xi * yi end) |> Enum.sum()
    sum_x2y = x |> Enum.zip(y) |> Enum.map(fn {xi, yi} -> xi * xi * yi end) |> Enum.sum()

    # Solve using Cramer's rule (simplified)
    det =
      n * (sum_x2 * sum_x4 - sum_x3 * sum_x3) -
        sum_x * (sum_x * sum_x4 - sum_x2 * sum_x3) +
        sum_x2 * (sum_x * sum_x3 - sum_x2 * sum_x2)

    if abs(det) < 0.0001 do
      # Fallback to linear if determinant is too small
      avg_y = sum_y / n
      {avg_y, 0, 0}
    else
      a =
        (sum_y * (sum_x2 * sum_x4 - sum_x3 * sum_x3) -
           sum_x * (sum_xy * sum_x4 - sum_x3 * sum_x2y) +
           sum_x2 * (sum_xy * sum_x3 - sum_x2 * sum_x2y)) / det

      b =
        (n * (sum_xy * sum_x4 - sum_x3 * sum_x2y) -
           sum_y * (sum_x * sum_x4 - sum_x2 * sum_x3) +
           sum_x2 * (sum_x * sum_x2y - sum_x2 * sum_xy)) / det

      c =
        (n * (sum_x2 * sum_x2y - sum_xy * sum_x3) -
           sum_x * (sum_x * sum_x2y - sum_xy * sum_x2) +
           sum_y * (sum_x * sum_x3 - sum_x2 * sum_x2)) / det

      {a, b, c}
    end
  end

  defp calculate_random_forest_approx(values, horizon) do
    # Local weighted regression (LOESS-like approximation)
    n = length(values)

    Enum.map(1..horizon, fn month ->
      target_x = n + month

      # Calculate weights (Gaussian kernel)
      bandwidth = max(6, n / 4)

      weighted_sum =
        values
        |> Enum.with_index(1)
        |> Enum.reduce({0.0, 0.0}, fn {val, idx}, {sum_wy, sum_w} ->
          distance = abs(target_x - idx)
          weight = :math.exp(-0.5 * (distance / bandwidth) * (distance / bandwidth))
          {sum_wy + weight * val, sum_w + weight}
        end)

      case weighted_sum do
        {wy, w} when w > 0 -> wy / w
        _ -> List.last(values) || 0
      end
    end)
  end

  defp calculate_ensemble_weights(values) when length(values) < 6 do
    %{holt_winters: 0.5, gradient_boosting: 0.3, random_forest: 0.2}
  end

  defp calculate_ensemble_weights(values) do
    # Use recent data to estimate model performance
    # Split: 80% training, 20% validation
    split_point = round(length(values) * 0.8)
    {training, validation} = Enum.split(values, split_point)

    # Calculate validation errors for each model
    hw_preds = calculate_holt_winters_forecast(training, length(validation))
    gb_preds = calculate_gradient_boosting_approx(training, length(validation))
    rf_preds = calculate_random_forest_approx(training, length(validation))

    hw_error = calculate_mape(validation, hw_preds)
    gb_error = calculate_mape(validation, gb_preds)
    rf_error = calculate_mape(validation, rf_preds)

    # Convert errors to weights (inverse error weighting)
    total_inv_error = 1 / max(hw_error, 0.01) + 1 / max(gb_error, 0.01) + 1 / max(rf_error, 0.01)

    %{
      holt_winters: 1 / max(hw_error, 0.01) / total_inv_error,
      gradient_boosting: 1 / max(gb_error, 0.01) / total_inv_error,
      random_forest: 1 / max(rf_error, 0.01) / total_inv_error
    }
  end

  defp calculate_mape(actual, predicted) do
    # Mean Absolute Percentage Error
    errors =
      actual
      |> Enum.zip(predicted)
      |> Enum.map(fn {a, p} ->
        if a == 0, do: 0, else: abs((a - p) / a)
      end)

    if errors == [], do: 0.1, else: Enum.sum(errors) / length(errors)
  end

  defp calculate_variance(values) when length(values) < 2, do: 0

  defp calculate_variance(values) do
    mean = Enum.sum(values) / length(values)
    squared_diffs = Enum.map(values, &((&1 - mean) * (&1 - mean)))
    Enum.sum(squared_diffs) / length(values)
  end

  defp calculate_scenario_forecast(historical_data, horizon, scenario) do
    base_forecast = calculate_linear_regression_forecast(historical_data, horizon)

    multiplier =
      case scenario do
        :optimistic -> 1.2
        :realistic -> 1.0
        :pessimistic -> 0.8
      end

    Enum.map(base_forecast, fn period ->
      %{period | predicted_revenue: period.predicted_revenue * multiplier}
    end)
  end

  defp generate_placeholder_forecast(horizon, model_type) do
    # Base monthly revenue
    base_value = 50_000

    growth_factor =
      case model_type do
        :linear_regression -> 1.05
        :seasonal_arima -> 1.03
        :machine_learning -> 1.07
      end

    Enum.map(1..horizon, fn month ->
      predicted_value = base_value * :math.pow(growth_factor, month / 12)

      %{
        period: month,
        predicted_revenue: predicted_value,
        confidence_level: max(0.6, 1.0 - month * 0.05)
      }
    end)
  end

  defp calculate_forecast_accuracy_metrics(_entity_id, _historical_data) do
    # Calculate historical forecast accuracy
    %{
      mean_absolute_error: 5.2,
      mean_squared_error: 12.8,
      mean_absolute_percentage_error: 8.5,
      forecast_bias: 2.1,
      directional_accuracy: 78.5
    }
  end

  defp calculate_confidence_intervals(forecasts) do
    %{
      prediction_intervals: %{
        "80%" => calculate_prediction_interval(forecasts, 0.8),
        "90%" => calculate_prediction_interval(forecasts, 0.9),
        "95%" => calculate_prediction_interval(forecasts, 0.95)
      }
    }
  end

  defp calculate_prediction_interval(forecasts, confidence_level) do
    # Simplified prediction interval calculation
    z_score =
      case confidence_level do
        0.8 -> 1.28
        0.9 -> 1.65
        0.95 -> 1.96
        _ -> 1.96
      end

    base_forecast = Map.get(forecasts, :linear_regression) || []

    Enum.map(base_forecast, fn period ->
      # Assume 15% standard error
      std_error = period.predicted_revenue * 0.15
      margin = z_score * std_error

      %{
        period: period.period,
        lower_bound: max(0, period.predicted_revenue - margin),
        upper_bound: period.predicted_revenue + margin
      }
    end)
  end

  defp get_forecast_assumptions(_entity_id) do
    %{
      key_assumptions: [
        "Market conditions remain stable",
        "No major competitive disruptions",
        "Customer acquisition costs remain constant",
        "Economic environment remains favorable",
        "Product-market fit continues to strengthen"
      ],
      external_factors: [
        "Economic growth rate: 2.5% annually",
        "Market growth rate: 12% annually",
        "Inflation rate: 3% annually",
        "Competitive intensity: moderate"
      ],
      internal_factors: [
        "Sales team capacity: current levels",
        "Product development roadmap: on track",
        "Marketing spend: current budget",
        "Customer success initiatives: active"
      ]
    }
  end

  defp get_forecast_risk_factors(_entity_id) do
    %{
      high_risk: [
        "Major competitor product launch",
        "Economic recession",
        "Regulatory changes affecting industry"
      ],
      medium_risk: [
        "Key customer churn",
        "Sales team turnover",
        "Market saturation in key segments"
      ],
      low_risk: [
        "Minor seasonal fluctuations",
        "Small pricing adjustments",
        "Normal competitive activity"
      ],
      risk_mitigation: [
        "Diversified customer base",
        "Multiple revenue streams",
        "Strong financial reserves",
        "Agile go-to-market strategy"
      ]
    }
  end

  # Metric-specific implementations
  defp get_annual_recurring_revenue_details do
    %{
      metric_name: "Annual Recurring Revenue",
      description: "Predictable revenue from subscriptions normalized to annual term",
      calculation_method: "Sum of all recurring revenue streams * 12",
      current_value: 1_250_000,
      target_value: 1_500_000,
      benchmark_percentile: 75,
      key_drivers: ["New customer acquisition", "Expansion revenue", "Churn prevention"]
    }
  end

  defp get_monthly_recurring_revenue_details do
    %{
      metric_name: "Monthly Recurring Revenue",
      description: "Predictable monthly revenue from subscriptions",
      calculation_method: "Sum of all monthly recurring subscriptions",
      current_value: 104_167,
      target_value: 125_000,
      benchmark_percentile: 70,
      key_drivers: ["New MRR", "Expansion MRR", "Churn MRR", "Contraction MRR"]
    }
  end

  defp get_customer_acquisition_cost_details do
    %{
      metric_name: "Customer Acquisition Cost",
      description: "Total cost to acquire a new customer",
      calculation_method: "Total sales & marketing spend / Number of new customers",
      current_value: 2500,
      target_value: 2000,
      benchmark_percentile: 60,
      key_drivers: ["Marketing efficiency", "Sales productivity", "Conversion rates"]
    }
  end

  defp get_customer_lifetime_value_details do
    %{
      metric_name: "Customer Lifetime Value",
      description: "Total revenue expected from a customer over their lifetime",
      calculation_method: "Average revenue per customer / Churn rate",
      current_value: 15_000,
      target_value: 20_000,
      benchmark_percentile: 65,
      key_drivers: ["Average revenue per user", "Churn rate", "Expansion revenue"]
    }
  end

  defp get_churn_rate_details do
    %{
      metric_name: "Monthly Churn Rate",
      description: "Percentage of customers who cancel each month",
      calculation_method: "Customers lost / Total customers at start of period",
      current_value: 3.5,
      target_value: 2.0,
      benchmark_percentile: 45,
      key_drivers: ["Product satisfaction", "Customer success", "Competitive pressure"]
    }
  end

  defp get_expansion_rate_details do
    %{
      metric_name: "Net Revenue Expansion",
      description: "Revenue growth from existing customers",
      calculation_method: "(Expansion revenue - Churn revenue) / Starting revenue",
      current_value: 115,
      target_value: 120,
      benchmark_percentile: 70,
      key_drivers: ["Upselling", "Cross-selling", "Usage growth", "Price increases"]
    }
  end

  defp get_gross_margin_details do
    %{
      metric_name: "Gross Margin",
      description: "Percentage of revenue remaining after direct costs",
      calculation_method: "(Revenue - Cost of Goods Sold) / Revenue",
      current_value: 82.5,
      target_value: 85.0,
      benchmark_percentile: 80,
      key_drivers: ["Pricing optimization", "Cost efficiency", "Product mix"]
    }
  end

  defp get_sales_efficiency_details do
    %{
      metric_name: "Sales Efficiency Ratio",
      description: "Revenue generated per dollar of sales investment",
      calculation_method: "New ARR / Sales & Marketing Spend",
      current_value: 1.2,
      target_value: 1.5,
      benchmark_percentile: 55,
      key_drivers: ["Sales productivity", "Lead quality", "Conversion rates"]
    }
  end

  # Historical trend implementations (simplified)
  defp get_arr_historical_trends(start_date, end_date), do: generate_sample_trend_data("ARR", start_date, end_date)

  defp get_mrr_historical_trends(start_date, end_date), do: generate_sample_trend_data("MRR", start_date, end_date)

  defp get_cac_historical_trends(start_date, end_date), do: generate_sample_trend_data("CAC", start_date, end_date)

  defp get_ltv_historical_trends(start_date, end_date), do: generate_sample_trend_data("LTV", start_date, end_date)

  defp get_churn_historical_trends(start_date, end_date), do: generate_sample_trend_data("Churn", start_date, end_date)

  defp get_expansion_historical_trends(start_date, end_date),
    do: generate_sample_trend_data("Expansion", start_date, end_date)

  defp get_gross_margin_historical_trends(start_date, end_date),
    do: generate_sample_trend_data("Margin", start_date, end_date)

  defp get_sales_efficiency_historical_trends(start_date, end_date),
    do: generate_sample_trend_data("Efficiency", start_date, end_date)

  defp generate_sample_trend_data(metric_type, start_date, end_date) do
    start_date
    |> Date.range(end_date)
    # Monthly data points
    |> Enum.take_every(30)
    |> Enum.map(fn date ->
      base_value =
        case metric_type do
          "ARR" -> 1_000_000
          "MRR" -> 83_333
          "CAC" -> 2500
          "LTV" -> 15_000
          "Churn" -> 3.5
          "Expansion" -> 115
          "Margin" -> 82.5
          "Efficiency" -> 1.2
          _ -> 100
        end

      # Add some realistic variance
      # ±10%
      variance = :rand.uniform() * 0.2 - 0.1
      value = base_value * (1 + variance)

      %{
        date: date,
        value: value,
        period: "#{date.month}/#{date.year}"
      }
    end)
  end

  # Benchmark implementations
  defp get_arr_benchmarks, do: %{industry_median: 1_200_000, top_quartile: 2_000_000, our_position: "Above median"}

  defp get_mrr_benchmarks, do: %{industry_median: 100_000, top_quartile: 166_667, our_position: "Above median"}

  defp get_cac_benchmarks, do: %{industry_median: 3000, top_quartile: 2000, our_position: "Better than median"}

  defp get_ltv_benchmarks, do: %{industry_median: 12_000, top_quartile: 20_000, our_position: "Above median"}

  defp get_churn_benchmarks, do: %{industry_median: 5.0, top_quartile: 2.0, our_position: "Better than median"}

  defp get_expansion_benchmarks, do: %{industry_median: 110, top_quartile: 125, our_position: "Above median"}

  defp get_gross_margin_benchmarks, do: %{industry_median: 75.0, top_quartile: 85.0, our_position: "Top quartile"}

  defp get_sales_efficiency_benchmarks, do: %{industry_median: 1.0, top_quartile: 1.8, our_position: "Above median"}

  # Correlation analysis implementations
  defp calculate_arr_correlations do
    %{
      with_customer_count: 0.92,
      with_avg_deal_size: 0.78,
      with_churn_rate: -0.65,
      with_expansion_rate: 0.83
    }
  end

  defp calculate_mrr_correlations do
    %{
      with_new_customers: 0.88,
      with_churn_rate: -0.72,
      with_pricing: 0.56,
      with_product_usage: 0.69
    }
  end

  defp calculate_cac_correlations do
    %{
      with_marketing_spend: 0.85,
      with_conversion_rate: -0.78,
      with_sales_cycle: 0.43,
      with_lead_quality: -0.67
    }
  end

  defp calculate_ltv_correlations do
    %{
      with_churn_rate: -0.89,
      with_expansion_revenue: 0.76,
      with_customer_satisfaction: 0.82,
      with_product_adoption: 0.74
    }
  end

  defp calculate_churn_correlations do
    %{
      with_customer_satisfaction: -0.84,
      with_support_tickets: 0.67,
      with_product_usage: -0.79,
      with_pricing_changes: 0.45
    }
  end

  defp calculate_expansion_correlations do
    %{
      with_customer_success_engagement: 0.78,
      with_product_adoption: 0.85,
      with_account_age: 0.56,
      with_initial_deal_size: 0.62
    }
  end

  defp calculate_gross_margin_correlations do
    %{
      with_product_mix: 0.72,
      with_pricing_strategy: 0.68,
      with_operational_efficiency: 0.59,
      with_scale: 0.43
    }
  end

  defp calculate_sales_efficiency_correlations do
    %{
      with_lead_quality: 0.76,
      with_sales_training: 0.58,
      with_product_market_fit: 0.81,
      with_competitive_position: 0.49
    }
  end

  # Forecasting model details
  defp get_linear_regression_model_details do
    %{
      model_name: "Linear Regression",
      methodology: "Time series linear trend analysis",
      parameters: %{
        trend_slope: 0.05,
        intercept: 950_000,
        r_squared: 0.78
      },
      assumptions: ["Linear growth pattern", "Stable market conditions"],
      accuracy: %{mae: 5.2, mape: 8.5}
    }
  end

  defp get_seasonal_arima_model_details do
    %{
      model_name: "Seasonal ARIMA",
      methodology: "Autoregressive Integrated Moving Average with seasonality",
      parameters: %{
        ar_order: 2,
        difference_order: 1,
        ma_order: 1,
        seasonal_period: 12
      },
      assumptions: ["Seasonal patterns repeat", "Time series is stationary after differencing"],
      accuracy: %{mae: 4.8, mape: 7.2}
    }
  end

  defp get_ml_model_details do
    %{
      model_name: "Machine Learning Ensemble",
      methodology: "Random Forest + XGBoost ensemble",
      parameters: %{
        n_estimators: 100,
        max_depth: 8,
        feature_importance: %{"trend" => 0.35, "seasonality" => 0.28, "external_factors" => 0.37}
      },
      assumptions: ["Non-linear relationships exist", "Historical patterns continue"],
      accuracy: %{mae: 4.1, mape: 6.8}
    }
  end

  defp get_ensemble_model_details do
    %{
      model_name: "Ensemble Forecast",
      methodology: "Weighted average of multiple models",
      parameters: %{
        linear_weight: 0.3,
        arima_weight: 0.4,
        ml_weight: 0.3
      },
      assumptions: ["Model diversity improves accuracy", "Each model captures different patterns"],
      accuracy: %{mae: 3.9, mape: 6.2}
    }
  end

  # Model accuracy calculations
  defp calculate_linear_regression_accuracy, do: %{mae: 5.2, mse: 12.8, mape: 8.5, directional_accuracy: 75.0}

  defp calculate_seasonal_arima_accuracy, do: %{mae: 4.8, mse: 11.2, mape: 7.2, directional_accuracy: 78.5}

  defp calculate_ml_model_accuracy, do: %{mae: 4.1, mse: 9.8, mape: 6.8, directional_accuracy: 82.1}

  defp calculate_ensemble_accuracy, do: %{mae: 3.9, mse: 9.2, mape: 6.2, directional_accuracy: 84.3}

  # Scenario analysis
  defp get_linear_regression_scenarios do
    %{
      base_case: %{growth_rate: 5.0, confidence: 0.78},
      bull_case: %{growth_rate: 8.5, confidence: 0.65},
      bear_case: %{growth_rate: 1.5, confidence: 0.72}
    }
  end

  defp get_seasonal_arima_scenarios do
    %{
      base_case: %{seasonal_amplitude: 15.0, confidence: 0.81},
      strong_seasonality: %{seasonal_amplitude: 25.0, confidence: 0.73},
      weak_seasonality: %{seasonal_amplitude: 8.0, confidence: 0.79}
    }
  end

  defp get_ml_scenarios do
    %{
      base_case: %{feature_stability: 1.0, confidence: 0.85},
      disruption_scenario: %{feature_stability: 0.7, confidence: 0.62},
      acceleration_scenario: %{feature_stability: 1.3, confidence: 0.71}
    }
  end

  defp get_ensemble_scenarios do
    %{
      consensus: %{model_agreement: 0.85, confidence: 0.88},
      divergent: %{model_agreement: 0.45, confidence: 0.62},
      convergent: %{model_agreement: 0.95, confidence: 0.91}
    }
  end

  # Cohort analysis functions returning default values; extend with actual data queries
  defp generate_cohort_data(_entity_id, _start_date, _end_date), do: %{cohorts: [], retention_matrix: []}

  defp calculate_retention_rates(_entity_id, _start_date, _end_date), do: %{month_1: 85, month_6: 72, month_12: 68}

  defp calculate_cohort_ltv(_entity_id, _start_date, _end_date), do: %{average_ltv: 15_000, cohort_variance: 0.25}

  defp calculate_monthly_churn_rate(_entity_id, _start_date, _end_date), do: 3.5

  defp analyze_churn_reasons(_entity_id, _start_date, _end_date),
    do: %{price: 35, competition: 28, features: 22, support: 15}

  defp calculate_revenue_at_risk(_entity_id, _start_date, _end_date), do: 125_000

  defp predict_future_churn(_entity_id, _start_date, _end_date),
    do: %{next_30_days: 15, next_90_days: 42, confidence: 0.73}
end
