defmodule Prismatic.Validation.Policy do
  @moduledoc """
  Validation Policy - defines weights, timeouts, retry strategies, and idempotence rules.

  Centralized policy configuration for validation orchestration.

  ## Configuration

      config :prismatic, Prismatic.Validation.Policy,
        confidence_weights: %{
          prolog: 0.35,
          lean4: 0.40,
          nabla: 0.25
        },
        default_timeout_ms: 300_000,
        retry_attempts: 3,
        retry_backoff_ms: 1000,
        idempotence_window_ms: 300_000

  ## Usage

      # Get weighted confidence
      confidence = Policy.calculate_weighted_confidence(%{
        prolog: 0.9,
        lean4: 0.95,
        nabla: 0.88
      })

      # Check if should retry
      should_retry = Policy.should_retry?(attempt: 1, error: :timeout)

      # Check idempotence
      {:ok, :new_session} = Policy.check_idempotence(investigation_id, type, timestamp)
  """

  require Logger

  @type confidence_map :: %{
          required(:prolog) => float(),
          required(:lean4) => float(),
          required(:nabla) => float()
        }
  @type retry_decision :: :retry | :fail
  @type idempotence_check :: {:ok, :new_session | :merge_existing} | {:error, term()}

  ## Confidence Weights

  @doc """
  Get confidence weights for each validator.

  Returns weight map with keys :prolog, :lean4, :nabla.
  Weights must sum to 1.0.
  """
  @spec confidence_weights() :: confidence_map()
  def confidence_weights do
    Application.get_env(:prismatic, __MODULE__)[:confidence_weights] ||
      %{
        prolog: 0.35,
        # Logical consistency - foundational
        lean4: 0.40,
        # Formal proof - highest rigor
        nabla: 0.25
        # Epistemic analysis - supplementary
      }
  end

  @doc """
  Calculate weighted overall confidence from individual validator confidences.

  ## Examples

      iex> calculate_weighted_confidence(%{prolog: 0.9, lean4: 0.95, nabla: 0.88})
      0.915

      iex> calculate_weighted_confidence(%{prolog: 0.5, lean4: 0.6, nabla: 0.7})
      0.58
  """
  @spec calculate_weighted_confidence(confidence_map()) :: float()
  def calculate_weighted_confidence(confidences) do
    weights = confidence_weights()

    prolog_weighted = Map.get(confidences, :prolog, 0.0) * weights.prolog
    lean4_weighted = Map.get(confidences, :lean4, 0.0) * weights.lean4
    nabla_weighted = Map.get(confidences, :nabla, 0.0) * weights.nabla

    overall = prolog_weighted + lean4_weighted + nabla_weighted

    # Round to 4 decimal places
    Float.round(overall, 4)
  end

  ## Timeouts

  @doc """
  Get default validation timeout in milliseconds.

  Default: 300_000ms (5 minutes)
  """
  @spec default_timeout_ms() :: pos_integer()
  def default_timeout_ms do
    Application.get_env(:prismatic, __MODULE__)[:default_timeout_ms] || 300_000
  end

  @doc """
  Get timeout for specific validator.

  Can override per-validator if configured.
  """
  @spec timeout_for(atom()) :: pos_integer()
  def timeout_for(validator) when validator in [:prolog, :lean4, :nabla] do
    overrides = Application.get_env(:prismatic, __MODULE__)[:timeout_overrides] || %{}
    Map.get(overrides, validator, default_timeout_ms())
  end

  ## Retry Policy

  @doc """
  Get maximum retry attempts.

  Default: 3 attempts
  """
  @spec max_retry_attempts() :: non_neg_integer()
  def max_retry_attempts do
    Application.get_env(:prismatic, __MODULE__)[:retry_attempts] || 3
  end

  @doc """
  Get retry backoff duration in milliseconds.

  Default: 1000ms (exponential backoff applied)
  """
  @spec retry_backoff_ms() :: pos_integer()
  def retry_backoff_ms do
    Application.get_env(:prismatic, __MODULE__)[:retry_backoff_ms] || 1000
  end

  @doc """
  Determine if validation should be retried based on attempt and error.

  ## Examples

      iex> should_retry?(attempt: 1, error: :timeout)
      :retry

      iex> should_retry?(attempt: 4, error: :timeout)
      :fail

      iex> should_retry?(attempt: 1, error: :invalid_input)
      :fail
  """
  @spec should_retry?(keyword()) :: retry_decision()
  def should_retry?(opts) do
    attempt = Keyword.get(opts, :attempt, 1)
    error = Keyword.get(opts, :error)

    cond do
      # Exceeded max attempts
      attempt >= max_retry_attempts() ->
        :fail

      # Non-retryable errors
      error in [:invalid_input, :invalid_configuration] ->
        :fail

      # Retryable errors
      error in [:timeout, :temporary_failure, :network_error] ->
        :retry

      # Default: don't retry unknown errors
      true ->
        :fail
    end
  end

  @doc """
  Calculate backoff duration for retry attempt (exponential backoff).

  ## Examples

      iex> calculate_backoff(1)
      1000

      iex> calculate_backoff(2)
      2000

      iex> calculate_backoff(3)
      4000
  """
  @spec calculate_backoff(pos_integer()) :: pos_integer()
  def calculate_backoff(attempt) when attempt > 0 do
    base_backoff = retry_backoff_ms()
    # Exponential backoff: base * 2^(attempt - 1)
    trunc(base_backoff * :math.pow(2, attempt - 1))
  end

  ## Idempotence

  @doc """
  Get idempotence window in milliseconds.

  Duplicate requests within this window are merged.

  Default: 300_000ms (5 minutes)
  """
  @spec idempotence_window_ms() :: pos_integer()
  def idempotence_window_ms do
    Application.get_env(:prismatic, __MODULE__)[:idempotence_window_ms] || 300_000
  end

  @doc """
  Check if validation request is idempotent (duplicate within window).

  Returns :new_session if should create new session, :merge_existing if should merge.

  ## Examples

      # First request
      check_idempotence("inv_123", :company, ~U[2025-10-08 10:00:00Z])
      # => {:ok, :new_session}

      # Duplicate within 5 minutes
      check_idempotence("inv_123", :company, ~U[2025-10-08 10:03:00Z])
      # => {:ok, :merge_existing}

      # After window expired
      check_idempotence("inv_123", :company, ~U[2025-10-08 10:10:00Z])
      # => {:ok, :new_session}
  """
  @spec check_idempotence(String.t(), atom(), DateTime.t()) :: idempotence_check()
  def check_idempotence(investigation_id, validation_type, timestamp) do
    # This would query DB for recent sessions
    # For now, simple in-memory check via ETS

    table = :validation_idempotence_cache
    ensure_table_exists(table)

    key = {investigation_id, validation_type}
    window_ms = idempotence_window_ms()

    case :ets.lookup(table, key) do
      [] ->
        # No previous request - create new
        :ets.insert(table, {key, timestamp})
        {:ok, :new_session}

      [{^key, last_timestamp}] ->
        diff_ms = DateTime.diff(timestamp, last_timestamp, :millisecond)

        if diff_ms < window_ms do
          # Within idempotence window - merge
          Logger.info(
            "Idempotent request detected: #{investigation_id}/#{validation_type} " <>
              "(#{diff_ms}ms since last request)"
          )

          {:ok, :merge_existing}
        else
          # Outside window - create new
          :ets.insert(table, {key, timestamp})
          {:ok, :new_session}
        end
    end
  end

  ## Helpers

  defp ensure_table_exists(table) do
    case :ets.whereis(table) do
      :undefined ->
        try do
          :ets.new(table, [:set, :public, :named_table])
        catch
          :error, :badarg ->
            # Table already exists (race condition)
            :ok
        end

      _ref ->
        :ok
    end
  end
end
