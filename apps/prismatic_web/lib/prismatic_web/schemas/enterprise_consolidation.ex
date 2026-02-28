defmodule PrismaticWeb.Schemas.EnterpriseConsolidation do
  @moduledoc """
  M&A consolidation and integration tracking schema for enterprise entities.
  Manages merger, acquisition, integration processes, and synergy realization.
  """
  use Ecto.Schema

  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "enterprise_consolidations" do
    # Foreign key to enterprise entity (acquirer)
    belongs_to(:entity, PrismaticWeb.Schemas.EnterpriseEntity, foreign_key: :entity_id)

    # Consolidation identification
    field(:consolidation_name, :string)
    field(:consolidation_description, :string)

    field(:consolidation_type, Ecto.Enum,
      values: [:merger, :acquisition, :joint_venture, :spin_off, :divestiture, :integration]
    )

    field(:transaction_value, :decimal)
    field(:currency, :string, default: "USD")

    # Target entity information
    field(:target_entity_name, :string)
    field(:target_entity_industry, :string)

    field(:target_entity_size, Ecto.Enum, values: [:startup, :small, :medium, :large, :enterprise])

    field(:target_entity_revenue, :decimal)
    field(:target_entity_employees, :integer)
    field(:target_entity_locations, {:array, :string})

    # Strategic rationale
    field(:strategic_objectives, {:array, :string})
    field(:business_rationale, :string)
    field(:competitive_advantages, {:array, :string})
    field(:market_expansion_goals, {:array, :string})
    field(:technology_acquisition_goals, {:array, :string})
    field(:talent_acquisition_goals, {:array, :string})

    # Timeline and phases
    field(:announcement_date, :date)
    field(:expected_closing_date, :date)
    field(:actual_closing_date, :date)
    field(:integration_start_date, :date)
    field(:target_completion_date, :date)
    field(:actual_completion_date, :date)

    field(:current_phase, Ecto.Enum,
      values: [
        :planning,
        :due_diligence,
        :negotiation,
        :regulatory_approval,
        :closing,
        :integration,
        :completed,
        :cancelled
      ]
    )

    # Due diligence findings
    field(:due_diligence_status, Ecto.Enum, values: [:not_started, :in_progress, :completed, :issues_identified])

    field(:financial_dd_findings, :map)
    field(:legal_dd_findings, :map)
    field(:operational_dd_findings, :map)
    field(:technology_dd_findings, :map)
    field(:hr_dd_findings, :map)
    field(:environmental_dd_findings, :map)
    field(:risk_assessment_findings, :map)

    # Financial projections and actual results
    field(:projected_synergies, :decimal)
    field(:cost_synergies_projected, :decimal)
    field(:revenue_synergies_projected, :decimal)
    field(:actual_synergies_realized, :decimal)
    # percentage
    field(:synergy_realization_rate, :decimal)
    field(:integration_costs_projected, :decimal)
    field(:integration_costs_actual, :decimal)
    field(:payback_period_months, :integer)

    # Integration progress tracking
    # percentage
    field(:integration_progress, :decimal, default: 0)
    field(:systems_integration_progress, :decimal, default: 0)
    field(:process_integration_progress, :decimal, default: 0)
    field(:culture_integration_progress, :decimal, default: 0)
    field(:brand_integration_progress, :decimal, default: 0)

    # Integration workstreams
    # {"workstream_name": {"status": "in_progress", "progress": 65, "owner": "John Doe"}}
    field(:workstreams, :map)
    field(:critical_milestones, :map)
    field(:integration_challenges, {:array, :string})
    field(:lessons_learned, {:array, :string})

    # Organizational impact
    field(:employee_retention_rate, :decimal)
    field(:key_talent_retention, :decimal)
    field(:organizational_restructuring, :string)
    field(:role_eliminations, :integer)
    field(:new_role_creations, :integer)
    field(:training_programs_delivered, :integer)

    # Cultural integration
    field(:cultural_assessment_score, :decimal)
    field(:cultural_integration_initiatives, {:array, :string})
    field(:employee_engagement_score, :decimal)
    field(:change_management_effectiveness, :decimal)

    # Technology and systems integration
    field(:it_systems_consolidated, :integer)

    field(:data_migration_status, Ecto.Enum, values: [:not_started, :in_progress, :completed, :failed])

    field(:application_rationalization, :map)
    field(:infrastructure_consolidation, :map)
    field(:security_integration_status, :string)

    # Regulatory and compliance
    field(:regulatory_approvals_required, {:array, :string})
    field(:regulatory_approvals_received, {:array, :string})
    field(:compliance_integration_status, :string)
    field(:regulatory_conditions, {:array, :string})
    field(:antitrust_considerations, :string)

    # Financial performance post-consolidation
    field(:combined_revenue_12m, :decimal)
    field(:combined_ebitda_12m, :decimal)
    field(:cost_savings_realized, :decimal)
    field(:revenue_enhancement_realized, :decimal)
    field(:market_share_impact, :decimal)

    # Risk management
    # {"risk_name": {"probability": 30, "impact": "high", "mitigation": "..."}}
    field(:integration_risks, :map)
    field(:risk_mitigation_actions, {:array, :string})
    field(:contingency_plans, :string)
    field(:critical_success_factors, {:array, :string})

    # Stakeholder management
    field(:customer_retention_rate, :decimal)
    field(:supplier_relationship_status, :string)
    field(:investor_communication_plan, :string)
    field(:employee_communication_plan, :string)
    field(:external_communication_strategy, :string)

    # Performance measurement
    field(:success_metrics, :map)
    field(:kpi_dashboard, :map)
    field(:scorecard_status, :string)
    field(:value_creation_metrics, :map)
    field(:benchmark_comparisons, :map)

    # Project management
    field(:project_manager, :string)
    field(:steering_committee, {:array, :string})
    field(:integration_team_size, :integer)
    field(:external_advisors, {:array, :string})
    field(:project_budget, :decimal)
    field(:budget_utilization, :decimal)

    # Communication and change management
    field(:communication_frequency, :string)
    field(:town_halls_conducted, :integer)
    field(:training_hours_delivered, :integer)
    field(:change_resistance_level, Ecto.Enum, values: [:low, :medium, :high])
    field(:change_adoption_rate, :decimal)

    # Market and competitive impact
    field(:market_reaction, :string)
    field(:competitor_responses, {:array, :string})
    field(:industry_impact_assessment, :string)
    field(:customer_market_feedback, :string)

    # Legal and contractual
    field(:legal_structure_post_transaction, :string)
    field(:tax_optimization_structure, :string)
    field(:intellectual_property_integration, :string)
    field(:contract_novation_status, :string)

    # Quality assurance and governance
    field(:integration_governance_model, :string)
    field(:quality_assurance_processes, {:array, :string})
    field(:audit_trail, :map)
    field(:approval_workflows, :map)

    # Documentation and knowledge management
    field(:integration_playbook, :string)
    field(:documentation_repository, :string)
    field(:knowledge_transfer_sessions, :integer)
    field(:best_practices_documented, {:array, :string})

    # Status and metadata
    field(:consolidation_status, Ecto.Enum,
      values: [:planned, :active, :completed, :cancelled, :on_hold],
      default: :planned
    )

    field(:overall_health_score, :decimal)
    field(:executive_sponsor, :string)
    field(:last_steering_committee_date, :date)
    field(:next_milestone_date, :date)

    # Custom fields and metadata
    field(:custom_metrics, :map)
    field(:notes, :string)
    field(:tags, {:array, :string}, default: [])
    field(:created_by, :string)
    field(:last_updated_by, :string)

    timestamps(type: :utc_datetime)
  end

  @required_fields [
    :entity_id,
    :consolidation_name,
    :consolidation_type,
    :target_entity_name,
    :current_phase
  ]
  @optional_fields [
    :consolidation_description,
    :transaction_value,
    :currency,
    :target_entity_industry,
    :target_entity_size,
    :target_entity_revenue,
    :target_entity_employees,
    :target_entity_locations,
    :strategic_objectives,
    :business_rationale,
    :competitive_advantages,
    :market_expansion_goals,
    :technology_acquisition_goals,
    :talent_acquisition_goals,
    :announcement_date,
    :expected_closing_date,
    :actual_closing_date,
    :integration_start_date,
    :target_completion_date,
    :actual_completion_date,
    :due_diligence_status,
    :financial_dd_findings,
    :legal_dd_findings,
    :operational_dd_findings,
    :technology_dd_findings,
    :hr_dd_findings,
    :environmental_dd_findings,
    :risk_assessment_findings,
    :projected_synergies,
    :cost_synergies_projected,
    :revenue_synergies_projected,
    :actual_synergies_realized,
    :synergy_realization_rate,
    :integration_costs_projected,
    :integration_costs_actual,
    :payback_period_months,
    :integration_progress,
    :systems_integration_progress,
    :process_integration_progress,
    :culture_integration_progress,
    :brand_integration_progress,
    :workstreams,
    :critical_milestones,
    :integration_challenges,
    :lessons_learned,
    :employee_retention_rate,
    :key_talent_retention,
    :organizational_restructuring,
    :role_eliminations,
    :new_role_creations,
    :training_programs_delivered,
    :cultural_assessment_score,
    :cultural_integration_initiatives,
    :employee_engagement_score,
    :change_management_effectiveness,
    :it_systems_consolidated,
    :data_migration_status,
    :application_rationalization,
    :infrastructure_consolidation,
    :security_integration_status,
    :regulatory_approvals_required,
    :regulatory_approvals_received,
    :compliance_integration_status,
    :regulatory_conditions,
    :antitrust_considerations,
    :combined_revenue_12m,
    :combined_ebitda_12m,
    :cost_savings_realized,
    :revenue_enhancement_realized,
    :market_share_impact,
    :integration_risks,
    :risk_mitigation_actions,
    :contingency_plans,
    :critical_success_factors,
    :customer_retention_rate,
    :supplier_relationship_status,
    :investor_communication_plan,
    :employee_communication_plan,
    :external_communication_strategy,
    :success_metrics,
    :kpi_dashboard,
    :scorecard_status,
    :value_creation_metrics,
    :benchmark_comparisons,
    :project_manager,
    :steering_committee,
    :integration_team_size,
    :external_advisors,
    :project_budget,
    :budget_utilization,
    :communication_frequency,
    :town_halls_conducted,
    :training_hours_delivered,
    :change_resistance_level,
    :change_adoption_rate,
    :market_reaction,
    :competitor_responses,
    :industry_impact_assessment,
    :customer_market_feedback,
    :legal_structure_post_transaction,
    :tax_optimization_structure,
    :intellectual_property_integration,
    :contract_novation_status,
    :integration_governance_model,
    :quality_assurance_processes,
    :audit_trail,
    :approval_workflows,
    :integration_playbook,
    :documentation_repository,
    :knowledge_transfer_sessions,
    :best_practices_documented,
    :consolidation_status,
    :overall_health_score,
    :executive_sponsor,
    :last_steering_committee_date,
    :next_milestone_date,
    :custom_metrics,
    :notes,
    :tags,
    :created_by,
    :last_updated_by
  ]

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(consolidation, attrs) do
    consolidation
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:consolidation_name, min: 1, max: 255)
    |> validate_length(:target_entity_name, min: 1, max: 255)
    |> validate_number(:transaction_value, greater_than_or_equal_to: 0)
    |> validate_number(:integration_progress,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    # Can exceed 100% if better than expected
    |> validate_number(:synergy_realization_rate,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 200
    )
    |> validate_number(:employee_retention_rate,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> validate_currency_format()
    |> validate_date_consistency()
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

  defp validate_date_consistency(changeset) do
    announcement = get_change(changeset, :announcement_date)
    expected_closing = get_change(changeset, :expected_closing_date)
    actual_closing = get_change(changeset, :actual_closing_date)

    changeset =
      if announcement && expected_closing && Date.after?(announcement, expected_closing) do
        add_error(changeset, :expected_closing_date, "must be after announcement date")
      else
        changeset
      end

    if actual_closing && expected_closing && Date.before?(actual_closing, expected_closing) do
      # Actual closing earlier than expected is fine, just log it
      changeset
    else
      changeset
    end
  end

  @spec create_changeset(term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(attrs) do
    changeset(%__MODULE__{}, attrs)
  end

  # Calculate overall integration health score
  @spec calculate_health_score(term()) :: term()
  def calculate_health_score(consolidation) do
    weights = %{
      integration_progress: 0.3,
      synergy_realization_rate: 0.25,
      employee_retention_rate: 0.2,
      budget_utilization: 0.15,
      change_adoption_rate: 0.1
    }

    scores = %{
      integration_progress: consolidation.integration_progress || 0,
      synergy_realization_rate: min(consolidation.synergy_realization_rate || 0, 100),
      employee_retention_rate: consolidation.employee_retention_rate || 0,
      # Closer to 100% is better
      budget_utilization: 100 - abs((consolidation.budget_utilization || 100) - 100),
      change_adoption_rate: consolidation.change_adoption_rate || 0
    }

    weighted_score =
      Enum.reduce(weights, Decimal.new(0), fn {metric, weight}, acc ->
        score = Map.get(scores, metric, 0)
        weighted_value = Decimal.mult(Decimal.new(score), Decimal.new(weight))
        Decimal.add(acc, weighted_value)
      end)

    Decimal.round(weighted_score, 1)
  end

  # Consolidation analytics queries
  @spec active_consolidations_query(term()) :: term()
  def active_consolidations_query(entity_id) do
    from(c in __MODULE__,
      where:
        c.entity_id == ^entity_id and
          c.consolidation_status in [:planned, :active],
      select: c,
      order_by: [desc: c.announcement_date]
    )
  end

  @spec consolidation_performance_query(term()) :: term()
  def consolidation_performance_query(entity_id) do
    from(c in __MODULE__,
      where:
        c.entity_id == ^entity_id and
          not is_nil(c.synergy_realization_rate),
      group_by: [c.consolidation_type],
      select: %{
        consolidation_type: c.consolidation_type,
        count: count(c.id),
        avg_synergy_realization: avg(c.synergy_realization_rate),
        avg_integration_progress: avg(c.integration_progress),
        total_transaction_value: sum(c.transaction_value)
      }
    )
  end

  @spec consolidation_timeline_query(term()) :: term()
  def consolidation_timeline_query(entity_id) do
    from(c in __MODULE__,
      where: c.entity_id == ^entity_id,
      select: %{
        consolidation_name: c.consolidation_name,
        announcement_date: c.announcement_date,
        expected_closing_date: c.expected_closing_date,
        actual_closing_date: c.actual_closing_date,
        current_phase: c.current_phase,
        integration_progress: c.integration_progress
      },
      order_by: [desc: c.announcement_date]
    )
  end
end
