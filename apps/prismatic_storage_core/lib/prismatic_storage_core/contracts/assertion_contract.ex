defmodule PrismaticStorageCore.Contracts.AssertionContract do
  @moduledoc """
  Contract specification for Epistemic Assertions.

  An assertion represents a semantic claim about reality, backed by evidence.
  Unlike raw artifacts, assertions carry meaning and can be triangulated
  across multiple sources for conflict detection and confidence scoring.

  ## Assertion Semantics

  Every assertion makes a specific claim about an entity:
  - **claim**: What type of statement is being made (e.g., :domain_resolves_to_ip)
  - **subject**: The entity the claim is about
  - **value**: The claimed value
  - **confidence**: 0.0-1.0 based on source reliability × extraction quality

  ## Confidence Calculation

  ```
  final_confidence = source_base_confidence × extraction_quality × recency_factor
  ```

  ## Required Fields

  | Field | Type | Description |
  |-------|------|-------------|
  | id | String.t() | Unique assertion identifier |
  | claim | claim_type() | Type of claim being made |
  | subject | map() | Entity the claim is about |
  | value | term() | The claimed value |
  | source_id | atom() | Source that produced this |
  | artifact_hash | String.t() | Links to raw evidence |
  | confidence | float() | 0.0-1.0 confidence score |
  | created_at | DateTime.t() | When assertion was created |

  ## Optional Fields

  | Field | Type | Description |
  |-------|------|-------------|
  | extraction_path | String.t() | How claim was derived |
  | metadata | map() | Additional context |

  ## Claim Types

  Standard claim types for OSINT investigations:
  - `:domain_resolves_to_ip` - DNS resolution
  - `:domain_has_mx` - MX record presence
  - `:domain_has_nameserver` - NS record
  - `:domain_has_web_presence` - HTTP response
  - `:company_exists_in_registry` - Registry presence
  - `:company_has_legal_form` - Legal structure
  - `:company_name` - Official name
  - `:email_linked_to_account` - Account association
  - `:person_has_public_code_activity` - GitHub/GitLab

  ## GitLab Tracking

  - EPIC: #119 Epistemic Pipeline B+A
  - Issue: #121 EP-002 Ingestion Contract Architecture

  ## Examples

      iex> assertion = %{
      ...>   id: "assertion_123",
      ...>   claim: :domain_resolves_to_ip,
      ...>   subject: %{type: :domain, name: "example.com"},
      ...>   value: "192.168.1.1",
      ...>   source_id: :dns_resolver,
      ...>   artifact_hash: "abc123...",
      ...>   confidence: 0.95,
      ...>   created_at: ~U[2025-12-14 10:00:00Z]
      ...> }
      iex> AssertionContract.validate(assertion)
      :ok
  """

  require Logger

  @type validation_error :: {atom(), String.t()}

  @type claim_type ::
          :domain_resolves_to_ip
          | :domain_has_mx
          | :domain_has_nameserver
          | :domain_has_web_presence
          | :company_exists_in_registry
          | :company_has_legal_form
          | :company_has_statutory_representative
          | :company_name
          | :email_linked_to_account
          | :person_has_public_code_activity
          | :person_github_username
          | atom()

  @type assertion :: %{
          required(:id) => String.t(),
          required(:claim) => claim_type(),
          required(:subject) => map(),
          required(:value) => term(),
          required(:source_id) => atom(),
          required(:artifact_hash) => String.t(),
          required(:confidence) => float(),
          required(:created_at) => DateTime.t(),
          optional(:extraction_path) => String.t() | nil,
          optional(:metadata) => map()
        }

  @required_fields [
    :id,
    :claim,
    :subject,
    :value,
    :source_id,
    :artifact_hash,
    :confidence,
    :created_at
  ]

  @type_specs %{
    id: :string,
    claim: :atom,
    subject: :map,
    value: :any,
    source_id: :atom,
    artifact_hash: :string,
    confidence: :float,
    created_at: :datetime,
    extraction_path: {:nullable, :string},
    metadata: :map
  }

  @constraints %{
    id: %{min_length: 1, max_length: 255, pattern: ~r/^assertion_/},
    artifact_hash: %{min_length: 64, max_length: 64, pattern: ~r/^[a-f0-9]{64}$/},
    confidence: %{min: 0.0, max: 1.0}
  }

  @known_claims [
    :domain_resolves_to_ip,
    :domain_has_mx,
    :domain_has_nameserver,
    :domain_has_web_presence,
    :company_exists_in_registry,
    :company_has_legal_form,
    :company_has_statutory_representative,
    :company_name,
    :company_legal_form,
    :email_linked_to_account,
    :person_has_public_code_activity,
    :person_github_username
  ]

  @doc """
  Validates an assertion against the contract specification.

  ## Parameters

  - `assertion` - Map containing assertion fields

  ## Returns

  - `:ok` - Assertion is valid
  - `{:error, errors}` - Validation failed with list of errors

  ## Examples

      iex> AssertionContract.validate(%{id: "assertion_1", claim: :domain_resolves_to_ip, ...})
      :ok

      iex> AssertionContract.validate(%{})
      {:error, [{:missing_required, "id"}, ...]}
  """
  @spec validate(map()) :: :ok | {:error, [validation_error()]}
  def validate(assertion) when is_map(assertion) do
    errors =
      []
      |> validate_required_fields(assertion)
      |> validate_types(assertion)
      |> validate_constraints(assertion)
      |> warn_unknown_claim(assertion)

    case errors do
      [] -> :ok
      errors -> {:error, Enum.reverse(errors)}
    end
  end

  def validate(_), do: {:error, [{:invalid_input, "assertion must be a map"}]}

  @doc """
  Validates an assertion and returns detailed validation result.

  ## Parameters

  - `assertion` - Map containing assertion fields

  ## Returns

  - `{:ok, validated_assertion}` - Assertion is valid, returns normalized assertion
  - `{:error, errors}` - Validation failed with list of errors
  """
  @spec validate_and_normalize(map()) :: {:ok, assertion()} | {:error, [validation_error()]}
  @doc """
  Validates and normalize given assertion.

    iex> PrismaticStorageCore.Contracts.AssertionContract.validate_and_normalize(arg_1)
    {:ok, validated}

    iex> PrismaticStorageCore.Contracts.AssertionContract.validate_and_normalize(arg_2)
    {:ok, validated}

    iex> PrismaticStorageCore.Contracts.AssertionContract.validate_and_normalize(arg_3)
    {:ok, validated}
  """
  def validate_and_normalize(assertion) when is_map(assertion) do
    case validate(assertion) do
      :ok ->
        normalized =
          assertion
          |> Map.put_new(:metadata, %{})
          |> Map.put_new(:extraction_path, nil)

        {:ok, normalized}

      error ->
        error
    end
  end

  @doc """
  Detects if two assertions conflict (same claim, same subject, different values).

  ## Parameters

  - `assertion1` - First assertion
  - `assertion2` - Second assertion

  ## Returns

  - `true` if assertions conflict
  - `false` otherwise
  """
  @spec conflicts?(assertion(), assertion()) :: boolean()
  def conflicts?(
        %{claim: claim, subject: subject, value: value1},
        %{claim: claim, subject: subject, value: value2}
      ) do
    value1 != value2
  end

  def conflicts?(_, _), do: false

  @doc """
  Detects conflicts in a list of assertions.

  ## Parameters

  - `assertions` - List of assertions to check

  ## Returns

  List of conflict tuples: `{assertion1, assertion2, :conflict}`
  """
  @spec detect_conflicts([assertion()]) :: [{assertion(), assertion(), :conflict}]
  @doc """
  Executes detect conflicts.

    iex> PrismaticStorageCore.Contracts.AssertionContract.detect_conflicts(arg_1)
    result

    iex> PrismaticStorageCore.Contracts.AssertionContract.detect_conflicts(arg_2)
    result

    iex> PrismaticStorageCore.Contracts.AssertionContract.detect_conflicts(arg_3)
    result
  """
  def detect_conflicts(assertions) when is_list(assertions) do
    assertions
    |> Enum.with_index()
    |> Enum.flat_map(fn {a1, i} ->
      assertions
      |> Enum.drop(i + 1)
      |> Enum.filter(&conflicts?(a1, &1))
      |> Enum.map(fn a2 -> {a1, a2, :conflict} end)
    end)
  end

  @doc """
  Checks if an assertion is from an authoritative source (confidence >= 0.8).

  ## Parameters

  - `assertion` - Assertion to check

  ## Returns

  - `true` if authoritative
  - `false` otherwise
  """
  @spec authoritative?(assertion()) :: boolean()
  def authoritative?(%{confidence: confidence}) when confidence >= 0.8, do: true
  def authoritative?(_), do: false

  @doc """
  Groups assertions by claim type.

  ## Parameters

  - `assertions` - List of assertions

  ## Returns

  Map of claim types to assertion lists
  """
  @spec group_by_claim([assertion()]) :: %{claim_type() => [assertion()]}
  @doc """
  Executes group by claim.

    iex> PrismaticStorageCore.Contracts.AssertionContract.group_by_claim(arg_1)
    result

    iex> PrismaticStorageCore.Contracts.AssertionContract.group_by_claim(arg_2)
    result

    iex> PrismaticStorageCore.Contracts.AssertionContract.group_by_claim(arg_3)
    result
  """
  def group_by_claim(assertions) when is_list(assertions) do
    Enum.group_by(assertions, & &1.claim)
  end

  @doc """
  Groups assertions by subject.

  ## Parameters

  - `assertions` - List of assertions

  ## Returns

  Map of subjects to assertion lists
  """
  @spec group_by_subject([assertion()]) :: %{map() => [assertion()]}
  @doc """
  Executes group by subject.

    iex> PrismaticStorageCore.Contracts.AssertionContract.group_by_subject(arg_1)
    result

    iex> PrismaticStorageCore.Contracts.AssertionContract.group_by_subject(arg_2)
    result

    iex> PrismaticStorageCore.Contracts.AssertionContract.group_by_subject(arg_3)
    result
  """
  def group_by_subject(assertions) when is_list(assertions) do
    Enum.group_by(assertions, & &1.subject)
  end

  @doc """
  Calculates combined confidence from multiple assertions about the same claim.

  Uses formula: 1 - Π(1 - confidence_i) for corroborating assertions.

  ## Parameters

  - `assertions` - List of assertions with same claim/subject

  ## Returns

  Combined confidence score (0.0-1.0)
  """
  @spec combined_confidence([assertion()]) :: float()
  @doc """
  Executes combined confidence.

    iex> PrismaticStorageCore.Contracts.AssertionContract.combined_confidence(arg_1)
    result

    iex> PrismaticStorageCore.Contracts.AssertionContract.combined_confidence(arg_2)
    result

    iex> PrismaticStorageCore.Contracts.AssertionContract.combined_confidence(arg_3)
    result
  """
  def combined_confidence([]), do: 0.0

  def combined_confidence([single]), do: single.confidence

  def combined_confidence(assertions) do
    # For corroborating evidence: 1 - product of (1 - individual confidences)
    product = Enum.reduce(assertions, 1.0, fn a, acc -> acc * (1.0 - a.confidence) end)
    min(1.0, 1.0 - product)
  end

  @doc """
  Returns the list of required fields for assertions.
  """
  @spec required_fields() :: [atom()]
  def required_fields, do: @required_fields

  @doc """
  Returns the type specifications for assertion fields.
  """
  @spec type_specs() :: map()
  def type_specs, do: @type_specs

  @doc """
  Returns the constraints for assertion fields.
  """
  @spec constraints() :: map()
  def constraints, do: @constraints

  @doc """
  Returns the list of known claim types.
  """
  @spec known_claims() :: [claim_type()]
  def known_claims, do: @known_claims

  ## Private Functions

  defp validate_required_fields(errors, assertion) do
    @required_fields
    |> Enum.reduce(errors, fn field, acc ->
      if Map.has_key?(assertion, field) do
        acc
      else
        [{:missing_required, to_string(field)} | acc]
      end
    end)
  end

  defp validate_types(errors, assertion) do
    assertion
    |> Enum.reduce(errors, fn {key, value}, acc ->
      case Map.get(@type_specs, key) do
        nil ->
          # Unknown field - could be metadata, allow it
          acc

        :any ->
          # Any type allowed for value field
          acc

        expected_type ->
          if valid_type?(value, expected_type) do
            acc
          else
            [
              {:type_mismatch,
               "#{key}: expected #{inspect(expected_type)}, got #{inspect(value)}"}
              | acc
            ]
          end
      end
    end)
  end

  defp validate_constraints(errors, assertion) do
    @constraints
    |> Enum.reduce(errors, fn {field, field_constraints}, acc ->
      case Map.get(assertion, field) do
        nil ->
          acc

        value ->
          validate_field_constraints(acc, field, value, field_constraints)
      end
    end)
  end

  defp warn_unknown_claim(errors, %{claim: claim}) when is_atom(claim) do
    unless claim in @known_claims do
      Logger.warning("[AssertionContract] Unknown claim type: #{claim}")
    end

    errors
  end

  defp warn_unknown_claim(errors, _), do: errors

  defp validate_field_constraints(errors, field, value, constraints) do
    constraints
    |> Enum.reduce(errors, fn {constraint_type, constraint_value}, acc ->
      case validate_constraint(value, constraint_type, constraint_value) do
        :ok -> acc
        {:error, msg} -> [{:constraint_violation, "#{field}: #{msg}"} | acc]
      end
    end)
  end

  defp validate_constraint(value, :min_length, min) when is_binary(value) do
    if String.length(value) >= min, do: :ok, else: {:error, "must be at least #{min} characters"}
  end

  defp validate_constraint(value, :max_length, max) when is_binary(value) do
    if String.length(value) <= max, do: :ok, else: {:error, "must be at most #{max} characters"}
  end

  defp validate_constraint(value, :pattern, pattern) when is_binary(value) do
    if Regex.match?(pattern, value), do: :ok, else: {:error, "does not match required pattern"}
  end

  defp validate_constraint(value, :min, min) when is_number(value) do
    if value >= min, do: :ok, else: {:error, "must be at least #{min}"}
  end

  defp validate_constraint(value, :max, max) when is_number(value) do
    if value <= max, do: :ok, else: {:error, "must be at most #{max}"}
  end

  defp validate_constraint(_value, _type, _constraint), do: :ok

  defp valid_type?(nil, {:nullable, _}), do: true
  defp valid_type?(value, {:nullable, type}), do: valid_type?(value, type)
  defp valid_type?(value, :string), do: is_binary(value)
  defp valid_type?(value, :atom), do: is_atom(value)
  defp valid_type?(value, :integer), do: is_integer(value)
  defp valid_type?(value, :float), do: is_float(value) or is_integer(value)
  defp valid_type?(value, :map), do: is_map(value)
  defp valid_type?(%DateTime{}, :datetime), do: true
  defp valid_type?(_, :datetime), do: false
  defp valid_type?(_, _), do: false
end
