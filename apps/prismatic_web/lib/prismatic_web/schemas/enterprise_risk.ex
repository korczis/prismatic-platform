defmodule PrismaticWeb.Schemas.EnterpriseRisk do
  @moduledoc """
  Risk assessment and management schema for enterprise entities.
  Tracks risk factors, assessments, mitigation strategies, and compliance status.
  """
  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "enterprise_risks" do
    # Foreign key to enterprise entity
    belongs_to(:entity, PrismaticWeb.Schemas.EnterpriseEntity, foreign_key: :entity_id)

    # Risk identification
    field(:risk_name, :string)
    field(:risk_description, :string)

    field(:risk_category, Ecto.Enum,
      values: [
        :financial,
        :operational,
        :strategic,
        :compliance,
        :reputation,
        :technology,
        :market,
        :legal
      ]
    )

    field(:risk_subcategory, :string)
    field(:risk_type, Ecto.Enum, values: [:internal, :external, :hybrid])

    # Risk assessment
    # 0-100 percentage
    field(:probability, :decimal)
    # 0-100 scale
    field(:impact_score, :decimal)
    # calculated: probability * impact
    field(:risk_score, :decimal)
    field(:risk_level, Ecto.Enum, values: [:low, :medium, :high, :critical])
    # relative ranking within entity
    field(:risk_ranking, :integer)

    # Impact analysis
    field(:financial_impact_min, :decimal)
    field(:financial_impact_max, :decimal)
    field(:financial_impact_expected, :decimal)
    field(:operational_impact, :string)
    field(:reputation_impact, :string)
    field(:regulatory_impact, :string)

    # Timeline and frequency
    # <3m, 3-12m, 1-3y, >3y
    field(:time_horizon, Ecto.Enum, values: [:immediate, :short_term, :medium_term, :long_term])
    field(:frequency, Ecto.Enum, values: [:rare, :unlikely, :possible, :likely, :almost_certain])
    field(:last_occurrence, :date)
    field(:average_frequency_months, :integer)

    # Risk status and monitoring
    field(:status, Ecto.Enum,
      values: [:identified, :assessed, :monitored, :mitigated, :accepted, :transferred, :avoided],
      default: :identified
    )

    field(:monitoring_frequency, Ecto.Enum, values: [:daily, :weekly, :monthly, :quarterly, :annually])

    field(:next_review_date, :date)
    field(:last_review_date, :date)

    # Mitigation and control
    field(:mitigation_strategy, :string)
    field(:control_measures, {:array, :string})
    field(:responsible_person, :string)
    field(:responsible_department, :string)
    field(:mitigation_cost, :decimal)
    field(:mitigation_timeline, :string)

    field(:mitigation_status, Ecto.Enum,
      values: [:not_started, :in_progress, :completed, :ongoing],
      default: :not_started
    )

    # 0-100 percentage
    field(:mitigation_effectiveness, :decimal)

    # Compliance and regulatory
    field(:regulatory_requirement, :string)

    field(:compliance_status, Ecto.Enum, values: [:compliant, :non_compliant, :partially_compliant, :under_review])

    field(:audit_findings, :string)
    field(:corrective_actions, {:array, :string})
    field(:compliance_deadline, :date)

    # Risk appetite and tolerance
    field(:risk_appetite, Ecto.Enum, values: [:risk_averse, :risk_neutral, :risk_seeking])
    field(:risk_tolerance_threshold, :decimal)
    field(:acceptable_risk_level, Ecto.Enum, values: [:low, :medium, :high])

    # Interconnections and dependencies
    # References to other risk IDs
    field(:related_risks, {:array, :binary_id})
    # {"risk_id": correlation_coefficient}
    field(:risk_correlations, :map)
    field(:cascading_effects, :string)
    field(:systemic_risk_indicator, :boolean, default: false)

    # Key risk indicators (KRIs)
    # {"indicator_name": {"value": 123, "threshold": 100, "status": "amber"}}
    field(:key_risk_indicators, :map)
    field(:kri_threshold_breaches, :integer, default: 0)
    field(:early_warning_signals, {:array, :string})

    # Historical data and trends
    field(:risk_trend, Ecto.Enum, values: [:increasing, :stable, :decreasing])
    # Time series data of risk scores
    field(:historical_data, :map)
    # Industry benchmarks and comparisons
    field(:benchmark_data, :map)

    # Documentation and reporting
    field(:risk_register_entry, :string)
    field(:incident_reports, {:array, :string})
    field(:lessons_learned, :string)
    field(:communication_plan, :string)
    field(:escalation_criteria, :string)

    # Metadata
    field(:data_source, :string)
    field(:assessment_methodology, :string)
    # percentage
    field(:confidence_level, :decimal)
    field(:notes, :string)
    field(:tags, {:array, :string}, default: [])

    # Audit trail
    field(:created_by, :string)
    field(:last_updated_by, :string)
    field(:version, :integer, default: 1)

    timestamps(type: :utc_datetime)
  end

  @required_fields [
    :entity_id,
    :risk_name,
    :risk_category,
    :probability,
    :impact_score,
    :risk_level
  ]
  @optional_fields [
    :risk_description,
    :risk_subcategory,
    :risk_type,
    :risk_score,
    :risk_ranking,
    :financial_impact_min,
    :financial_impact_max,
    :financial_impact_expected,
    :operational_impact,
    :reputation_impact,
    :regulatory_impact,
    :time_horizon,
    :frequency,
    :last_occurrence,
    :average_frequency_months,
    :status,
    :monitoring_frequency,
    :next_review_date,
    :last_review_date,
    :mitigation_strategy,
    :control_measures,
    :responsible_person,
    :responsible_department,
    :mitigation_cost,
    :mitigation_timeline,
    :mitigation_status,
    :mitigation_effectiveness,
    :regulatory_requirement,
    :compliance_status,
    :audit_findings,
    :corrective_actions,
    :compliance_deadline,
    :risk_appetite,
    :risk_tolerance_threshold,
    :acceptable_risk_level,
    :related_risks,
    :risk_correlations,
    :cascading_effects,
    :systemic_risk_indicator,
    :key_risk_indicators,
    :kri_threshold_breaches,
    :early_warning_signals,
    :risk_trend,
    :historical_data,
    :benchmark_data,
    :risk_register_entry,
    :incident_reports,
    :lessons_learned,
    :communication_plan,
    :escalation_criteria,
    :data_source,
    :assessment_methodology,
    :confidence_level,
    :notes,
    :tags,
    :created_by,
    :last_updated_by,
    :version
  ]

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(risk, attrs) do
    risk
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:risk_name, min: 1, max: 255)
    |> validate_number(:probability, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:impact_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> validate_number(:mitigation_effectiveness,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:confidence_level, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> calculate_risk_score()
    |> determine_risk_level()
    |> validate_date_consistency()
    |> foreign_key_constraint(:entity_id)
  end

  defp calculate_risk_score(changeset) do
    probability = get_field(changeset, :probability)
    impact_score = get_field(changeset, :impact_score)

    if probability && impact_score do
      # Risk score = (Probability * Impact) / 100
      risk_score = probability |> Decimal.mult(impact_score) |> Decimal.div(100)
      put_change(changeset, :risk_score, risk_score)
    else
      changeset
    end
  end

  defp determine_risk_level(changeset) do
    risk_score = get_field(changeset, :risk_score)

    if risk_score do
      level =
        cond do
          Decimal.gte?(risk_score, 75) -> :critical
          Decimal.gte?(risk_score, 50) -> :high
          Decimal.gte?(risk_score, 25) -> :medium
          true -> :low
        end

      put_change(changeset, :risk_level, level)
    else
      changeset
    end
  end

  defp validate_date_consistency(changeset) do
    last_review = get_change(changeset, :last_review_date)
    next_review = get_change(changeset, :next_review_date)

    if last_review && next_review && Date.after?(last_review, next_review) do
      add_error(changeset, :next_review_date, "must be after last review date")
    else
      changeset
    end
  end

  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    changeset(%__MODULE__{}, attrs)
  end

  # Risk analytics queries
  @spec risk_dashboard_query(term()) :: term()
  def risk_dashboard_query(entity_id) do
    from(r in __MODULE__,
      where: r.entity_id == ^entity_id,
      group_by: [r.risk_level, r.risk_category],
      select: %{
        risk_level: r.risk_level,
        risk_category: r.risk_category,
        count: count(r.id),
        avg_score: avg(r.risk_score),
        max_impact: max(r.financial_impact_expected)
      }
    )
  end

  @spec overdue_reviews_query(term()) :: term()
  def overdue_reviews_query(entity_id) do
    today = Date.utc_today()

    from(r in __MODULE__,
      where:
        r.entity_id == ^entity_id and
          r.next_review_date < ^today,
      select: r,
      order_by: [asc: r.next_review_date, desc: r.risk_score]
    )
  end

  @spec top_risks_query(term(), term()) :: term()
  def top_risks_query(entity_id, limit \\ 10) do
    from(r in __MODULE__,
      where:
        r.entity_id == ^entity_id and
          r.status in [:identified, :assessed, :monitored],
      select: r,
      order_by: [desc: r.risk_score, desc: r.financial_impact_expected],
      limit: ^limit
    )
  end
end
