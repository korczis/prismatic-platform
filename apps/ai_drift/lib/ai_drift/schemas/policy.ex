defmodule AiDrift.Schemas.Policy do
  @moduledoc """
  Ecto schema for AI drift detection policies with database persistence.

  Provides database backing for AiDrift.Policy with enterprise features:
  - Version control and history tracking
  - Multi-environment deployment
  - Audit logging and change tracking
  - Health monitoring integration
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias AiDrift.Schemas.{Decision, Calibration}
  # TODO: Add these schemas when implemented:
  # alias AiDrift.Schemas.{PolicyVersion, Deployment, AuditLog}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  @type t :: %__MODULE__{
    id: binary(),
    name: String.t(),
    description: String.t() | nil,
    version: String.t(),
    cost_fp: float(),
    cost_fn: float(),
    profile: atom(),
    tests: [String.t()],
    calibration_method: atom(),
    derived_threshold: float(),
    is_active: boolean(),
    environment: String.t(),
    metadata: map(),
    created_by: String.t() | nil,
    activated_at: DateTime.t() | nil,
    deactivated_at: DateTime.t() | nil,
    inserted_at: DateTime.t(),
    updated_at: DateTime.t(),
    # Associations (active)
    decisions: [Decision.t()],
    calibrations: [Calibration.t()]
    # TODO: Add these associations when schemas are implemented:
    # policy_versions: [PolicyVersion.t()],
    # deployments: [Deployment.t()],
    # audit_logs: [AuditLog.t()]
  }

  schema "ai_drift_policies" do
    field :name, :string
    field :description, :string
    field :version, :string
    field :cost_fp, :float
    field :cost_fn, :float
    field :profile, Ecto.Enum, values: [:conservative, :balanced, :aggressive]
    field :tests, {:array, :string}
    field :calibration_method, Ecto.Enum, values: [:platt, :isotonic]
    field :derived_threshold, :float
    field :is_active, :boolean, default: false
    field :environment, :string, default: "development"
    field :metadata, :map, default: %{}
    field :created_by, :string
    field :activated_at, :utc_datetime
    field :deactivated_at, :utc_datetime

    # Associations
    # TODO: Add these associations when schemas are implemented:
    # has_many :policy_versions, PolicyVersion, foreign_key: :policy_id
    # has_many :deployments, Deployment, foreign_key: :policy_id
    # has_many :audit_logs, AuditLog, foreign_key: :policy_id
    has_many :decisions, Decision, foreign_key: :policy_id
    has_many :calibrations, Calibration, foreign_key: :policy_id

    timestamps(type: :utc_datetime)
  end

  @required_fields [:name, :version, :cost_fp, :cost_fn, :profile, :tests, :calibration_method, :derived_threshold, :environment]
  @optional_fields [:description, :is_active, :metadata, :created_by, :activated_at, :deactivated_at]

  @doc """
  Creates a changeset for policy creation and updates.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(policy, attrs) do
    policy
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_length(:name, min: 3, max: 100)
    |> validate_length(:version, min: 1, max: 50)
    |> validate_format(:version, ~r/^\d+\.\d+\.\d+(-\w+)?$/, message: "must be semantic version (e.g., 1.0.0)")
    |> validate_number(:cost_fp, greater_than: 0)
    |> validate_number(:cost_fn, greater_than: 0)
    |> validate_number(:derived_threshold, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_inclusion(:environment, ["development", "staging", "production"])
    |> validate_tests()
    |> validate_policy_activation()
    |> unique_constraint([:name, :version])
    |> unique_constraint([:environment, :is_active], where: "is_active = true", message: "only one policy can be active per environment")
  end

  @doc """
  Creates a new policy from AiDrift.Policy struct.
  """
  @spec from_policy_struct(AiDrift.Policy.t(), map()) :: Ecto.Changeset.t()
  def from_policy_struct(%AiDrift.Policy{} = policy, attrs \\ %{}) do
    policy_attrs = %{
      version: policy.version,
      cost_fp: policy.cost_fp,
      cost_fn: policy.cost_fn,
      profile: policy.profile,
      tests: Enum.map(policy.tests, &Atom.to_string/1),
      calibration_method: policy.calibration_method,
      derived_threshold: policy.derived_threshold,
      metadata: %{
        created_from_struct: true,
        original_created_at: policy.created_at
      }
    }

    merged_attrs = Map.merge(policy_attrs, attrs)
    %__MODULE__{}
    |> changeset(merged_attrs)
  end

  @doc """
  Converts database policy to AiDrift.Policy struct.
  """
  @spec to_policy_struct(t()) :: {:ok, AiDrift.Policy.t()} | {:error, String.t()}
  def to_policy_struct(%__MODULE__{} = policy) do
    AiDrift.Policy.new(%{
      version: policy.version,
      cost_fp: policy.cost_fp,
      cost_fn: policy.cost_fn,
      profile: policy.profile,
      tests: Enum.map(policy.tests, &String.to_existing_atom/1),
      calibration_method: policy.calibration_method
    })
  rescue
    e in ArgumentError ->
      {:error, "Invalid policy data: #{Exception.message(e)}"}
  end

  @doc """
  Activates a policy in the given environment.
  """
  @spec activate(t(), String.t()) :: Ecto.Changeset.t()
  def activate(%__MODULE__{} = policy, actor) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    policy
    |> changeset(%{
      is_active: true,
      activated_at: now,
      deactivated_at: nil,
      metadata: Map.put(policy.metadata, :activated_by, actor)
    })
  end

  @doc """
  Deactivates a policy.
  """
  @spec deactivate(t(), String.t(), String.t()) :: Ecto.Changeset.t()
  def deactivate(%__MODULE__{} = policy, actor, reason \\ "manual deactivation") do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    policy
    |> changeset(%{
      is_active: false,
      deactivated_at: now,
      metadata: Map.merge(policy.metadata, %{
        deactivated_by: actor,
        deactivation_reason: reason
      })
    })
  end

  @doc """
  Updates policy health metadata.
  """
  @spec update_health(t(), map()) :: Ecto.Changeset.t()
  def update_health(%__MODULE__{} = policy, health_data) do
    updated_metadata = Map.merge(policy.metadata, %{
      last_health_update: DateTime.utc_now() |> DateTime.truncate(:second),
      health: health_data
    })

    policy
    |> changeset(%{metadata: updated_metadata})
  end

  @doc """
  Checks if policy is currently active.
  """
  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{} = policy) do
    policy.is_active && is_nil(policy.deactivated_at)
  end

  @doc """
  Gets policy summary for monitoring dashboard.
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = policy) do
    %{
      id: policy.id,
      name: policy.name,
      version: policy.version,
      profile: policy.profile,
      environment: policy.environment,
      is_active: policy.is_active,
      threshold: policy.derived_threshold,
      activated_at: policy.activated_at,
      created_by: policy.created_by,
      health: get_in(policy.metadata, [:health]) || %{},
      tests_count: length(policy.tests || [])
    }
  end

  # Private validation functions

  defp validate_tests(changeset) do
    tests = get_change(changeset, :tests) || get_field(changeset, :tests)
    valid_tests = ["ks", "psi", "adwin", "page_hinkley"]

    if tests && is_list(tests) do
      case Enum.reject(tests, &(&1 in valid_tests)) do
        [] when tests != [] ->
          changeset
        [] ->
          add_error(changeset, :tests, "must contain at least one test")
        invalid ->
          add_error(changeset, :tests, "invalid tests: #{inspect(invalid)}. Valid: #{inspect(valid_tests)}")
      end
    else
      add_error(changeset, :tests, "must be a non-empty list of test names")
    end
  end

  defp validate_policy_activation(changeset) do
    case {get_change(changeset, :is_active), get_change(changeset, :activated_at)} do
      {true, nil} ->
        put_change(changeset, :activated_at, DateTime.utc_now() |> DateTime.truncate(:second))
      {false, _} ->
        changeset
      _ ->
        changeset
    end
  end
end