defmodule IR.FieldValidators do
  @moduledoc """
  Field-level validation functions for IR structures.

  This module provides granular validators for individual IR fields with
  detailed error messages. Unlike IR.TypeGuards (which return true/false),
  these validators return `:ok` or `{:error, message}` with actionable feedback.

  ## Design Principles

  - **Granular**: One validator per field or field type
  - **Detailed**: Rich error messages with context
  - **Composable**: Can be combined for complex validation
  - **Actionable**: Error messages guide fixes

  ## Usage

      case IR.FieldValidators.validate_node_id("n1_fetch_case") do
        :ok ->
          # Valid node ID
        {:error, message} ->
          IO.puts("Validation failed: \#{message}")
      end

      # Validate constraints map
      case IR.FieldValidators.validate_constraints(%{required: true, max_retries: 2, timeout_ms: 30_000}) do
        :ok -> :ok
        {:error, errors} when is_list(errors) ->
          Enum.each(errors, &IO.puts/1)
      end

  ## Integration with IR.Validator

  These field validators are used by IR.Validator for comprehensive validation.
  They can also be used standalone for incremental validation during IR construction.
  """

  # === Node ID Validation ===

  @doc """
  Validate node ID format and constraints.

  ## Rules

  - Must be non-empty string
  - Must match pattern: `^n[0-9]+_[a-z_]+$`
  - Examples: "n1_fetch_case", "n42_email_intel"

  ## Examples

      iex> validate_node_id("n1_fetch_case")
      :ok

      iex> validate_node_id("invalid")
      {:error, "Node ID must match pattern: n<number>_<name> (got: 'invalid')"}

      iex> validate_node_id("")
      {:error, "Node ID cannot be empty"}

      iex> validate_node_id(nil)
      {:error, "Node ID must be a string (got: nil)"}
  """
  @spec validate_node_id(any()) :: :ok | {:error, String.t()}
  def validate_node_id(id) when is_binary(id) and byte_size(id) > 0 do
    if Regex.match?(~r/^n[0-9]+_[a-z_]+$/, id) do
      :ok
    else
      {:error, "Node ID must match pattern: n<number>_<name> (got: '#{id}')"}
    end
  end

  def validate_node_id(id) when is_binary(id) and byte_size(id) == 0 do
    {:error, "Node ID cannot be empty"}
  end

  def validate_node_id(id) do
    {:error, "Node ID must be a string (got: #{inspect(id)})"}
  end

  # === Artifact Name Validation ===

  @doc """
  Validate artifact name format and constraints.

  ## Rules

  - Must be non-empty string
  - Should use snake_case (recommended, not enforced)
  - Examples: "case_identifier", "email_breaches", "risk_score"

  ## Examples

      iex> validate_artifact_name("case_identifier")
      :ok

      iex> validate_artifact_name("")
      {:error, "Artifact name cannot be empty"}

      iex> validate_artifact_name(123)
      {:error, "Artifact name must be a string (got: 123)"}
  """
  @spec validate_artifact_name(any()) :: :ok | {:error, String.t()}
  def validate_artifact_name(name) when is_binary(name) and byte_size(name) > 0 do
    :ok
  end

  def validate_artifact_name(name) when is_binary(name) and byte_size(name) == 0 do
    {:error, "Artifact name cannot be empty"}
  end

  def validate_artifact_name(name) do
    {:error, "Artifact name must be a string (got: #{inspect(name)})"}
  end

  # === Constraints Validation ===

  @doc """
  Validate node constraints map.

  ## Rules

  - Must have required fields: :required, :max_retries, :timeout_ms
  - :required must be boolean
  - :max_retries must be integer 0..10
  - :timeout_ms must be integer 1_000..600_000 (1 sec to 10 min)
  - :idempotent is optional, must be boolean or nil

  ## Examples

      iex> validate_constraints(%{required: true, max_retries: 2, timeout_ms: 30_000})
      :ok

      iex> validate_constraints(%{required: true, max_retries: 2, timeout_ms: 500})
      {:error, ["timeout_ms must be between 1,000 and 600,000 milliseconds (got: 500)"]}

      iex> validate_constraints(%{required: "yes"})
      {:error, ["Missing required field: :max_retries", "Missing required field: :timeout_ms", "required must be a boolean (got: \"yes\")"]}
  """
  @spec validate_constraints(any()) :: :ok | {:error, [String.t()]}
  def validate_constraints(constraints) when is_map(constraints) do
    errors =
      []
      |> validate_constraint_required(constraints)
      |> validate_constraint_max_retries(constraints)
      |> validate_constraint_timeout_ms(constraints)
      |> validate_constraint_idempotent(constraints)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  def validate_constraints(constraints) do
    {:error, ["Constraints must be a map (got: #{inspect(constraints)})"]}
  end

  defp validate_constraint_required(errors, constraints) do
    case Map.get(constraints, :required) do
      nil ->
        ["Missing required field: :required" | errors]

      value when is_boolean(value) ->
        errors

      value ->
        ["required must be a boolean (got: #{inspect(value)})" | errors]
    end
  end

  defp validate_constraint_max_retries(errors, constraints) do
    case Map.get(constraints, :max_retries) do
      nil ->
        ["Missing required field: :max_retries" | errors]

      value when is_integer(value) and value >= 0 and value <= 10 ->
        errors

      value when is_integer(value) ->
        ["max_retries must be between 0 and 10 (got: #{value})" | errors]

      value ->
        ["max_retries must be an integer (got: #{inspect(value)})" | errors]
    end
  end

  defp validate_constraint_timeout_ms(errors, constraints) do
    case Map.get(constraints, :timeout_ms) do
      nil ->
        ["Missing required field: :timeout_ms" | errors]

      value when is_integer(value) and value >= 1_000 and value <= 600_000 ->
        errors

      value when is_integer(value) ->
        [
          "timeout_ms must be between 1,000 and 600,000 milliseconds (got: #{value})"
          | errors
        ]

      value ->
        ["timeout_ms must be an integer (got: #{inspect(value)})" | errors]
    end
  end

  defp validate_constraint_idempotent(errors, constraints) do
    case Map.get(constraints, :idempotent) do
      nil ->
        # Optional field, nil is valid
        errors

      value when is_boolean(value) ->
        errors

      value ->
        ["idempotent must be a boolean or nil (got: #{inspect(value)})" | errors]
    end
  end

  # === Operation Validation ===

  @doc """
  Validate operation name.

  ## Rules

  - Must be non-empty string
  - Should use snake_case (recommended)
  - Must reference registered operation (validated at runtime, not here)

  ## Examples

      iex> validate_operation("osint_email_intelligence")
      :ok

      iex> validate_operation("")
      {:error, "Operation name cannot be empty"}

      iex> validate_operation(:invalid)
      {:error, "Operation name must be a string (got: :invalid)"}
  """
  @spec validate_operation(any()) :: :ok | {:error, String.t()}
  def validate_operation(op) when is_binary(op) and byte_size(op) > 0 do
    :ok
  end

  def validate_operation(op) when is_binary(op) and byte_size(op) == 0 do
    {:error, "Operation name cannot be empty"}
  end

  def validate_operation(op) do
    {:error, "Operation name must be a string (got: #{inspect(op)})"}
  end

  # === Version Validation ===

  @doc """
  Validate semantic version string.

  ## Rules

  - Must match pattern: `^[0-9]+\\.[0-9]+\\.[0-9]+$`
  - Examples: "1.0.0", "2.1.3", "10.42.99"

  ## Examples

      iex> validate_version("1.0.0")
      :ok

      iex> validate_version("2.1.3")
      :ok

      iex> validate_version("1.0")
      {:error, "Version must follow semantic versioning (major.minor.patch), got: '1.0'"}

      iex> validate_version("invalid")
      {:error, "Version must follow semantic versioning (major.minor.patch), got: 'invalid'"}
  """
  @spec validate_version(any()) :: :ok | {:error, String.t()}
  def validate_version(version) when is_binary(version) do
    if Regex.match?(~r/^[0-9]+\.[0-9]+\.[0-9]+$/, version) do
      :ok
    else
      {:error, "Version must follow semantic versioning (major.minor.patch), got: '#{version}'"}
    end
  end

  def validate_version(version) do
    {:error, "Version must be a string (got: #{inspect(version)})"}
  end

  # === Case ID Validation ===

  @doc """
  Validate case ID format.

  ## Rules

  - Must be non-empty string
  - Recommended format: "ir-case-YYYY-MM-DD-<sequence>"
  - Examples: "ir-case-2025-11-14-0001", "custom-case-id-123"

  ## Examples

      iex> validate_case_id("ir-case-2025-11-14-0001")
      :ok

      iex> validate_case_id("")
      {:error, "Case ID cannot be empty"}

      iex> validate_case_id(nil)
      {:error, "Case ID must be a string (got: nil)"}
  """
  @spec validate_case_id(any()) :: :ok | {:error, String.t()}
  def validate_case_id(case_id) when is_binary(case_id) and byte_size(case_id) > 0 do
    :ok
  end

  def validate_case_id(case_id) when is_binary(case_id) and byte_size(case_id) == 0 do
    {:error, "Case ID cannot be empty"}
  end

  def validate_case_id(case_id) do
    {:error, "Case ID must be a string (got: #{inspect(case_id)})"}
  end

  # === Pilot Scenario Validation ===

  @doc """
  Validate pilot scenario identifier.

  ## Rules

  - Must be non-empty string
  - Examples: "e2e_osint_investigation_v1", "email_breach_analysis"

  ## Examples

      iex> validate_pilot_scenario("e2e_osint_investigation_v1")
      :ok

      iex> validate_pilot_scenario("")
      {:error, "Pilot scenario cannot be empty"}
  """
  @spec validate_pilot_scenario(any()) :: :ok | {:error, String.t()}
  def validate_pilot_scenario(scenario) when is_binary(scenario) and byte_size(scenario) > 0 do
    :ok
  end

  def validate_pilot_scenario(scenario) when is_binary(scenario) and byte_size(scenario) == 0 do
    {:error, "Pilot scenario cannot be empty"}
  end

  def validate_pilot_scenario(scenario) do
    {:error, "Pilot scenario must be a string (got: #{inspect(scenario)})"}
  end

  # === Node Kind Validation ===

  @doc """
  Validate node kind.

  ## Rules

  - Must be one of: :input, :transform, :side_effect, :decision, :aggregate, :mcp_call

  ## Examples

      iex> validate_node_kind(:transform)
      :ok

      iex> validate_node_kind(:invalid)
      {:error, "Invalid node kind: :invalid (must be one of: :input, :transform, :side_effect, :decision, :aggregate, :mcp_call)"}
  """
  @spec validate_node_kind(any()) :: :ok | {:error, String.t()}
  def validate_node_kind(kind)
      when kind in [:input, :transform, :side_effect, :decision, :aggregate, :mcp_call] do
    :ok
  end

  def validate_node_kind(kind) do
    {:error,
     "Invalid node kind: #{inspect(kind)} (must be one of: :input, :transform, :side_effect, :decision, :aggregate, :mcp_call)"}
  end

  # === Edge Kind Validation ===

  @doc """
  Validate edge kind.

  ## Rules

  - Must be one of: :data, :control

  ## Examples

      iex> validate_edge_kind(:data)
      :ok

      iex> validate_edge_kind(:invalid)
      {:error, "Invalid edge kind: :invalid (must be :data or :control)"}
  """
  @spec validate_edge_kind(any()) :: :ok | {:error, String.t()}
  def validate_edge_kind(kind) when kind in [:data, :control] do
    :ok
  end

  def validate_edge_kind(kind) do
    {:error, "Invalid edge kind: #{inspect(kind)} (must be :data or :control)"}
  end

  # === Artifact Type Validation ===

  @doc """
  Validate artifact type.

  ## Rules

  - Must be one of: :text, :json, :id, :score, :boolean, :embedding

  ## Examples

      iex> validate_artifact_type(:json)
      :ok

      iex> validate_artifact_type(:invalid)
      {:error, "Invalid artifact type: :invalid (must be one of: :text, :json, :id, :score, :boolean, :embedding)"}
  """
  @spec validate_artifact_type(any()) :: :ok | {:error, String.t()}
  def validate_artifact_type(type)
      when type in [:text, :json, :id, :score, :boolean, :embedding] do
    :ok
  end

  def validate_artifact_type(type) do
    {:error,
     "Invalid artifact type: #{inspect(type)} (must be one of: :text, :json, :id, :score, :boolean, :embedding)"}
  end

  # === Guard Action Validation ===

  @doc """
  Validate guard failure action.

  ## Rules

  - Must be one of:
    - "skip_node"
    - "fail_case"
    - "fallback_node:<node_id>"

  ## Examples

      iex> validate_guard_action("skip_node")
      :ok

      iex> validate_guard_action("fail_case")
      :ok

      iex> validate_guard_action("fallback_node:n5_backup")
      :ok

      iex> validate_guard_action("invalid")
      {:error, "Invalid guard action: 'invalid' (must be 'skip_node', 'fail_case', or 'fallback_node:<id>')"}
  """
  @spec validate_guard_action(any()) :: :ok | {:error, String.t()}
  def validate_guard_action("skip_node"), do: :ok
  def validate_guard_action("fail_case"), do: :ok

  def validate_guard_action("fallback_node:" <> node_id) when byte_size(node_id) > 0 do
    # Validate fallback node ID format
    validate_node_id(node_id)
  end

  def validate_guard_action(action) when is_binary(action) do
    {:error,
     "Invalid guard action: '#{action}' (must be 'skip_node', 'fail_case', or 'fallback_node:<id>')"}
  end

  def validate_guard_action(action) do
    {:error, "Guard action must be a string (got: #{inspect(action)})"}
  end

  # === Tag Validation ===

  @doc """
  Validate node tag.

  ## Rules

  - Must be non-empty string
  - Recommended format: "<category>:<value>"
  - Examples: "agent:email-intel", "mcp:haveibeenpwned", "capability:osint"

  ## Examples

      iex> validate_tag("agent:email-intel")
      :ok

      iex> validate_tag("mcp:haveibeenpwned")
      :ok

      iex> validate_tag("")
      {:error, "Tag cannot be empty"}
  """
  @spec validate_tag(any()) :: :ok | {:error, String.t()}
  def validate_tag(tag) when is_binary(tag) and byte_size(tag) > 0 do
    :ok
  end

  def validate_tag(tag) when is_binary(tag) and byte_size(tag) == 0 do
    {:error, "Tag cannot be empty"}
  end

  def validate_tag(tag) do
    {:error, "Tag must be a string (got: #{inspect(tag)})"}
  end

  # === Composite Validation ===

  @doc """
  Validate list of artifacts (all must be valid artifact names).

  ## Examples

      iex> validate_artifact_list(["data", "result"])
      :ok

      iex> validate_artifact_list(["data", ""])
      {:error, ["Artifact at index 1: Artifact name cannot be empty"]}

      iex> validate_artifact_list("not_a_list")
      {:error, "Artifact list must be a list (got: \"not_a_list\")"}
  """
  @spec validate_artifact_list(any()) :: :ok | {:error, String.t() | [String.t()]}
  def validate_artifact_list(artifacts) when is_list(artifacts) do
    errors =
      artifacts
      |> Enum.with_index()
      |> Enum.flat_map(fn {artifact, index} ->
        case validate_artifact_name(artifact) do
          :ok -> []
          {:error, message} -> ["Artifact at index #{index}: #{message}"]
        end
      end)

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  def validate_artifact_list(artifacts) do
    {:error, "Artifact list must be a list (got: #{inspect(artifacts)})"}
  end

  @doc """
  Validate list of tags (all must be valid tags).

  ## Examples

      iex> validate_tag_list(["agent:test", "mcp:tool"])
      :ok

      iex> validate_tag_list(["valid", ""])
      {:error, ["Tag at index 1: Tag cannot be empty"]}
  """
  @spec validate_tag_list(any()) :: :ok | {:error, String.t() | [String.t()]}
  def validate_tag_list(tags) when is_list(tags) do
    errors =
      tags
      |> Enum.with_index()
      |> Enum.flat_map(fn {tag, index} ->
        case validate_tag(tag) do
          :ok -> []
          {:error, message} -> ["Tag at index #{index}: #{message}"]
        end
      end)

    case errors do
      [] -> :ok
      errors -> {:error, errors}
    end
  end

  def validate_tag_list(tags) do
    {:error, "Tag list must be a list (got: #{inspect(tags)})"}
  end
end
