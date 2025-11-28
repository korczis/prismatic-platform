defmodule PrismaticWeb.Repo.Migrations.CreateEnterpriseRevenues do
  @moduledoc false
  use Ecto.Migration

  def change do
    # Create custom enum types
    execute(
      "CREATE TYPE revenue_type AS ENUM ('product_sales', 'service_revenue', 'subscription', 'licensing', 'commission', 'other')"
    )

    execute("CREATE TYPE customer_segment AS ENUM ('enterprise', 'mid_market', 'smb', 'consumer', 'government')")
    execute("CREATE TYPE sales_channel AS ENUM ('direct', 'partner', 'online', 'retail', 'reseller')")
    execute("CREATE TYPE customer_type AS ENUM ('new', 'existing', 'expansion', 'renewal')")
    execute("CREATE TYPE subscription_period AS ENUM ('monthly', 'quarterly', 'annual', 'multi_year')")
    execute("CREATE TYPE deal_size_category AS ENUM ('small', 'medium', 'large', 'enterprise')")
    execute("CREATE TYPE forecast_category AS ENUM ('committed', 'best_case', 'most_likely', 'worst_case')")
    execute("CREATE TYPE revenue_status AS ENUM ('recognized', 'deferred', 'pending', 'disputed')")
    execute("CREATE TYPE payment_status AS ENUM ('paid', 'pending', 'overdue', 'disputed')")

    create_if_not_exists table(:enterprise_revenues, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:entity_id, references(:enterprise_entities, type: :binary_id, on_delete: :delete_all), null: false)

      # Revenue period and classification
      add(:revenue_date, :date, null: false)
      add(:revenue_type, :revenue_type, null: false)
      add(:revenue_category, :string)
      add(:revenue_amount, :decimal, precision: 15, scale: 2, null: false)
      add(:currency, :string, default: "USD", size: 3)

      # Customer and market segmentation
      add(:customer_segment, :customer_segment)
      add(:geographic_region, :string)
      add(:sales_channel, :sales_channel)
      add(:customer_id, :string)
      add(:customer_type, :customer_type)

      # Product and service details
      add(:product_line, :string)
      add(:product_category, :string)
      add(:sku, :string)
      add(:quantity, :decimal, precision: 10, scale: 2)
      add(:unit_price, :decimal, precision: 10, scale: 2)
      add(:discount_amount, :decimal, precision: 10, scale: 2, default: 0)
      add(:discount_percentage, :decimal, precision: 5, scale: 2, default: 0)

      # Recurring revenue specifics
      add(:is_recurring, :boolean, default: false)
      add(:subscription_period, :subscription_period)
      add(:contract_value, :decimal, precision: 15, scale: 2)
      add(:contract_duration_months, :integer)
      add(:renewal_probability, :decimal, precision: 5, scale: 2)

      # Sales and performance metrics
      add(:sales_rep_id, :string)
      add(:sales_team, :string)
      add(:deal_size_category, :deal_size_category)
      add(:sales_cycle_days, :integer)
      add(:close_date, :date)
      add(:opportunity_source, :string)

      # Financial impact
      add(:gross_margin, :decimal, precision: 5, scale: 2)
      add(:commission_amount, :decimal, precision: 10, scale: 2)
      add(:cost_of_acquisition, :decimal, precision: 10, scale: 2)

      # Forecasting and prediction
      add(:forecast_category, :forecast_category)
      add(:forecast_confidence, :decimal, precision: 5, scale: 2)
      add(:predicted_amount, :decimal, precision: 15, scale: 2)
      add(:prediction_model, :string)
      add(:seasonal_factor, :decimal, precision: 5, scale: 2)

      # Churn and retention analysis
      add(:churn_risk_score, :decimal, precision: 5, scale: 2)
      add(:expansion_opportunity, :decimal, precision: 15, scale: 2)
      add(:cross_sell_potential, :decimal, precision: 5, scale: 2)
      add(:upsell_potential, :decimal, precision: 5, scale: 2)

      # Attribution and tracking
      add(:marketing_campaign, :string)
      add(:lead_source, :string)
      add(:attribution_data, :map)

      # Quality and validation
      add(:revenue_status, :revenue_status, default: "recognized")
      add(:payment_status, :payment_status, default: "pending")
      add(:payment_terms, :string)
      add(:invoice_number, :string)

      # Metadata and notes
      add(:notes, :text)
      add(:tags, {:array, :string}, default: [])
      add(:data_source, :string)
      add(:external_reference, :string)

      timestamps(type: :utc_datetime)
    end

    # Create indexes for performance
    create_if_not_exists(index(:enterprise_revenues, [:entity_id]))
    create_if_not_exists(index(:enterprise_revenues, [:revenue_date]))
    create_if_not_exists(index(:enterprise_revenues, [:revenue_type]))
    create_if_not_exists(index(:enterprise_revenues, [:customer_segment]))
    create_if_not_exists(index(:enterprise_revenues, [:sales_channel]))
    create_if_not_exists(index(:enterprise_revenues, [:customer_id]))
    create_if_not_exists(index(:enterprise_revenues, [:product_line]))
    create_if_not_exists(index(:enterprise_revenues, [:sales_rep_id]))
    create_if_not_exists(index(:enterprise_revenues, [:revenue_status]))
    create_if_not_exists(index(:enterprise_revenues, [:payment_status]))
    create_if_not_exists(index(:enterprise_revenues, [:is_recurring]))
    create_if_not_exists(index(:enterprise_revenues, [:close_date]))

    # Composite indexes for analytics
    create_if_not_exists(index(:enterprise_revenues, [:entity_id, :revenue_date]))
    create_if_not_exists(index(:enterprise_revenues, [:entity_id, :revenue_type, :revenue_date]))
    create_if_not_exists(index(:enterprise_revenues, [:entity_id, :customer_segment, :revenue_date]))
    create_if_not_exists(index(:enterprise_revenues, [:entity_id, :sales_channel, :revenue_date]))
    create_if_not_exists(index(:enterprise_revenues, [:entity_id, :is_recurring, :revenue_date]))

    # Revenue amount indexes for performance queries
    create_if_not_exists(index(:enterprise_revenues, [:revenue_amount]))
    create_if_not_exists(index(:enterprise_revenues, [:entity_id, :revenue_amount]))

    # GIN indexes for array and JSONB fields
    create_if_not_exists(index(:enterprise_revenues, [:tags], using: :gin))
    create_if_not_exists(index(:enterprise_revenues, [:attribution_data], using: :gin))

    # Unique constraint for invoice numbers
    create_if_not_exists(unique_index(:enterprise_revenues, [:invoice_number], where: "invoice_number IS NOT NULL"))
  end

  def down do
    drop(table(:enterprise_revenues))
    execute("DROP TYPE IF EXISTS revenue_type")
    execute("DROP TYPE IF EXISTS customer_segment")
    execute("DROP TYPE IF EXISTS sales_channel")
    execute("DROP TYPE IF EXISTS customer_type")
    execute("DROP TYPE IF EXISTS subscription_period")
    execute("DROP TYPE IF EXISTS deal_size_category")
    execute("DROP TYPE IF EXISTS forecast_category")
    execute("DROP TYPE IF EXISTS revenue_status")
    execute("DROP TYPE IF EXISTS payment_status")
  end
end
