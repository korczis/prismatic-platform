defmodule AiDrift.Enterprise.Policy do
  @moduledoc """
  Enterprise policy schema with versioning and audit trail support.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias AiDrift.Enterprise.{AuditLog, Deployment, PolicyVersion}

  @type t :: %__MODULE__{
          id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          version: String.t(),
          cost_fp: float(),
          cost_fn: float(),
          profile: atom(),
          tests: [atom()],
          calibration_method: atom(),
          active: boolean(),
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t(),
          versions: [PolicyVersion.t()],
          deployments: [Deployment.t()],
          audit_logs: [AuditLog.t()]
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "ai_drift_policies" do
    field(:name, :string)
    field(:description, :string)
    field(:version, :string)
    field(:cost_fp, :decimal)
    field(:cost_fn, :decimal)
    field(:profile, Ecto.Enum, values: [:conservative, :balanced, :aggressive])
    field(:tests, {:array, Ecto.Enum}, values: [:ks, :psi, :anderson_darling, :chi_square])
    field(:calibration_method, Ecto.Enum, values: [:platt, :isotonic, :beta])
    field(:active, :boolean, default: true)
    field(:metadata, :map, default: %{})

    has_many(:versions, PolicyVersion, on_delete: :delete_all)
    has_many(:deployments, Deployment, on_delete: :nothing)
    has_many(:audit_logs, AuditLog, on_delete: :nothing)

    timestamps(type: :utc_datetime)
  end

  @required_fields [:name, :version, :cost_fp, :cost_fn, :profile, :tests, :calibration_method]
  @optional_fields [:description, :active, :metadata]

  @doc """
  Create changeset for policy creation and updates.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(policy, attrs) do
    policy
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_version()
    |> validate_cost_model()
    |> validate_tests()
    |> validate_metadata()
    |> unique_constraint(:version)
  end

  # Validation functions

  defp validate_version(changeset) do
    changeset
    |> validate_length(:version, min: 1, max: 50)
    |> validate_format(:version, ~r/^\d+\.\d+\.\d+$/, message: "must be semantic version (e.g., 1.0.0)")
  end

  defp validate_cost_model(changeset) do
    changeset
    |> validate_number(:cost_fp,
      greater_than: 0,
      message: "must be positive"
    )
    |> validate_number(:cost_fn,
      greater_than: 0,
      message: "must be positive"
    )
    |> validate_cost_ratio()
  end

  defp validate_cost_ratio(changeset) do
    cost_fp = get_change(changeset, :cost_fp) || get_field(changeset, :cost_fp)
    cost_fn = get_change(changeset, :cost_fn) || get_field(changeset, :cost_fn)

    if cost_fp && cost_fn && Decimal.gt?(cost_fn, Decimal.new(0)) && Decimal.gt?(cost_fp, Decimal.new(0)) do
      ratio = Decimal.div(cost_fp, cost_fn) |> Decimal.to_float()
      check_cost_ratio_bounds(changeset, ratio)
    else
      changeset
    end
  end

  defp check_cost_ratio_bounds(changeset, ratio) when ratio > 100 do
    add_error(changeset, :cost_fp, "cost ratio should not exceed 100:1")
  end

  defp check_cost_ratio_bounds(changeset, ratio) when ratio < 0.01 do
    add_error(changeset, :cost_fn, "cost ratio should not be less than 1:100")
  end

  defp check_cost_ratio_bounds(changeset, _ratio), do: changeset

  defp validate_tests(changeset) do
    changeset
    |> validate_length(:tests,
      min: 1,
      message: "must include at least one test"
    )
    |> validate_length(:tests,
      max: 4,
      message: "cannot include more than 4 tests"
    )
  end

  defp validate_metadata(changeset) do
    metadata = get_change(changeset, :metadata)

    if metadata do
      validate_metadata_structure(changeset, metadata)
    else
      changeset
    end
  end

  defp validate_metadata_structure(changeset, metadata) when is_map(metadata) do
    # Validate required metadata fields for enterprise governance
    required_keys = ["department", "approver", "business_justification"]
    missing_keys = Enum.reject(required_keys, &Map.has_key?(metadata, &1))

    if Enum.empty?(missing_keys) do
      changeset
    else
      add_error(changeset, :metadata, "missing required fields: #{Enum.join(missing_keys, ", ")}")
    end
  end

  defp validate_metadata_structure(changeset, _) do
    add_error(changeset, :metadata, "must be a valid map")
  end

  @doc """
  Calculate derived threshold from cost model using Bayes decision rule.
  """
  @spec calculate_threshold(t()) :: float()
  def calculate_threshold(policy) do
    cost_fp = Decimal.to_float(policy.cost_fp)
    cost_fn = Decimal.to_float(policy.cost_fn)

    # Bayes decision rule: threshold = cost_fp / (cost_fp + cost_fn)
    base_threshold = cost_fp / (cost_fp + cost_fn)

    # Apply profile-based floor
    floor =
      case policy.profile do
        :conservative -> 0.8
        :balanced -> 0.5
        :aggressive -> 0.3
      end

    max(base_threshold, floor)
  end

  @doc """
  Get policy effectiveness metrics.
  """
  @spec effectiveness_metrics(t()) :: map()
  def effectiveness_metrics(policy) do
    %{
      threshold: calculate_threshold(policy),
      cost_ratio: Decimal.div(policy.cost_fp, policy.cost_fn) |> Decimal.to_float(),
      risk_profile: policy.profile,
      test_coverage: length(policy.tests),
      version: policy.version,
      active_since: policy.updated_at
    }
  end

  @doc """
  Check if policy is ready for production deployment.
  """
  @spec deployment_ready?(t()) :: boolean()
  def deployment_ready?(policy) do
    policy.active &&
      validate_semantic_version(policy.version) &&
      validate_cost_model_production(policy) &&
      validate_metadata_complete(policy)
  end

  # Private validation helpers

  defp validate_semantic_version(version) do
    Regex.match?(~r/^\d+\.\d+\.\d+$/, version)
  end

  defp validate_cost_model_production(policy) do
    cost_fp = Decimal.to_float(policy.cost_fp)
    cost_fn = Decimal.to_float(policy.cost_fn)
    cost_fp > 0 && cost_fn > 0
  end

  defp validate_metadata_complete(policy) do
    required_fields = ["department", "approver", "business_justification"]
    Enum.all?(required_fields, &Map.has_key?(policy.metadata, &1))
  end
end
