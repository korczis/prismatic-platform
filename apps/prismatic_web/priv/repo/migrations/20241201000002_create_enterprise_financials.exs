defmodule PrismaticWeb.Repo.Migrations.CreateEnterpriseFinancials do
  @moduledoc false
  use Ecto.Migration

  def change do
    # Create custom enum types
    execute("CREATE TYPE period_type AS ENUM ('monthly', 'quarterly', 'annual')")

    create_if_not_exists table(:enterprise_financials, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:entity_id, references(:enterprise_entities, type: :binary_id, on_delete: :delete_all), null: false)

      # Financial period information
      add(:reporting_period, :string, null: false)
      add(:period_type, :period_type, null: false, default: "monthly")
      add(:period_start, :date, null: false)
      add(:period_end, :date, null: false)
      add(:fiscal_year, :integer, null: false)

      # Revenue metrics
      add(:total_revenue, :decimal, precision: 15, scale: 2)
      add(:recurring_revenue, :decimal, precision: 15, scale: 2)
      add(:one_time_revenue, :decimal, precision: 15, scale: 2)
      add(:revenue_growth_rate, :decimal, precision: 5, scale: 2)
      add(:revenue_streams, :map)

      # Cost and expense metrics
      add(:cost_of_goods_sold, :decimal, precision: 15, scale: 2)
      add(:operating_expenses, :decimal, precision: 15, scale: 2)
      add(:sales_marketing_expenses, :decimal, precision: 15, scale: 2)
      add(:research_development_expenses, :decimal, precision: 15, scale: 2)
      add(:administrative_expenses, :decimal, precision: 15, scale: 2)

      # Profitability metrics
      add(:gross_profit, :decimal, precision: 15, scale: 2)
      add(:operating_profit, :decimal, precision: 15, scale: 2)
      add(:net_profit, :decimal, precision: 15, scale: 2)
      add(:ebitda, :decimal, precision: 15, scale: 2)
      add(:profit_margin, :decimal, precision: 5, scale: 2)
      add(:operating_margin, :decimal, precision: 5, scale: 2)
      add(:net_margin, :decimal, precision: 5, scale: 2)

      # Cash flow metrics
      add(:operating_cash_flow, :decimal, precision: 15, scale: 2)
      add(:investing_cash_flow, :decimal, precision: 15, scale: 2)
      add(:financing_cash_flow, :decimal, precision: 15, scale: 2)
      add(:free_cash_flow, :decimal, precision: 15, scale: 2)
      add(:cash_and_equivalents, :decimal, precision: 15, scale: 2)

      # Balance sheet key items
      add(:total_assets, :decimal, precision: 15, scale: 2)
      add(:current_assets, :decimal, precision: 15, scale: 2)
      add(:total_liabilities, :decimal, precision: 15, scale: 2)
      add(:current_liabilities, :decimal, precision: 15, scale: 2)
      add(:shareholders_equity, :decimal, precision: 15, scale: 2)

      # Financial ratios
      add(:current_ratio, :decimal, precision: 5, scale: 2)
      add(:quick_ratio, :decimal, precision: 5, scale: 2)
      add(:debt_to_equity, :decimal, precision: 5, scale: 2)
      add(:return_on_assets, :decimal, precision: 5, scale: 2)
      add(:return_on_equity, :decimal, precision: 5, scale: 2)
      add(:asset_turnover, :decimal, precision: 5, scale: 2)

      # Performance indicators
      add(:customer_acquisition_cost, :decimal, precision: 10, scale: 2)
      add(:customer_lifetime_value, :decimal, precision: 10, scale: 2)
      add(:monthly_recurring_revenue, :decimal, precision: 15, scale: 2)
      add(:annual_recurring_revenue, :decimal, precision: 15, scale: 2)
      add(:churn_rate, :decimal, precision: 5, scale: 2)
      add(:gross_revenue_retention, :decimal, precision: 5, scale: 2)
      add(:net_revenue_retention, :decimal, precision: 5, scale: 2)

      # Forecasting and targets
      add(:revenue_forecast, :decimal, precision: 15, scale: 2)
      add(:profit_forecast, :decimal, precision: 15, scale: 2)
      add(:confidence_level, :decimal, precision: 5, scale: 2)
      add(:variance_analysis, :map)

      # Additional metrics and metadata
      add(:financial_health_score, :decimal, precision: 5, scale: 2)
      add(:benchmark_data, :map)
      add(:notes, :text)
      add(:data_source, :string)
      add(:audited, :boolean, default: false)
      add(:audit_date, :date)

      timestamps(type: :utc_datetime)
    end

    # Create indexes for performance
    create(
      unique_index(:enterprise_financials, [:entity_id, :reporting_period],
        name: :enterprise_financials_entity_period_index
      )
    )

    create_if_not_exists(index(:enterprise_financials, [:entity_id]))
    create_if_not_exists(index(:enterprise_financials, [:period_type]))
    create_if_not_exists(index(:enterprise_financials, [:fiscal_year]))
    create_if_not_exists(index(:enterprise_financials, [:period_start]))
    create_if_not_exists(index(:enterprise_financials, [:period_end]))
    create_if_not_exists(index(:enterprise_financials, [:total_revenue]))
    create_if_not_exists(index(:enterprise_financials, [:financial_health_score]))
    create_if_not_exists(index(:enterprise_financials, [:audited]))

    # Composite indexes for analytics queries
    create_if_not_exists(index(:enterprise_financials, [:entity_id, :fiscal_year, :period_type]))
    create_if_not_exists(index(:enterprise_financials, [:entity_id, :period_start, :period_end]))

    # GIN indexes for JSONB fields
    create_if_not_exists(index(:enterprise_financials, [:revenue_streams], using: :gin))
    create_if_not_exists(index(:enterprise_financials, [:variance_analysis], using: :gin))
    create_if_not_exists(index(:enterprise_financials, [:benchmark_data], using: :gin))
  end

  def down do
    drop(table(:enterprise_financials))
    execute("DROP TYPE IF EXISTS period_type")
  end
end
