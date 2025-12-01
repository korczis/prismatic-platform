defmodule PrismaticWeb.Ops.Playbook do
  @moduledoc """
  Ecto schema for Ops Playbooks - represents reusable operation templates with EEx support.

  Playbooks contain template content that can be executed with variable substitution,
  providing standardized procedures for common operational tasks.

  ## Fields

  - `name` - Unique playbook name
  - `description` - Detailed playbook description
  - `taxonomy` - Playbook classification
  - `classification_level` - Security classification
  - `template_content` - EEx template content
  - `template_variables` - Array of required template variables
  - `version` - Semantic version string
  - `status` - Playbook lifecycle status
  - `tags` - Array of tags for categorization
  - `metadata` - Additional playbook metadata
  - `created_by` - User who created the playbook
  - `approved_by` - User who approved the playbook
  - `approved_at` - Approval timestamp
  - `execution_count` - Number of times executed
  - `success_rate` - Success rate (0.0 to 1.0)
  - `average_duration_minutes` - Average execution duration

  ## Associations

  - `has_many :executions` - Execution records using this playbook
  - `has_many :metrics` - Performance metrics
  - `belongs_to :creator` - User who created the playbook
  - `belongs_to :approver` - User who approved the playbook
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Accounts.User
  alias PrismaticWeb.Ops.Execution
  alias PrismaticWeb.Ops.Metric

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{}

  @taxonomy_values ~w(white gray tactical strategic psychological cognitive black)a
  @classification_levels ~w(public internal confidential secret top_secret)a
  @status_values ~w(draft review approved active deprecated archived)a

  schema "ops_playbooks" do
    field(:name, :string)
    field(:description, :string)
    field(:taxonomy, Ecto.Enum, values: @taxonomy_values)
    field(:classification_level, Ecto.Enum, values: @classification_levels)
    field(:template_content, :string)
    field(:template_variables, {:array, :string}, default: [])
    field(:version, :string, default: "1.0.0")
    field(:status, Ecto.Enum, values: @status_values, default: :draft)
    field(:tags, {:array, :string}, default: [])
    field(:metadata, :map, default: %{})
    field(:approved_at, :utc_datetime_usec)
    field(:execution_count, :integer, default: 0)
    field(:success_rate, :float, default: 0.0)
    field(:average_duration_minutes, :float)

    belongs_to(:creator, User, foreign_key: :created_by)
    belongs_to(:approver, User, foreign_key: :approved_by)

    has_many(:executions, Execution, foreign_key: :playbook_id)
    has_many(:metrics, Metric, foreign_key: :playbook_id)

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for playbook creation.
  """
  @spec create_changeset(map()) :: Ecto.Changeset.t()
  def create_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [
      :name,
      :description,
      :taxonomy,
      :classification_level,
      :template_content,
      :template_variables,
      :version,
      :status,
      :tags,
      :metadata,
      :created_by
    ])
    |> validate_required([:name, :taxonomy, :classification_level, :template_content])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 5000)
    |> validate_length(:template_content, min: 1)
    |> validate_inclusion(:taxonomy, @taxonomy_values)
    |> validate_inclusion(:classification_level, @classification_levels)
    |> validate_inclusion(:status, @status_values)
    |> validate_version_format()
    |> validate_number(:success_rate, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:execution_count, greater_than_or_equal_to: 0)
    |> validate_number(:average_duration_minutes, greater_than: 0)
    |> unique_constraint([:name, :version])
    |> foreign_key_constraint(:created_by)
    |> validate_template_syntax()
    |> extract_template_variables()
  end

  @doc """
  Creates a changeset for playbook updates.
  """
  @spec update_changeset(t(), map()) :: Ecto.Changeset.t()
  def update_changeset(playbook, attrs) do
    playbook
    |> cast(attrs, [
      :name,
      :description,
      :template_content,
      :template_variables,
      :status,
      :tags,
      :metadata,
      :approved_by,
      :approved_at,
      :execution_count,
      :success_rate,
      :average_duration_minutes
    ])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 5000)
    |> validate_length(:template_content, min: 1)
    |> validate_inclusion(:status, @status_values)
    |> validate_number(:success_rate, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:execution_count, greater_than_or_equal_to: 0)
    |> validate_number(:average_duration_minutes, greater_than: 0)
    |> unique_constraint([:name, :version])
    |> foreign_key_constraint(:approved_by)
    |> validate_status_transitions()
    |> maybe_set_approval_time()
    |> validate_template_syntax()
    |> extract_template_variables()
  end

  @doc """
  Creates a changeset for status updates only.
  """
  @spec status_changeset(t(), atom()) :: Ecto.Changeset.t()
  def status_changeset(playbook, new_status) when new_status in @status_values do
    playbook
    |> change(status: new_status)
    |> validate_status_transitions()
    |> maybe_set_approval_time()
  end

  @doc """
  Creates a changeset for metrics updates.
  """
  @spec metrics_changeset(t(), map()) :: Ecto.Changeset.t()
  def metrics_changeset(playbook, attrs) do
    playbook
    |> cast(attrs, [:execution_count, :success_rate, :average_duration_minutes])
    |> validate_number(:success_rate, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_number(:execution_count, greater_than_or_equal_to: 0)
    |> validate_number(:average_duration_minutes, greater_than: 0)
  end

  @doc """
  Renders the playbook template with provided variables.
  """
  @spec render_template(t(), map()) :: {:ok, String.t()} | {:error, String.t()}
  def render_template(%__MODULE__{template_content: template}, variables) when is_map(variables) do
    rendered = EEx.eval_string(template, assigns: variables)
    {:ok, rendered}
  rescue
    error -> {:error, "Template rendering failed: #{inspect(error)}"}
  end

  @doc """
  Validates that all required template variables are provided.
  """
  @spec validate_template_variables(t(), map()) :: :ok | {:error, [String.t()]}
  def validate_template_variables(%__MODULE__{template_variables: required}, provided) do
    missing = Enum.map(required -- Map.keys(provided), &to_string/1)

    case missing do
      [] -> :ok
      missing_vars -> {:error, missing_vars}
    end
  end

  @doc """
  Returns all valid taxonomy values.
  """
  @spec taxonomy_values() :: [atom()]
  def taxonomy_values, do: @taxonomy_values

  @doc """
  Returns all valid classification levels.
  """
  @spec classification_levels() :: [atom()]
  def classification_levels, do: @classification_levels

  @doc """
  Returns all valid status values.
  """
  @spec status_values() :: [atom()]
  def status_values, do: @status_values

  @doc """
  Checks if a playbook is active and can be executed.
  """
  @spec active?(t()) :: boolean()
  def active?(%__MODULE__{status: :active}), do: true
  def active?(_), do: false

  @doc """
  Checks if a playbook is approved.
  """
  @spec approved?(t()) :: boolean()
  def approved?(%__MODULE__{status: status}) when status in [:approved, :active], do: true
  def approved?(_), do: false

  # Private validation functions

  defp validate_version_format(changeset) do
    case get_change(changeset, :version) do
      nil ->
        changeset

      version ->
        if Regex.match?(~r/^\d+\.\d+\.\d+$/, version) do
          changeset
        else
          add_error(changeset, :version, "must be in semantic version format (e.g., 1.0.0)")
        end
    end
  end

  defp validate_status_transitions(changeset) do
    old_status = changeset.data.status
    new_status = get_change(changeset, :status)

    case {old_status, new_status} do
      {_, nil} ->
        changeset

      {:archived, _} ->
        add_error(changeset, :status, "Cannot change status of archived playbook")

      {:draft, status} when status not in [:review, :archived] ->
        add_error(changeset, :status, "Draft playbooks can only move to review or archived")

      {:review, status} when status not in [:approved, :draft, :archived] ->
        add_error(changeset, :status, "Review playbooks can only move to approved, draft, or archived")

      _ ->
        changeset
    end
  end

  defp maybe_set_approval_time(changeset) do
    case get_change(changeset, :status) do
      :approved ->
        if is_nil(get_field(changeset, :approved_at)) do
          put_change(
            changeset,
            :approved_at,
            DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
          )
        else
          changeset
        end

      _ ->
        changeset
    end
  end

  defp validate_template_syntax(changeset) do
    case get_change(changeset, :template_content) do
      nil ->
        changeset

      template ->
        try do
          EEx.compile_string(template)
          changeset
        rescue
          _ -> add_error(changeset, :template_content, "contains invalid EEx syntax")
        end
    end
  end

  defp extract_template_variables(changeset) do
    case get_change(changeset, :template_content) do
      nil ->
        changeset

      template ->
        variables = extract_variables_from_template(template)
        put_change(changeset, :template_variables, variables)
    end
  end

  defp extract_variables_from_template(template) do
    # Extract variables from <%= @variable %> patterns
    ~r/<%= @(\w+) %>/
    |> Regex.scan(template, capture: :all_but_first)
    |> List.flatten()
    |> Enum.uniq()
  end
end
