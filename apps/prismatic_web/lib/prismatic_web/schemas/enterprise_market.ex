defmodule PrismaticWeb.Schemas.EnterpriseMarket do
  @moduledoc """
  Market intelligence and competitive analysis schema for enterprise entities.
  Tracks market data, competitive positioning, and market trends.
  """
  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "enterprise_markets" do
    # Foreign key to enterprise entity
    belongs_to(:entity, PrismaticWeb.Schemas.EnterpriseEntity, foreign_key: :entity_id)

    # Market definition and scope
    field(:market_name, :string)
    field(:market_description, :string)

    field(:market_type, Ecto.Enum,
      values: [
        :total_addressable_market,
        :serviceable_addressable_market,
        :serviceable_obtainable_market
      ]
    )

    field(:geographic_scope, Ecto.Enum, values: [:local, :regional, :national, :international, :global])

    field(:market_segment, :string)
    field(:industry_vertical, :string)

    # Market size and growth
    # Current market size in currency
    field(:market_size_current, :decimal)
    # Projected market size
    field(:market_size_projected, :decimal)
    # Annual growth rate percentage
    field(:market_growth_rate, :decimal)
    field(:market_maturity, Ecto.Enum, values: [:emerging, :growth, :mature, :declining])
    field(:market_volatility, Ecto.Enum, values: [:low, :medium, :high])

    # Company positioning
    # Company's market share percentage
    field(:market_share, :decimal)
    field(:market_position, Ecto.Enum, values: [:leader, :challenger, :follower, :niche])
    # Rank among competitors
    field(:competitive_rank, :integer)
    # Brand recognition percentage
    field(:brand_recognition, :decimal)
    # Customer satisfaction score
    field(:customer_satisfaction, :decimal)

    # Competitive landscape
    field(:number_of_competitors, :integer)
    field(:top_competitors, {:array, :string})
    field(:competitive_intensity, Ecto.Enum, values: [:low, :medium, :high, :very_high])
    field(:barriers_to_entry, {:array, :string})
    field(:threats_of_substitutes, {:array, :string})
    field(:supplier_power, Ecto.Enum, values: [:low, :medium, :high])
    field(:buyer_power, Ecto.Enum, values: [:low, :medium, :high])

    # Customer analysis
    field(:target_customer_segments, {:array, :string})
    field(:customer_demographics, :map)
    field(:customer_behavior_patterns, :map)
    field(:customer_lifetime_value, :decimal)
    field(:customer_acquisition_cost, :decimal)
    field(:customer_retention_rate, :decimal)
    field(:net_promoter_score, :decimal)

    # Market trends and dynamics
    field(:market_trends, {:array, :string})
    field(:growth_drivers, {:array, :string})
    field(:market_challenges, {:array, :string})
    field(:technological_trends, {:array, :string})
    field(:regulatory_environment, :string)
    field(:economic_factors, :map)

    # Opportunities and threats
    field(:market_opportunities, {:array, :string})
    field(:market_threats, {:array, :string})
    field(:opportunity_size, :decimal)
    field(:threat_probability, :decimal)
    field(:strategic_recommendations, {:array, :string})

    # Pricing and value proposition
    field(:pricing_strategy, Ecto.Enum, values: [:cost_leadership, :differentiation, :focus, :hybrid])

    field(:average_selling_price, :decimal)
    field(:price_elasticity, :decimal)
    field(:value_proposition, :string)
    field(:unique_selling_points, {:array, :string})

    # Distribution and channels
    field(:distribution_channels, {:array, :string})
    # {"channel_name": effectiveness_score}
    field(:channel_effectiveness, :map)
    field(:go_to_market_strategy, :string)
    field(:sales_approach, Ecto.Enum, values: [:direct, :indirect, :hybrid])

    # Performance metrics
    # Percentage
    field(:market_penetration, :decimal)
    # Percentage
    field(:brand_awareness, :decimal)
    # YoY growth percentage
    field(:market_share_growth, :decimal)
    # Sales win rate percentage
    field(:win_rate, :decimal)
    # Days
    field(:sales_cycle_length, :integer)

    # SWOT analysis
    field(:strengths, {:array, :string})
    field(:weaknesses, {:array, :string})
    field(:opportunities, {:array, :string})
    field(:threats, {:array, :string})
    field(:swot_analysis_date, :date)

    # Forecasting and projections
    field(:market_forecast_model, :string)
    field(:projected_market_share, :decimal)
    field(:revenue_forecast_12m, :decimal)
    # Percentage
    field(:forecast_confidence, :decimal)
    # Best/worst/likely case scenarios
    field(:scenario_analysis, :map)

    # Data sources and validation
    field(:data_sources, {:array, :string})
    field(:research_methodology, :string)
    field(:data_quality_score, :decimal)
    field(:last_updated, :utc_datetime)
    field(:validation_status, Ecto.Enum, values: [:draft, :reviewed, :validated, :published])

    # Geographic and demographic breakdown
    # Revenue/customers by geography
    field(:geographic_distribution, :map)
    # Customer demographics
    field(:demographic_analysis, :map)
    # Customer psychographics
    field(:psychographic_data, :map)

    # Innovation and R&D insights
    field(:innovation_index, :decimal)
    field(:rd_investment_percentage, :decimal)
    field(:patent_landscape, :map)
    field(:technology_adoption_rate, :decimal)

    # Metadata and tracking
    field(:analysis_type, Ecto.Enum,
      values: [:market_entry, :expansion, :competitive, :trend_analysis],
      default: :competitive
    )

    field(:reporting_period, :string)
    field(:currency, :string, default: "USD")
    field(:notes, :string)
    field(:tags, {:array, :string}, default: [])
    field(:created_by, :string)
    field(:reviewed_by, :string)

    timestamps(type: :utc_datetime)
  end

  @required_fields [:entity_id, :market_name, :market_type, :geographic_scope, :analysis_type]
  @optional_fields [
    :market_description,
    :market_segment,
    :industry_vertical,
    :market_size_current,
    :market_size_projected,
    :market_growth_rate,
    :market_maturity,
    :market_volatility,
    :market_share,
    :market_position,
    :competitive_rank,
    :brand_recognition,
    :customer_satisfaction,
    :number_of_competitors,
    :top_competitors,
    :competitive_intensity,
    :barriers_to_entry,
    :threats_of_substitutes,
    :supplier_power,
    :buyer_power,
    :target_customer_segments,
    :customer_demographics,
    :customer_behavior_patterns,
    :customer_lifetime_value,
    :customer_acquisition_cost,
    :customer_retention_rate,
    :net_promoter_score,
    :market_trends,
    :growth_drivers,
    :market_challenges,
    :technological_trends,
    :regulatory_environment,
    :economic_factors,
    :market_opportunities,
    :market_threats,
    :opportunity_size,
    :threat_probability,
    :strategic_recommendations,
    :pricing_strategy,
    :average_selling_price,
    :price_elasticity,
    :value_proposition,
    :unique_selling_points,
    :distribution_channels,
    :channel_effectiveness,
    :go_to_market_strategy,
    :sales_approach,
    :market_penetration,
    :brand_awareness,
    :market_share_growth,
    :win_rate,
    :sales_cycle_length,
    :strengths,
    :weaknesses,
    :opportunities,
    :threats,
    :swot_analysis_date,
    :market_forecast_model,
    :projected_market_share,
    :revenue_forecast_12m,
    :forecast_confidence,
    :scenario_analysis,
    :data_sources,
    :research_methodology,
    :data_quality_score,
    :last_updated,
    :validation_status,
    :geographic_distribution,
    :demographic_analysis,
    :psychographic_data,
    :innovation_index,
    :rd_investment_percentage,
    :patent_landscape,
    :technology_adoption_rate,
    :reporting_period,
    :currency,
    :notes,
    :tags,
    :created_by,
    :reviewed_by
  ]

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(market, attrs) do
    market
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:market_name, min: 1, max: 255)
    |> validate_number(:market_share, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:market_growth_rate, greater_than_or_equal_to: -100)
    |> validate_number(:brand_recognition,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:customer_satisfaction,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:forecast_confidence,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_currency_format()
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

  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    changeset(%__MODULE__{}, attrs)
  end

  # Market analytics queries
  @spec competitive_positioning_query(term()) :: term()
  def competitive_positioning_query(entity_id) do
    from(m in __MODULE__,
      where: m.entity_id == ^entity_id,
      select: %{
        market_share: m.market_share,
        market_position: m.market_position,
        competitive_rank: m.competitive_rank,
        brand_recognition: m.brand_recognition,
        customer_satisfaction: m.customer_satisfaction
      },
      order_by: [desc: m.last_updated],
      limit: 1
    )
  end

  @spec market_trends_query(term(), term(), term()) :: term()
  def market_trends_query(entity_id, start_date, end_date) do
    from(m in __MODULE__,
      where:
        m.entity_id == ^entity_id and
          m.inserted_at >= ^start_date and
          m.inserted_at <= ^end_date,
      select: %{
        date: m.inserted_at,
        market_share: m.market_share,
        market_size: m.market_size_current,
        growth_rate: m.market_growth_rate
      },
      order_by: [asc: m.inserted_at]
    )
  end
end
