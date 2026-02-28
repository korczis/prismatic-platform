defmodule PrismaticWeb.Schemas.EnterpriseFinancial do
  @moduledoc """
  Financial data and analytics schema for enterprise entities.
  Stores comprehensive financial metrics, KPIs, and performance data.
  """
  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "enterprise_financials" do
    # Foreign key to enterprise entity
    belongs_to(:entity, PrismaticWeb.Schemas.EnterpriseEntity, foreign_key: :entity_id)

    # Financial period information
    # e.g., "2024-Q1", "2024-03", "2024"
    field(:reporting_period, :string)
    field(:period_type, Ecto.Enum, values: [:monthly, :quarterly, :annual], default: :monthly)
    field(:period_start, :date)
    field(:period_end, :date)
    field(:fiscal_year, :integer)

    # Revenue metrics
    field(:total_revenue, :decimal)
    field(:recurring_revenue, :decimal)
    field(:one_time_revenue, :decimal)
    # percentage
    field(:revenue_growth_rate, :decimal)

    # Revenue streams breakdown
    # {"product_sales": 1000000, "services": 500000, "licensing": 200000}
    field(:revenue_streams, :map)

    # Cost and expense metrics
    field(:cost_of_goods_sold, :decimal)
    field(:operating_expenses, :decimal)
    field(:sales_marketing_expenses, :decimal)
    field(:research_development_expenses, :decimal)
    field(:administrative_expenses, :decimal)

    # Profitability metrics
    field(:gross_profit, :decimal)
    field(:operating_profit, :decimal)
    field(:net_profit, :decimal)
    field(:ebitda, :decimal)
    # percentage
    field(:profit_margin, :decimal)
    # percentage
    field(:operating_margin, :decimal)
    # percentage
    field(:net_margin, :decimal)

    # Cash flow metrics
    field(:operating_cash_flow, :decimal)
    field(:investing_cash_flow, :decimal)
    field(:financing_cash_flow, :decimal)
    field(:free_cash_flow, :decimal)
    field(:cash_and_equivalents, :decimal)

    # Balance sheet key items
    field(:total_assets, :decimal)
    field(:current_assets, :decimal)
    field(:total_liabilities, :decimal)
    field(:current_liabilities, :decimal)
    field(:shareholders_equity, :decimal)

    # Financial ratios
    field(:current_ratio, :decimal)
    field(:quick_ratio, :decimal)
    field(:debt_to_equity, :decimal)
    # percentage
    field(:return_on_assets, :decimal)
    # percentage
    field(:return_on_equity, :decimal)
    field(:asset_turnover, :decimal)

    # Performance indicators
    field(:customer_acquisition_cost, :decimal)
    field(:customer_lifetime_value, :decimal)
    field(:monthly_recurring_revenue, :decimal)
    field(:annual_recurring_revenue, :decimal)
    # percentage
    field(:churn_rate, :decimal)
    # percentage
    field(:gross_revenue_retention, :decimal)
    # percentage
    field(:net_revenue_retention, :decimal)

    # Forecasting and targets
    field(:revenue_forecast, :decimal)
    field(:profit_forecast, :decimal)
    # percentage
    field(:confidence_level, :decimal)
    # {"budget_vs_actual": {...}, "forecast_vs_actual": {...}}
    field(:variance_analysis, :map)

    # Additional metrics and metadata
    field(:financial_health_score, :decimal)
    # Industry comparisons and benchmarks
    field(:benchmark_data, :map)
    field(:notes, :string)
    field(:data_source, :string)
    field(:audited, :boolean, default: false)
    field(:audit_date, :date)

    timestamps(type: :utc_datetime)
  end

  @required_fields [
    :entity_id,
    :reporting_period,
    :period_type,
    :period_start,
    :period_end,
    :fiscal_year
  ]
  @optional_fields [
    :total_revenue,
    :recurring_revenue,
    :one_time_revenue,
    :revenue_growth_rate,
    :revenue_streams,
    :cost_of_goods_sold,
    :operating_expenses,
    :sales_marketing_expenses,
    :research_development_expenses,
    :administrative_expenses,
    :gross_profit,
    :operating_profit,
    :net_profit,
    :ebitda,
    :profit_margin,
    :operating_margin,
    :net_margin,
    :operating_cash_flow,
    :investing_cash_flow,
    :financing_cash_flow,
    :free_cash_flow,
    :cash_and_equivalents,
    :total_assets,
    :current_assets,
    :total_liabilities,
    :current_liabilities,
    :shareholders_equity,
    :current_ratio,
    :quick_ratio,
    :debt_to_equity,
    :return_on_assets,
    :return_on_equity,
    :asset_turnover,
    :customer_acquisition_cost,
    :customer_lifetime_value,
    :monthly_recurring_revenue,
    :annual_recurring_revenue,
    :churn_rate,
    :gross_revenue_retention,
    :net_revenue_retention,
    :revenue_forecast,
    :profit_forecast,
    :confidence_level,
    :variance_analysis,
    :financial_health_score,
    :benchmark_data,
    :notes,
    :data_source,
    :audited,
    :audit_date
  ]

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(financial, attrs) do
    financial
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:total_revenue, greater_than_or_equal_to: 0)
    |> validate_number(:fiscal_year, greater_than: 1900, less_than: 3000)
    |> validate_inclusion(:period_type, [:monthly, :quarterly, :annual])
    |> validate_period_consistency()
    |> foreign_key_constraint(:entity_id)
    |> unique_constraint([:entity_id, :reporting_period],
      name: :enterprise_financials_entity_period_index
    )
  end

  defp validate_period_consistency(changeset) do
    start_date = get_change(changeset, :period_start)
    end_date = get_change(changeset, :period_end)

    if start_date && end_date && Date.after?(start_date, end_date) do
      add_error(changeset, :period_end, "must be after period start")
    else
      changeset
    end
  end

  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    changeset(%__MODULE__{}, attrs)
  end

  @spec calculate_derived_metrics(term()) :: term()
  def calculate_derived_metrics(changeset) do
    # Calculate derived financial metrics based on base values
    total_revenue = get_field(changeset, :total_revenue) || Decimal.new(0)
    cost_of_goods_sold = get_field(changeset, :cost_of_goods_sold) || Decimal.new(0)
    operating_expenses = get_field(changeset, :operating_expenses) || Decimal.new(0)

    gross_profit = Decimal.sub(total_revenue, cost_of_goods_sold)
    operating_profit = Decimal.sub(gross_profit, operating_expenses)

    profit_margin =
      if Decimal.gt?(total_revenue, 0) do
        gross_profit |> Decimal.div(total_revenue) |> Decimal.mult(100)
      else
        Decimal.new(0)
      end

    changeset
    |> put_change(:gross_profit, gross_profit)
    |> put_change(:operating_profit, operating_profit)
    |> put_change(:profit_margin, profit_margin)
  end
end
