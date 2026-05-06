defmodule PrismaticLabs.Schemas.LabAudit do
  @moduledoc """
  Schema for comprehensive audit trail
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticLabs.Schemas.LabSession
  alias Prismatic.Accounts.User

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @classification_levels ~w(public internal confidential secret top_secret)
  @common_actions ~w(
    session_created session_terminated session_paused session_resumed
    execution_started execution_completed execution_failed execution_timeout
    quota_exceeded unauthorized_access security_violation
    resource_limit_reached sandbox_created sandbox_terminated
    user_login user_logout permission_granted permission_denied
  )

  schema "labs_audit" do
    belongs_to(:session, LabSession)
    belongs_to(:user, User)

    field(:action, :string)
    field(:resource_type, :string)
    field(:resource_id, :binary_id)
    field(:metadata, :map, default: %{})
    field(:ip_address, :string)
    field(:user_agent, :string)
    field(:classification_level, :string)

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @type t :: %__MODULE__{
          id: Ecto.UUID.t() | nil,
          session_id: Ecto.UUID.t() | nil,
          session: LabSession.t() | Ecto.Association.NotLoaded.t() | nil,
          user_id: Ecto.UUID.t() | nil,
          user: User.t() | Ecto.Association.NotLoaded.t() | nil,
          action: String.t() | nil,
          resource_type: String.t() | nil,
          resource_id: Ecto.UUID.t() | nil,
          metadata: map(),
          ip_address: String.t() | nil,
          user_agent: String.t() | nil,
          classification_level: String.t() | nil,
          inserted_at: DateTime.t() | nil
        }

  @doc """
  Changeset for creating an audit entry
  """
  @spec create_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def create_changeset(audit, attrs) do
    audit
    |> cast(attrs, [
      :session_id,
      :user_id,
      :action,
      :resource_type,
      :resource_id,
      :metadata,
      :ip_address,
      :user_agent,
      :classification_level
    ])
    |> validate_required([:user_id, :action])
    |> validate_inclusion(:classification_level, @classification_levels)
    |> validate_action()
    |> validate_metadata()
    |> put_change(:inserted_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  @doc """
  Changeset for security-related audit entries
  """
  @spec security_changeset(term(), term()) :: term()
  def security_changeset(audit, attrs) do
    audit
    |> create_changeset(attrs)
    |> validate_required([:ip_address, :user_agent])
    |> validate_security_action()
  end

  @doc """
  Changeset for session-related audit entries
  """
  @spec session_changeset(term(), term()) :: term()
  def session_changeset(audit, attrs) do
    audit
    |> create_changeset(attrs)
    |> validate_required([:session_id])
    |> validate_session_action()
  end

  @doc """
  Changeset for execution-related audit entries
  """
  @spec execution_changeset(term(), term()) :: term()
  def execution_changeset(audit, attrs) do
    audit
    |> session_changeset(attrs)
    |> put_change(:resource_type, "execution")
    |> validate_execution_metadata()
  end

  # Private helper functions

  defp validate_action(changeset) do
    action = get_field(changeset, :action)

    if action && action != [] do
      changeset
    else
      add_error(changeset, :action, "cannot be blank")
    end
  end

  defp validate_security_action(changeset) do
    action = get_field(changeset, :action)
    security_actions = ~w(unauthorized_access security_violation permission_denied quota_exceeded)

    if action in security_actions do
      changeset
    else
      add_error(
        changeset,
        :action,
        "must be a security-related action for security audit entries"
      )
    end
  end

  defp validate_session_action(changeset) do
    action = get_field(changeset, :action)
    session_actions = ~w(session_created session_terminated session_paused session_resumed)

    if action in session_actions do
      changeset
    else
      # Allow execution actions as they're also session-related
      execution_actions =
        ~w(execution_started execution_completed execution_failed execution_timeout)

      if action in execution_actions do
        changeset
      else
        add_error(changeset, :action, "must be a session or execution-related action")
      end
    end
  end

  defp validate_metadata(changeset) do
    case get_field(changeset, :metadata) do
      nil -> changeset
      metadata when is_map(metadata) -> changeset
      _ -> add_error(changeset, :metadata, "must be a valid map")
    end
  end

  defp validate_execution_metadata(changeset) do
    metadata = get_field(changeset, :metadata) || %{}

    # For execution audits, we expect certain metadata fields
    case get_field(changeset, :action) do
      "execution_started" ->
        validate_execution_started_metadata(changeset, metadata)

      "execution_completed" ->
        validate_execution_completed_metadata(changeset, metadata)

      "execution_failed" ->
        validate_execution_failed_metadata(changeset, metadata)

      _ ->
        changeset
    end
  end

  defp validate_execution_started_metadata(changeset, metadata) do
    required_fields = ["execution_type", "execution_id"]
    validate_required_metadata_fields(changeset, metadata, required_fields)
  end

  defp validate_execution_completed_metadata(changeset, metadata) do
    required_fields = ["execution_id", "execution_time_ms"]
    validate_required_metadata_fields(changeset, metadata, required_fields)
  end

  defp validate_execution_failed_metadata(changeset, metadata) do
    required_fields = ["execution_id", "error_reason"]
    validate_required_metadata_fields(changeset, metadata, required_fields)
  end

  defp validate_required_metadata_fields(changeset, metadata, required_fields) do
    missing_fields = Enum.filter(required_fields, &(!Map.has_key?(metadata, &1)))

    if Enum.empty?(missing_fields) do
      changeset
    else
      add_error(
        changeset,
        :metadata,
        "missing required fields: #{Enum.join(missing_fields, ", ")}"
      )
    end
  end

  @doc """
  Returns the list of valid classification levels
  """
  def classification_levels, do: @classification_levels

  @doc """
  Returns the list of common audit actions
  """
  def common_actions, do: @common_actions

  @doc """
  Checks if an action is security-related
  """
  def security_action?(action) do
    action in ~w(unauthorized_access security_violation permission_denied quota_exceeded)
  end

  @doc """
  Checks if an action is session-related
  """
  def session_action?(action) do
    action in ~w(session_created session_terminated session_paused session_resumed)
  end

  @doc """
  Checks if an action is execution-related
  """
  def execution_action?(action) do
    action in ~w(execution_started execution_completed execution_failed execution_timeout)
  end

  @doc """
  Creates a standardized audit entry for session events
  """
  @spec create_session_audit(term(), term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_session_audit(session, user, action, metadata \\ %{}) do
    session_changeset(%__MODULE__{}, %{
      session_id: session.id,
      user_id: user.id,
      action: action,
      resource_type: "session",
      resource_id: session.id,
      metadata:
        Map.merge(
          %{lab_type: session.lab_type, classification_level: session.classification_level},
          metadata
        ),
      classification_level: session.classification_level
    })
  end

  @doc """
  Creates a standardized audit entry for execution events
  """
  @spec create_execution_audit(term(), term(), term(), map()) :: Ecto.Changeset.t()
  def create_execution_audit(execution, user, action, metadata \\ %{}) do
    execution_changeset(%__MODULE__{}, %{
      session_id: execution.session_id,
      user_id: user.id,
      action: action,
      resource_type: "execution",
      resource_id: execution.id,
      metadata:
        Map.merge(
          %{execution_id: execution.id, execution_type: execution.execution_type},
          metadata
        )
    })
  end

  @doc """
  Creates a standardized audit entry for security events
  """
  @spec create_security_audit(term(), term(), map(), String.t(), String.t()) :: Ecto.Changeset.t()
  def create_security_audit(user, action, metadata, ip_address, user_agent) do
    security_changeset(%__MODULE__{}, %{
      user_id: user.id,
      action: action,
      resource_type: "security",
      metadata: metadata,
      ip_address: ip_address,
      user_agent: user_agent,
      classification_level: "internal"
    })
  end
end
