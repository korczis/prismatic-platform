defmodule PrismaticWeb.Schemas.EnterpriseRevenue do
  @moduledoc """
  Revenue analytics and forecasting schema for enterprise entities.
  Tracks detailed revenue streams, customer segments, and forecasting models.
  """
  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "enterprise_revenues" do
    # Foreign key to enterprise entity
    belongs_to(:entity, PrismaticWeb.Schemas.EnterpriseEntity, foreign_key: :entity_id)

    # Revenue period and classification
    field(:revenue_date, :date)

    field(:revenue_type, Ecto.Enum,
      values: [:product_sales, :service_revenue, :subscription, :licensing, :commission, :other]
    )

    # More granular categorization
    field(:revenue_category, :string)
    field(:revenue_amount, :decimal)
    field(:currency, :string, default: "USD")

    # Customer and market segmentation
    field(:customer_segment, Ecto.Enum, values: [:enterprise, :mid_market, :smb, :consumer, :government])

    field(:geographic_region, :string)
    field(:sales_channel, Ecto.Enum, values: [:direct, :partner, :online, :retail, :reseller])
    # Reference to customer system
    field(:customer_id, :string)
    field(:customer_type, Ecto.Enum, values: [:new, :existing, :expansion, :renewal])

    # Product and service details
    field(:product_line, :string)
    field(:product_category, :string)
    field(:sku, :string)
    field(:quantity, :decimal)
    field(:unit_price, :decimal)
    field(:discount_amount, :decimal, default: 0)
    field(:discount_percentage, :decimal, default: 0)

    # Recurring revenue specifics
    field(:is_recurring, :boolean, default: false)
    field(:subscription_period, Ecto.Enum, values: [:monthly, :quarterly, :annual, :multi_year])
    field(:contract_value, :decimal)
    field(:contract_duration_months, :integer)
    # percentage
    field(:renewal_probability, :decimal)

    # Sales and performance metrics
    field(:sales_rep_id, :string)
    field(:sales_team, :string)
    field(:deal_size_category, Ecto.Enum, values: [:small, :medium, :large, :enterprise])
    field(:sales_cycle_days, :integer)
    field(:close_date, :date)
    field(:opportunity_source, :string)

    # Financial impact
    # percentage
    field(:gross_margin, :decimal)
    field(:commission_amount, :decimal)
    field(:cost_of_acquisition, :decimal)

    # Forecasting and prediction
    field(:forecast_category, Ecto.Enum, values: [:committed, :best_case, :most_likely, :worst_case])

    # percentage
    field(:forecast_confidence, :decimal)
    field(:predicted_amount, :decimal)
    # e.g., "linear_regression", "arima", "neural_network"
    field(:prediction_model, :string)
    field(:seasonal_factor, :decimal)

    # Churn and retention analysis
    field(:churn_risk_score, :decimal)
    field(:expansion_opportunity, :decimal)
    # percentage
    field(:cross_sell_potential, :decimal)
    # percentage
    field(:upsell_potential, :decimal)

    # Attribution and tracking
    field(:marketing_campaign, :string)
    field(:lead_source, :string)
    # Detailed attribution information
    field(:attribution_data, :map)

    # Quality and validation
    field(:revenue_status, Ecto.Enum,
      values: [:recognized, :deferred, :pending, :disputed],
      default: :recognized
    )

    field(:payment_status, Ecto.Enum,
      values: [:paid, :pending, :overdue, :disputed],
      default: :pending
    )

    field(:payment_terms, :string)
    field(:invoice_number, :string)

    # Metadata and notes
    field(:notes, :string)
    field(:tags, {:array, :string}, default: [])
    field(:data_source, :string)
    field(:external_reference, :string)

    timestamps(type: :utc_datetime)
  end

  @required_fields [:entity_id, :revenue_date, :revenue_type, :revenue_amount]
  @optional_fields [
    :revenue_category,
    :currency,
    :customer_segment,
    :geographic_region,
    :sales_channel,
    :customer_id,
    :customer_type,
    :product_line,
    :product_category,
    :sku,
    :quantity,
    :unit_price,
    :discount_amount,
    :discount_percentage,
    :is_recurring,
    :subscription_period,
    :contract_value,
    :contract_duration_months,
    :renewal_probability,
    :sales_rep_id,
    :sales_team,
    :deal_size_category,
    :sales_cycle_days,
    :close_date,
    :opportunity_source,
    :gross_margin,
    :commission_amount,
    :cost_of_acquisition,
    :forecast_category,
    :forecast_confidence,
    :predicted_amount,
    :prediction_model,
    :seasonal_factor,
    :churn_risk_score,
    :expansion_opportunity,
    :cross_sell_potential,
    :upsell_potential,
    :marketing_campaign,
    :lead_source,
    :attribution_data,
    :revenue_status,
    :payment_status,
    :payment_terms,
    :invoice_number,
    :notes,
    :tags,
    :data_source,
    :external_reference
  ]

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(revenue, attrs) do
    revenue
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:revenue_amount, greater_than: 0)
    |> validate_number(:quantity, greater_than_or_equal_to: 0)
    |> validate_number(:unit_price, greater_than_or_equal_to: 0)
    |> validate_number(:discount_percentage,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:renewal_probability,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:forecast_confidence,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_currency_format()
    |> calculate_derived_fields()
    |> foreign_key_constraint(:entity_id)
  end

  defp validate_currency_format(changeset) do
    currency = get_change(changeset, :currency)

    if currency && String.length(currency) != 3 do
      add_error(changeset, :currency, "must be a valid 3-letter currency code")
    else
      changeset
    end
  end

  defp calculate_derived_fields(changeset) do
    # Calculate net revenue after discounts
    revenue_amount = get_field(changeset, :revenue_amount)
    discount_amount = get_field(changeset, :discount_amount) || Decimal.new(0)

    if revenue_amount && Decimal.gt?(revenue_amount, 0) do
      net_revenue = Decimal.sub(revenue_amount, discount_amount)
      put_change(changeset, :revenue_amount, net_revenue)
    else
      changeset
    end
  end

  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    changeset(%__MODULE__{}, attrs)
  end

  # Revenue analytics queries
  @spec revenue_by_period_query(term(), term(), term()) :: term()
  def revenue_by_period_query(entity_id, start_date, end_date) do
    from(r in __MODULE__,
      where:
        r.entity_id == ^entity_id and
          r.revenue_date >= ^start_date and
          r.revenue_date <= ^end_date,
      group_by: [fragment("date_trunc('month', ?)", r.revenue_date)],
      select: %{
        period: fragment("date_trunc('month', ?)", r.revenue_date),
        total_revenue: sum(r.revenue_amount),
        transaction_count: count(r.id)
      },
      order_by: [asc: fragment("date_trunc('month', ?)", r.revenue_date)]
    )
  end

  @spec revenue_by_segment_query(term(), term(), term()) :: term()
  def revenue_by_segment_query(entity_id, start_date, end_date) do
    from(r in __MODULE__,
      where:
        r.entity_id == ^entity_id and
          r.revenue_date >= ^start_date and
          r.revenue_date <= ^end_date,
      group_by: [r.customer_segment],
      select: %{
        segment: r.customer_segment,
        total_revenue: sum(r.revenue_amount),
        average_deal_size: avg(r.revenue_amount),
        customer_count: count(r.customer_id, :distinct)
      },
      order_by: [desc: sum(r.revenue_amount)]
    )
  end
end
