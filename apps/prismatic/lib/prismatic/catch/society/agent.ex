defmodule Prismatic.Catch.Society.Agent do
  @moduledoc """
  Schema for society agent membership and role assignments.

  A Society Agent represents an AI agent's membership in a Society with:
  - Unique agent_id within the society (mendel, ares, justice_cz, etc.)
  - Role assignment (coordinator, analyst, specialist)
  - Specialist domain (for specialist role only)
  - Agent status tracking (active, idle, busy, offline, error)
  - Metadata for custom agent configuration

  ## Agent Roles
  - `:coordinator` - Orchestrates investigation workflow, delegates tasks
  - `:analyst` - Performs analysis tasks, generates reports
  - `:specialist` - Domain expert (legal, financial, technical, compliance)

  ## Agent Status
  - `:active` - Agent is ready and available
  - `:idle` - Agent is inactive but available
  - `:busy` - Agent is currently executing a task
  - `:offline` - Agent is disconnected or unavailable
  - `:error` - Agent encountered an error and needs attention

  ## Specialist Domains
  When `role = :specialist`, the `domain` field specifies the area of expertise:
  - `legal` - Legal analysis, compliance, contracts
  - `financial` - Financial analysis, accounting, risk assessment
  - `technical` - Technical investigation, security, forensics
  - `compliance` - Regulatory compliance, GDPR, auditing
  - `czech_registry` - Czech business registry (ARES, Justice, etc.)
  - `osint` - Open-source intelligence gathering
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @roles [:coordinator, :analyst, :specialist]
  @statuses [:active, :idle, :busy, :offline, :error]
  @specialist_domains [
    :legal,
    :financial,
    :technical,
    :compliance,
    :czech_registry,
    :osint,
    :verification
  ]

  schema "society_agents" do
    field :agent_id, :string
    field :role, Ecto.Enum, values: @roles
    field :domain, Ecto.Enum, values: @specialist_domains
    field :status, Ecto.Enum, values: @statuses, default: :active
    field :metadata, :map, default: %{}

    belongs_to :society, Prismatic.Catch.Society.Society

    timestamps()
  end

  @doc """
  Changeset for creating/updating society agents.

  ## Required fields
  - `agent_id` (string, e.g., "mendel", "ares", unique within society)
  - `role` (one of #{inspect(@roles)})
  - `society_id` (references societies)

  ## Optional fields
  - `domain` (required if role = :specialist, one of #{inspect(@specialist_domains)})
  - `status` (one of #{inspect(@statuses)}, defaults to :active)
  - `metadata` (custom agent configuration)

  ## Validation Rules
  1. `agent_id` must be unique within the society
  2. If `role = :specialist`, `domain` must be specified
  3. If `role != :specialist`, `domain` must be nil
  4. `status` must be one of the allowed statuses
  """
  @spec changeset(term(), term()) :: term()
  def changeset(agent, attrs) do
    agent
    |> cast(attrs, [:agent_id, :role, :domain, :status, :metadata, :society_id])
    |> validate_required([:agent_id, :role, :society_id])
    |> validate_length(:agent_id, min: 2, max: 100)
    |> validate_inclusion(:role, @roles)
    |> validate_inclusion(:status, @statuses)
    |> validate_specialist_domain()
    |> unique_constraint([:society_id, :agent_id],
      name: :society_agents_society_id_agent_id_index
    )
  end

  defp validate_specialist_domain(changeset) do
    role = get_field(changeset, :role)
    domain = get_field(changeset, :domain)

    case role do
      :specialist ->
        if domain == nil do
          add_error(changeset, :domain, "required for specialist role")
        else
          validate_inclusion(changeset, :domain, @specialist_domains)
        end

      _ ->
        if domain != nil do
          add_error(changeset, :domain, "must be nil for non-specialist roles")
        else
          changeset
        end
    end
  end
end
