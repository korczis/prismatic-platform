defmodule PrismaticWeb.Security.BillingStatusValidator do
  @moduledoc """
  ARCHER SUPREME SECURITY: Billing Status Validation Module

  Provides secure billing status validation to prevent atom table exhaustion attacks
  from Stripe webhook data or user-controlled billing parameters.

  ## Security Considerations

  Billing status data comes from external sources (Stripe webhooks, payment processors)
  and user inputs, making it a critical attack vector. This module prevents atom table
  exhaustion by validating against strict whitelists before atom conversion.

  ## Usage

      iex> alias PrismaticWeb.Security.BillingStatusValidator
      iex> BillingStatusValidator.validate_subscription_status("active")
      {:ok, :active}
      iex> BillingStatusValidator.validate_payment_status("malicious_status")
      {:error, :invalid_status}

  ## Telemetry

  Security violations are logged and emit telemetry events for monitoring:
  - `[:prismatic_web, :security, :billing_status_validation]`
  """

  require Logger

  # Stripe subscription statuses - official documented values from Stripe API
  @valid_subscription_statuses [
    # Active states
    "active",
    "trialing",

    # Inactive states
    "incomplete",
    "incomplete_expired",
    "past_due",
    "canceled",
    "unpaid",
    "paused"
  ]

  # Payment status types for invoices and charges
  @valid_payment_statuses [
    # Invoice statuses
    "draft",
    "open",
    "paid",
    "uncollectible",
    "void",

    # Payment intent statuses
    "requires_payment_method",
    "requires_confirmation",
    "requires_action",
    "processing",
    "requires_capture",
    "canceled",
    "succeeded"
  ]

  # Plan interval types
  @valid_intervals [
    "day",
    "week",
    "month",
    "year"
  ]

  @typedoc "Valid subscription status atoms"
  @type subscription_status ::
          :active | :trialing | :incomplete | :incomplete_expired | :past_due | :canceled | :unpaid | :paused

  @typedoc "Valid payment status atoms"
  @type payment_status ::
          :draft
          | :open
          | :paid
          | :uncollectible
          | :void
          | :requires_payment_method
          | :requires_confirmation
          | :requires_action
          | :processing
          | :requires_capture
          | :canceled
          | :succeeded

  @typedoc "Valid interval atoms"
  @type interval :: :day | :week | :month | :year

  @doc """
  Validates a subscription status string and safely converts to atom.

  Returns `{:ok, atom}` for valid statuses, `{:error, :invalid_status}` otherwise.

  ## Examples

      iex> BillingStatusValidator.validate_subscription_status("active")
      {:ok, :active}

      iex> BillingStatusValidator.validate_subscription_status("malicious_status")
      {:error, :invalid_status}
  """
  @spec validate_subscription_status(String.t()) :: {:ok, subscription_status()} | {:error, :invalid_status}
  def validate_subscription_status(status_string) when is_binary(status_string) do
    if status_string in @valid_subscription_statuses do
      # Safe to convert - status is whitelisted
      # Use String.to_atom/1 for whitelisted values only (bounded atom creation)
      atom = String.to_atom(status_string)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :billing_status_validation],
        %{count: 1},
        %{status: status_string, result: :valid, type: :subscription}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown subscription statuses
      Logger.warning(
        "SECURITY: Invalid subscription status validation attempted",
        status: status_string,
        valid_statuses: @valid_subscription_statuses,
        type: :subscription
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :billing_status_validation],
        %{count: 1},
        %{status: status_string, result: :invalid, severity: :warning, type: :subscription}
      )

      {:error, :invalid_status}
    end
  end

  def validate_subscription_status(_), do: {:error, :invalid_status}

  @doc """
  Validates a payment status string and safely converts to atom.

  Returns `{:ok, atom}` for valid statuses, `{:error, :invalid_status}` otherwise.
  """
  @spec validate_payment_status(String.t()) :: {:ok, payment_status()} | {:error, :invalid_status}
  def validate_payment_status(status_string) when is_binary(status_string) do
    if status_string in @valid_payment_statuses do
      # Safe to convert - status is whitelisted
      atom = String.to_atom(status_string)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :billing_status_validation],
        %{count: 1},
        %{status: status_string, result: :valid, type: :payment}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown payment statuses
      Logger.warning(
        "SECURITY: Invalid payment status validation attempted",
        status: status_string,
        valid_statuses: @valid_payment_statuses,
        type: :payment
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :billing_status_validation],
        %{count: 1},
        %{status: status_string, result: :invalid, severity: :warning, type: :payment}
      )

      {:error, :invalid_status}
    end
  end

  def validate_payment_status(_), do: {:error, :invalid_status}

  @doc """
  Validates an interval string and safely converts to atom.

  Returns `{:ok, atom}` for valid intervals, `{:error, :invalid_status}` otherwise.
  """
  @spec validate_interval(String.t()) :: {:ok, interval()} | {:error, :invalid_status}
  def validate_interval(interval_string) when is_binary(interval_string) do
    if interval_string in @valid_intervals do
      # Safe to convert - interval is whitelisted
      atom = String.to_atom(interval_string)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :billing_status_validation],
        %{count: 1},
        %{interval: interval_string, result: :valid, type: :interval}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown intervals
      Logger.warning(
        "SECURITY: Invalid interval validation attempted",
        interval: interval_string,
        valid_intervals: @valid_intervals,
        type: :interval
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :billing_status_validation],
        %{count: 1},
        %{interval: interval_string, result: :invalid, severity: :warning, type: :interval}
      )

      {:error, :invalid_status}
    end
  end

  def validate_interval(_), do: {:error, :invalid_status}

  @doc """
  Returns the list of valid subscription status types.
  """
  @spec valid_subscription_statuses() :: [String.t()]
  def valid_subscription_statuses, do: @valid_subscription_statuses

  @doc """
  Returns the list of valid payment status types.
  """
  @spec valid_payment_statuses() :: [String.t()]
  def valid_payment_statuses, do: @valid_payment_statuses

  @doc """
  Returns the list of valid interval types.
  """
  @spec valid_intervals() :: [String.t()]
  def valid_intervals, do: @valid_intervals

  @doc """
  Validates a subscription status with fallback to default.

  Returns the validated atom for valid statuses, or the default atom for invalid ones.
  """
  @spec validate_subscription_status_with_fallback(String.t(), subscription_status()) :: subscription_status()
  def validate_subscription_status_with_fallback(status_string, default_status)
      when is_binary(status_string) and is_atom(default_status) do
    case validate_subscription_status(status_string) do
      {:ok, status_atom} -> status_atom
      {:error, :invalid_status} -> default_status
    end
  end

  def validate_subscription_status_with_fallback(_, default_status) when is_atom(default_status), do: default_status
end
