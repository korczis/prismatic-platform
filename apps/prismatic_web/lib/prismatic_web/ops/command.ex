defmodule PrismaticWeb.Ops.Command do
  @moduledoc """
  Command schema and validation for RVE API operations.

  This module defines the structure and validation rules for commands
  that will be executed against the RVE API through the secure command bridge.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  schema "ops_commands" do
    field(:created_by, :string)
    field(:intent, :string)
    field(:priority, Ecto.Enum, values: [:low, :medium, :high, :critical])
    field(:target, :map)
    field(:payload, :map)
    field(:dry_run, :boolean, default: true)
    field(:policy_tags, {:array, :string})
    field(:approval, :map)
    field(:audit_meta, :map)

    field(:status, Ecto.Enum,
      values: [:prepared, :awaiting_approval, :approved, :executing, :executed, :failed, :replayed],
      default: :prepared
    )

    # Audit fields
    field(:dry_run_report, :map)
    field(:execution_result, :map)
    field(:bundle_signature, :string)

    timestamps(type: :utc_datetime)
  end

  @doc """
  Schema for command validation using JSON Schema.
  """
  @spec json_schema() :: term()
  def json_schema do
    schema_path = Path.join([Application.app_dir(:prismatic_web), "priv", "schemas", "command.json"])

    case File.read(schema_path) do
      {:ok, content} ->
        content
        |> Jason.decode!()
        |> ExJsonSchema.Schema.resolve()

      {:error, _} ->
        raise "Command JSON schema not found at #{schema_path}"
    end
  end

  @doc """
  Validates command JSON against the schema.
  """
  @spec validate_json(term()) :: :ok | {:error, term()}
  def validate_json(command_json) when is_map(command_json) do
    schema = json_schema()

    case ExJsonSchema.Validator.validate(schema, command_json) do
      :ok -> {:ok, command_json}
      {:error, errors} -> {:error, format_validation_errors(errors)}
    end
  end

  def validate_json(_), do: {:error, ["Command must be a JSON object"]}

  @doc """
  Creates a changeset for command creation.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(command, attrs) do
    command
    |> cast(attrs, [
      :created_by,
      :intent,
      :priority,
      :target,
      :payload,
      :dry_run,
      :policy_tags,
      :approval,
      :audit_meta,
      :status
    ])
    |> validate_required([
      :created_by,
      :intent,
      :priority,
      :target,
      :payload,
      :dry_run,
      :policy_tags,
      :approval,
      :audit_meta
    ])
    |> validate_intent()
    |> validate_target()
    |> validate_policy_tags()
    |> validate_audit_meta()
  end

  @doc """
  Creates a changeset for updating command status and results.
  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(command, attrs) do
    command
    |> cast(attrs, [:status, :dry_run_report, :execution_result, :bundle_signature])
    |> validate_status_transition()
  end

  @doc """
  Generates a new command with default values.
  """
  @spec new_command(term()) :: term()
  def new_command(attrs) do
    default_attrs = %{
      "id" => Ecto.UUID.generate(),
      "created_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "dry_run" => true,
      "approval" => %{
        "required" => true,
        "approved_by" => nil,
        "approved_at" => nil,
        "signature" => nil
      },
      "audit_meta" => %{
        "correlation_id" => Ecto.UUID.generate(),
        "ttl_seconds" => 3600,
        "replay_seed" => generate_replay_seed()
      },
      "status" => "PREPARED"
    }

    Map.merge(default_attrs, attrs)
  end

  @doc """
  Checks if command requires approval based on priority and policy tags.
  """
  def requires_approval?(%{priority: priority, policy_tags: tags}) do
    high_priority? = priority in [:high, :critical]
    sensitive_tags? = Enum.any?(tags, &(&1 in ["pii-check", "legal-review", "compliance-required"]))

    high_priority? or sensitive_tags?
  end

  @doc """
  Determines required approvers based on priority.
  """
  def required_approvers(%{priority: :low}), do: 1
  def required_approvers(%{priority: :medium}), do: 1
  def required_approvers(%{priority: :high}), do: 2
  def required_approvers(%{priority: :critical}), do: 3

  @doc """
  Checks if command has expired based on TTL.
  """
  def expired?(%{inserted_at: inserted_at, audit_meta: %{"ttl_seconds" => ttl}}) do
    expiry_time = DateTime.add(inserted_at, ttl, :second)
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.after?(expiry_time)
  end

  # Private functions

  defp validate_intent(changeset) do
    validate_format(changeset, :intent, ~r/^[a-z][a-z0-9_]*\.[a-z][a-z0-9_]*$/,
      message: "must be in format 'service.action' (e.g., 'rve.generate_report')"
    )
  end

  defp validate_target(changeset) do
    case get_field(changeset, :target) do
      %{"service" => service, "endpoint" => endpoint, "method" => method}
      when service in ["rve"] and method in ["GET", "POST", "PUT", "DELETE", "PATCH"] ->
        if String.match?(endpoint, ~r/^\/v[0-9]+\/.*/) do
          changeset
        else
          add_error(changeset, :target, "endpoint must start with version (e.g., '/v1/')")
        end

      _ ->
        add_error(changeset, :target, "must contain valid service, endpoint, and method")
    end
  end

  defp validate_policy_tags(changeset) do
    valid_tags = [
      "osint",
      "no-pii",
      "pii-check",
      "consent-check",
      "safe",
      "public-records",
      "legal-review",
      "compliance-required"
    ]

    case get_field(changeset, :policy_tags) do
      tags when is_list(tags) ->
        invalid_tags = Enum.reject(tags, &(&1 in valid_tags))

        if Enum.empty?(invalid_tags) do
          changeset
        else
          add_error(changeset, :policy_tags, "contains invalid tags: #{Enum.join(invalid_tags, ", ")}")
        end

      _ ->
        add_error(changeset, :policy_tags, "must be a list of valid policy tags")
    end
  end

  defp validate_audit_meta(changeset) do
    case get_field(changeset, :audit_meta) do
      %{"correlation_id" => id, "ttl_seconds" => ttl, "replay_seed" => seed}
      when is_binary(id) and is_integer(ttl) and ttl > 0 and is_binary(seed) ->
        changeset

      _ ->
        add_error(changeset, :audit_meta, "must contain valid correlation_id, ttl_seconds, and replay_seed")
    end
  end

  defp validate_status_transition(changeset) do
    old_status = changeset.data.status
    new_status = get_change(changeset, :status)

    if valid_transition?(old_status, new_status) do
      changeset
    else
      add_error(changeset, :status, "invalid status transition from #{old_status} to #{new_status}")
    end
  end

  defp valid_transition?(from, to) do
    valid_transitions = %{
      :prepared => [:awaiting_approval, :approved],
      :awaiting_approval => [:approved, :failed],
      :approved => [:executing, :failed],
      :executing => [:executed, :failed],
      :executed => [:replayed],
      # Allow retry
      :failed => [:prepared],
      :replayed => []
    }

    to in Map.get(valid_transitions, from, [])
  end

  defp generate_replay_seed do
    16 |> :crypto.strong_rand_bytes() |> Base.encode64()
  end

  defp format_validation_errors(errors) do
    Enum.map(errors, fn
      {path, message} when is_list(path) ->
        "#{Enum.join(path, ".")}: #{message}"

      {path, message} ->
        "#{path}: #{message}"

      message when is_binary(message) ->
        message
    end)
  end
end
