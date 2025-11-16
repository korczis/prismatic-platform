defmodule PrismaticWeb.Schemas.EnterpriseDependency do
  @moduledoc """
  Dependency mapping and analysis schema for enterprise entities.
  Tracks system dependencies, business process dependencies, and vendor relationships.
  """
  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "enterprise_dependencies" do
    # Foreign key to enterprise entity
    belongs_to(:entity, PrismaticWeb.Schemas.EnterpriseEntity, foreign_key: :entity_id)

    # Dependency identification
    field(:dependency_name, :string)
    field(:dependency_description, :string)

    field(:dependency_type, Ecto.Enum,
      values: [:system, :process, :vendor, :infrastructure, :data, :human, :regulatory]
    )

    # More granular categorization
    field(:dependency_category, :string)
    # External system ID or reference
    field(:external_reference, :string)

    # Dependency characteristics
    field(:criticality, Ecto.Enum, values: [:low, :medium, :high, :critical])
    field(:business_impact, Ecto.Enum, values: [:minimal, :low, :medium, :high, :severe])
    field(:operational_impact, :string)
    field(:financial_impact_per_hour, :decimal)
    # RTO in minutes
    field(:recovery_time_objective, :integer)
    # RPO in minutes
    field(:recovery_point_objective, :integer)

    # Dependency relationship
    # What depends on this
    field(:dependent_system, :string)
    # What this depends on
    field(:dependency_source, :string)

    field(:relationship_type, Ecto.Enum, values: [:one_to_one, :one_to_many, :many_to_one, :many_to_many])

    field(:dependency_direction, Ecto.Enum, values: [:inbound, :outbound, :bidirectional])

    # Vendor and supplier information
    field(:vendor_name, :string)
    field(:vendor_contact, :string)
    field(:vendor_criticality, Ecto.Enum, values: [:low, :medium, :high, :strategic])
    # Contract information
    field(:contract_details, :map)
    # Service level agreements
    field(:sla_requirements, :map)
    field(:vendor_risk_score, :decimal)

    # Technical specifications
    field(:technology_stack, {:array, :string})
    field(:api_endpoints, {:array, :string})
    field(:data_formats, {:array, :string})

    field(:integration_method, Ecto.Enum, values: [:api, :database, :file_transfer, :messaging, :webhook, :manual])

    field(:authentication_method, :string)
    field(:data_volume_daily, :decimal)

    # Availability and performance
    # Required uptime percentage
    field(:availability_requirement, :decimal)
    # Actual uptime percentage
    field(:current_availability, :decimal)
    # Performance metrics baseline
    field(:performance_baseline, :map)
    # Capacity constraints
    field(:capacity_limits, :map)
    field(:scaling_characteristics, :string)

    # Risk assessment
    # Percentage
    field(:failure_probability, :decimal)
    field(:single_point_of_failure, :boolean, default: false)
    field(:backup_alternatives, {:array, :string})
    field(:mitigation_strategies, {:array, :string})
    field(:contingency_plan, :string)
    field(:last_failure_date, :date)
    # e.g., "monthly", "quarterly"
    field(:failure_frequency, :string)

    # Monitoring and health
    field(:monitoring_status, Ecto.Enum, values: [:not_monitored, :basic, :comprehensive, :real_time])

    field(:health_check_url, :string)
    field(:monitoring_tools, {:array, :string})
    field(:alert_thresholds, :map)
    field(:escalation_procedures, :string)

    # Compliance and security
    field(:security_classification, Ecto.Enum, values: [:public, :internal, :confidential, :restricted])

    field(:compliance_requirements, {:array, :string})
    field(:data_protection_level, :string)
    field(:audit_requirements, :string)
    field(:security_controls, {:array, :string})

    # Cost and economics
    field(:monthly_cost, :decimal)
    field(:setup_cost, :decimal)
    field(:maintenance_cost_annual, :decimal)
    field(:cost_per_transaction, :decimal)
    field(:cost_optimization_opportunities, :string)

    # Lifecycle management
    field(:deployment_date, :date)
    # Years
    field(:expected_lifecycle, :integer)
    field(:end_of_life_date, :date)
    field(:upgrade_schedule, :string)
    field(:deprecation_plan, :string)

    # Change management
    field(:change_frequency, Ecto.Enum, values: [:static, :infrequent, :regular, :frequent, :continuous])

    field(:change_impact_assessment, :string)
    field(:testing_requirements, :string)
    field(:rollback_procedures, :string)
    field(:change_approval_process, :string)

    # Documentation and knowledge
    field(:documentation_links, {:array, :string})
    field(:technical_contacts, {:array, :string})
    field(:business_contacts, {:array, :string})
    field(:runbooks, {:array, :string})
    field(:troubleshooting_guides, {:array, :string})

    # Analytics and reporting
    field(:usage_statistics, :map)
    field(:performance_trends, :map)
    field(:cost_trends, :map)
    field(:reliability_metrics, :map)
    field(:business_value_metrics, :map)

    # Network and infrastructure
    field(:network_requirements, :map)
    # Mbps
    field(:bandwidth_usage, :decimal)
    # milliseconds
    field(:latency_requirements, :integer)
    field(:geographic_distribution, {:array, :string})

    field(:disaster_recovery_tier, Ecto.Enum, values: [:tier_0, :tier_1, :tier_2, :tier_3, :tier_4])

    # Business continuity
    field(:business_continuity_plan, :string)
    field(:alternative_solutions, {:array, :string})
    field(:manual_workarounds, :string)
    field(:business_impact_tolerance, :string)
    # Minutes
    field(:maximum_tolerable_downtime, :integer)

    # Metadata and tracking
    field(:dependency_status, Ecto.Enum,
      values: [:active, :inactive, :deprecated, :planned, :decommissioned],
      default: :active
    )

    field(:last_reviewed_date, :date)
    field(:next_review_date, :date)
    field(:review_frequency, Ecto.Enum, values: [:monthly, :quarterly, :bi_annually, :annually])
    field(:data_quality_score, :decimal)
    field(:completeness_score, :decimal)

    # Custom fields and metadata
    field(:custom_attributes, :map)
    field(:notes, :string)
    field(:tags, {:array, :string}, default: [])
    field(:created_by, :string)
    field(:last_updated_by, :string)

    timestamps(type: :utc_datetime)
  end

  @required_fields [
    :entity_id,
    :dependency_name,
    :dependency_type,
    :criticality,
    :business_impact
  ]
  @optional_fields [
    :dependency_description,
    :dependency_category,
    :external_reference,
    :operational_impact,
    :financial_impact_per_hour,
    :recovery_time_objective,
    :recovery_point_objective,
    :dependent_system,
    :dependency_source,
    :relationship_type,
    :dependency_direction,
    :vendor_name,
    :vendor_contact,
    :vendor_criticality,
    :contract_details,
    :sla_requirements,
    :vendor_risk_score,
    :technology_stack,
    :api_endpoints,
    :data_formats,
    :integration_method,
    :authentication_method,
    :data_volume_daily,
    :availability_requirement,
    :current_availability,
    :performance_baseline,
    :capacity_limits,
    :scaling_characteristics,
    :failure_probability,
    :single_point_of_failure,
    :backup_alternatives,
    :mitigation_strategies,
    :contingency_plan,
    :last_failure_date,
    :failure_frequency,
    :monitoring_status,
    :health_check_url,
    :monitoring_tools,
    :alert_thresholds,
    :escalation_procedures,
    :security_classification,
    :compliance_requirements,
    :data_protection_level,
    :audit_requirements,
    :security_controls,
    :monthly_cost,
    :setup_cost,
    :maintenance_cost_annual,
    :cost_per_transaction,
    :cost_optimization_opportunities,
    :deployment_date,
    :expected_lifecycle,
    :end_of_life_date,
    :upgrade_schedule,
    :deprecation_plan,
    :change_frequency,
    :change_impact_assessment,
    :testing_requirements,
    :rollback_procedures,
    :change_approval_process,
    :documentation_links,
    :technical_contacts,
    :business_contacts,
    :runbooks,
    :troubleshooting_guides,
    :usage_statistics,
    :performance_trends,
    :cost_trends,
    :reliability_metrics,
    :business_value_metrics,
    :network_requirements,
    :bandwidth_usage,
    :latency_requirements,
    :geographic_distribution,
    :disaster_recovery_tier,
    :business_continuity_plan,
    :alternative_solutions,
    :manual_workarounds,
    :business_impact_tolerance,
    :maximum_tolerable_downtime,
    :dependency_status,
    :last_reviewed_date,
    :next_review_date,
    :review_frequency,
    :data_quality_score,
    :completeness_score,
    :custom_attributes,
    :notes,
    :tags,
    :created_by,
    :last_updated_by
  ]

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(dependency, attrs) do
    dependency
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:dependency_name, min: 1, max: 255)
    |> validate_number(:failure_probability,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:availability_requirement,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:current_availability,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_number(:vendor_risk_score,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_format(:health_check_url, ~r/^https?:\/\/.+/, message: "must be a valid URL")
    |> validate_date_consistency()
    |> foreign_key_constraint(:entity_id)
  end

  defp validate_date_consistency(changeset) do
    last_review = get_change(changeset, :last_reviewed_date)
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

  # Dependency analytics queries
  @spec critical_dependencies_query(term()) :: term()
  def critical_dependencies_query(entity_id) do
    from(d in __MODULE__,
      where:
        d.entity_id == ^entity_id and
          d.criticality in [:high, :critical] and
          d.dependency_status == :active,
      select: d,
      order_by: [desc: d.criticality, desc: d.financial_impact_per_hour]
    )
  end

  @spec dependency_health_overview_query(term()) :: term()
  def dependency_health_overview_query(entity_id) do
    from(d in __MODULE__,
      where:
        d.entity_id == ^entity_id and
          d.dependency_status == :active,
      group_by: [d.criticality, d.dependency_type],
      select: %{
        criticality: d.criticality,
        dependency_type: d.dependency_type,
        count: count(d.id),
        avg_availability: avg(d.current_availability),
        total_monthly_cost: sum(d.monthly_cost)
      }
    )
  end

  @spec vendor_risk_analysis_query(term()) :: term()
  def vendor_risk_analysis_query(entity_id) do
    from(d in __MODULE__,
      where:
        d.entity_id == ^entity_id and
          not is_nil(d.vendor_name) and
          d.dependency_status == :active,
      group_by: [d.vendor_name, d.vendor_criticality],
      select: %{
        vendor_name: d.vendor_name,
        vendor_criticality: d.vendor_criticality,
        dependency_count: count(d.id),
        total_monthly_cost: sum(d.monthly_cost),
        avg_risk_score: avg(d.vendor_risk_score),
        critical_dependencies: d.id |> count(:distinct) |> filter(d.criticality == :critical)
      },
      order_by: [desc: avg(d.vendor_risk_score)]
    )
  end
end
