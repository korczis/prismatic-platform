defmodule PrismaticBifurcation.DecisionEnvelope.Validator do
  @moduledoc """
  Decision Integrity Layer - Validation Engine.

  Provides comprehensive validation of DecisionEnvelopes against
  the 14 formal invariants and additional structural checks.

  ## Validation Levels

  - **L1 (Basic)**: Bounds and type checks only
  - **L2 (Standard)**: L1 + structural integrity
  - **L3 (Strict)**: L2 + semantic consistency
  - **L4 (Complete)**: L3 + cryptographic integrity

  ## Usage

      envelope = DecisionEnvelope.new(...)

      # Standard validation
      {:ok, validated} = DecisionEnvelope.Validator.validate(envelope)

      # Strict validation
      {:ok, validated} = DecisionEnvelope.Validator.validate(envelope, level: :l3)

      # Validate specific invariants
      {:ok, validated} = DecisionEnvelope.Validator.validate(envelope, only: [:i1, :i2, :i3])

  """

  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.DecisionEnvelope.{Audit, Invariants}

  @type validation_opts :: [
          level: DecisionEnvelope.validation_level(),
          only: [Invariants.invariant_id()],
          except: [Invariants.invariant_id()],
          strict: boolean()
        ]

  @doc """
  Validate an envelope against invariants.

  Returns `{:ok, validated_envelope}` with updated validation timestamp
  and level, or `{:error, violations}` with list of failed invariants.

  ## Options

  - `:level` - Validation level (:l1, :l2, :l3, :l4), default :l2
  - `:only` - Only check these specific invariants
  - `:except` - Skip these invariants
  - `:strict` - Treat warnings as errors (default: false)

  """
  @spec validate(DecisionEnvelope.t(), validation_opts()) ::
          {:ok, DecisionEnvelope.t()} | {:error, [Invariants.violation()]}
  def validate(%DecisionEnvelope{} = envelope, opts \\ []) do
    level = Keyword.get(opts, :level, :l2)
    strict = Keyword.get(opts, :strict, false)

    violations = get_violations(envelope, opts)

    # Filter by severity if not strict
    effective_violations =
      if strict do
        violations
      else
        Enum.filter(violations, &(&1.severity == :error))
      end

    if Enum.empty?(effective_violations) do
      validated_envelope = %{
        envelope
        | validated_at: DateTime.utc_now(),
          validation_level: level
      }

      # Record validation success
      audited =
        Audit.record(validated_envelope, :validated, %{
          level: level,
          warnings: length(violations) - length(effective_violations)
        })

      {:ok, audited}
    else
      {:error, effective_violations}
    end
  end

  @doc """
  Validate and raise on failure.

  """
  @spec validate!(DecisionEnvelope.t(), validation_opts()) :: DecisionEnvelope.t()
  def validate!(%DecisionEnvelope{} = envelope, opts \\ []) do
    case validate(envelope, opts) do
      {:ok, validated} ->
        validated

      {:error, violations} ->
        raise DecisionEnvelope.ValidationError, violations: violations
    end
  end

  @doc """
  Get all violations without updating envelope.

  """
  @spec get_violations(DecisionEnvelope.t(), validation_opts()) :: [Invariants.violation()]
  def get_violations(%DecisionEnvelope{} = envelope, opts \\ []) do
    level = Keyword.get(opts, :level, :l2)
    only = Keyword.get(opts, :only)
    except = Keyword.get(opts, :except, [])

    invariants =
      if only do
        only
      else
        Invariants.invariants_for_level(level)
      end

    invariants_to_check = invariants -- except

    invariants_to_check
    |> Enum.map(&Invariants.check_invariant(&1, envelope))
    |> Enum.filter(fn
      :ok -> false
      {:violation, _} -> true
    end)
    |> Enum.map(fn {:violation, v} -> v end)
  end

  @doc """
  Check if envelope is valid at a given level.

  """
  @spec valid?(DecisionEnvelope.t(), validation_opts()) :: boolean()
  def valid?(%DecisionEnvelope{} = envelope, opts \\ []) do
    case validate(envelope, opts) do
      {:ok, _} -> true
      {:error, _} -> false
    end
  end

  @doc """
  Validate a batch of envelopes.

  Returns `{:ok, validated_envelopes}` if all pass, or
  `{:error, failures}` with map of envelope ID -> violations.

  """
  @spec validate_batch([DecisionEnvelope.t()], validation_opts()) ::
          {:ok, [DecisionEnvelope.t()]} | {:error, map()}
  def validate_batch(envelopes, opts \\ []) when is_list(envelopes) do
    results =
      envelopes
      |> Enum.map(fn envelope ->
        {envelope.id, validate(envelope, opts)}
      end)

    failures =
      results
      |> Enum.filter(fn
        {_id, {:error, _}} -> true
        _ -> false
      end)
      |> Enum.into(%{}, fn {id, {:error, violations}} -> {id, violations} end)

    if Enum.empty?(failures) do
      validated = Enum.map(results, fn {_id, {:ok, env}} -> env end)
      {:ok, validated}
    else
      {:error, failures}
    end
  end

  @doc """
  Get validation summary for an envelope.

  """
  @spec summary(DecisionEnvelope.t(), validation_opts()) :: map()
  def summary(%DecisionEnvelope{} = envelope, opts \\ []) do
    level = Keyword.get(opts, :level, :l2)
    violations = get_violations(envelope, opts)

    errors = Enum.filter(violations, &(&1.severity == :error))
    warnings = Enum.filter(violations, &(&1.severity == :warning))

    %{
      envelope_id: envelope.id,
      validation_level: level,
      valid: Enum.empty?(errors),
      error_count: length(errors),
      warning_count: length(warnings),
      errors: Enum.map(errors, & &1.invariant),
      warnings: Enum.map(warnings, & &1.invariant),
      checked_invariants: Invariants.invariants_for_level(level)
    }
  end

  @doc """
  Validate lineage chain by checking all parent envelopes exist
  and form a valid chain.

  This is an optional deep validation that requires access to
  a storage/registry of envelopes.

  """
  @spec validate_lineage(DecisionEnvelope.t(), (String.t() -> DecisionEnvelope.t() | nil)) ::
          {:ok, :valid} | {:error, term()}
  def validate_lineage(%DecisionEnvelope{parent_ids: []}, _lookup_fn) do
    {:ok, :valid}
  end

  def validate_lineage(%DecisionEnvelope{parent_ids: parent_ids} = envelope, lookup_fn)
      when is_function(lookup_fn, 1) do
    missing_parents =
      parent_ids
      |> Enum.filter(fn parent_id ->
        is_nil(lookup_fn.(parent_id))
      end)

    case missing_parents do
      [] ->
        # All parents exist, check temporal ordering
        parents = Enum.map(parent_ids, lookup_fn)

        temporal_violations =
          parents
          |> Enum.filter(fn parent ->
            DateTime.compare(parent.created_at, envelope.created_at) == :gt
          end)

        if Enum.empty?(temporal_violations) do
          {:ok, :valid}
        else
          {:error, {:parent_created_after_child, Enum.map(temporal_violations, & &1.id)}}
        end

      _ ->
        {:error, {:missing_parents, missing_parents}}
    end
  end

  @doc """
  Verify signature of a sealed envelope.

  """
  @spec verify_signature(DecisionEnvelope.t()) :: {:ok, :valid} | {:error, term()}
  def verify_signature(%DecisionEnvelope{sealed: false}) do
    {:error, :not_sealed}
  end

  def verify_signature(%DecisionEnvelope{signature: nil}) do
    {:error, :no_signature}
  end

  def verify_signature(%DecisionEnvelope{} = envelope) do
    # Recompute signature and compare
    content =
      envelope
      |> Map.from_struct()
      |> Map.drop([:signature, :audit_events])
      |> :erlang.term_to_binary()

    expected_signature = :crypto.hash(:sha256, content)

    if expected_signature == envelope.signature do
      {:ok, :valid}
    else
      {:error, :signature_mismatch}
    end
  end
end

defmodule PrismaticBifurcation.DecisionEnvelope.ValidationError do
  @moduledoc """
  Exception raised when DecisionEnvelope validation fails.

  """

  defexception [:violations, :message]

  @impl true
  def exception(opts) do
    violations = Keyword.fetch!(opts, :violations)

    message =
      "DecisionEnvelope validation failed:\n" <>
        Enum.map_join(violations, "\n", fn v ->
          "  - #{v.invariant}: #{v.message}"
        end)

    %__MODULE__{
      violations: violations,
      message: message
    }
  end
end
