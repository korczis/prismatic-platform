defmodule Sparkline.Billing.WelcomeCredits do
  @moduledoc """
  Welcome Credits allocation for new user registrations.

  Automatically allocates welcome credits to newly registered users with strict
  idempotency guarantees and configurable amount/enablement.

  ## Configuration

  Application config:
      config :sparkline, Sparkline.Billing.WelcomeCredits,
        enabled: true,
        amount_credits: 2

  Environment variables:
      WELCOME_CREDITS_ENABLED=true|false
      WELCOME_CREDITS_AMOUNT=2

  ## Product Rules

  - Welcome credits are allocated **once per user lifetime**
  - Uses reference_id pattern: `welcome_bonus_<user_id>`
  - Allocation happens synchronously during registration for simplicity
  - If allocation fails, registration still succeeds (graceful degradation)
  - Can be disabled instantly via environment variables

  ## Alternative: Per-Workspace Allocation

  For per-workspace allocation (not currently implemented), use:
      reference_id = `welcome_bonus_workspace_<workspace_id>`

  This would allow 2 credits per workspace instead of per user.
  """

  require Logger
  alias Sparkline.Billing.CreditLedgerRepository

  @default_amount_credits 2
  @default_enabled true

  @doc """
  Allocates welcome credits for a newly registered user.

  Returns:
  - `{:ok, balance}` - Credits allocated successfully, returns new balance
  - `{:ok, :disabled}` - Welcome credits are disabled via configuration
  - `{:error, :already_allocated}` - Credits were already allocated for this user
  - `{:error, reason}` - Other error (database, validation, etc.)

  ## Example

      iex> WelcomeCredits.allocate_welcome_credits(workspace_id, user_id)
      {:ok, #Decimal<2.00>}

      iex> WelcomeCredits.allocate_welcome_credits(workspace_id, user_id)
      {:error, :already_allocated}
  """
  @spec allocate_welcome_credits(String.t(), String.t()) ::
          {:ok, Decimal.t()} | {:ok, :disabled} | {:error, :already_allocated} | {:error, term()}
  def allocate_welcome_credits(workspace_id, user_id) do
    if enabled?() do
      amount = welcome_amount()
      reference_id = "welcome_bonus_#{user_id}"
      description = "Welcome bonus - #{format_amount(amount)} free analysis credits"

      case CreditLedgerRepository.add_credit(workspace_id, amount, description, %{
             reference_type: "purchase",
             reference_id: reference_id,
             metadata: %{
               user_id: user_id,
               allocation_type: "welcome_bonus",
               allocated_at: DateTime.utc_now()
             },
             idempotency_key: reference_id
           }) do
        {:ok, balance} ->
          Logger.info("Welcome credits allocated successfully",
            workspace_id: workspace_id,
            user_id: user_id,
            amount_credits: amount,
            new_balance: balance,
            reference_id: reference_id
          )

          {:ok, balance}

        {:error, %Ecto.Changeset{errors: [idempotency_key: {"has already been taken", _}]}} ->
          Logger.info("Welcome credits already allocated",
            workspace_id: workspace_id,
            user_id: user_id,
            reference_id: reference_id
          )

          {:error, :already_allocated}

        {:error, reason} ->
          Logger.error("Failed to allocate welcome credits",
            workspace_id: workspace_id,
            user_id: user_id,
            reason: inspect(reason),
            reference_id: reference_id
          )

          {:error, reason}
      end
    else
      Logger.debug("Welcome credits allocation skipped - disabled",
        workspace_id: workspace_id,
        user_id: user_id
      )

      {:ok, :disabled}
    end
  end

  @doc """
  Checks if welcome credits have already been allocated for a user.

  ## Example

      iex> WelcomeCredits.already_allocated?("user-123")
      false

      iex> WelcomeCredits.allocate_welcome_credits(workspace_id, "user-123")
      {:ok, #Decimal<2.00>}

      iex> WelcomeCredits.already_allocated?("user-123")
      true
  """
  @spec already_allocated?(String.t()) :: boolean()
  def already_allocated?(user_id) do
    reference_id = "welcome_bonus_#{user_id}"

    case Sparkline.Repo.get_by(Sparkline.Billing.Schemas.CreditTransaction,
           reference_id: reference_id
         ) do
      nil -> false
      _transaction -> true
    end
  end

  @doc """
  Returns the configured welcome credits amount.

  Priority:
  1. WELCOME_CREDITS_AMOUNT environment variable
  2. Application config amount_credits
  3. Default: 2 credits
  """
  @spec welcome_amount() :: Decimal.t()
  def welcome_amount do
    amount_credits =
      case System.get_env("WELCOME_CREDITS_AMOUNT") do
        nil ->
          Application.get_env(:sparkline, __MODULE__, [])
          |> Keyword.get(:amount_credits, @default_amount_credits)

        env_amount ->
          case Integer.parse(env_amount) do
            {amount, ""} when amount > 0 -> amount
            _ -> @default_amount_credits
          end
      end

    Decimal.new(amount_credits)
  end

  @doc """
  Returns whether welcome credits allocation is enabled.

  Priority:
  1. WELCOME_CREDITS_ENABLED environment variable (true/false)
  2. Application config enabled
  3. Default: true
  """
  @spec enabled?() :: boolean()
  def enabled? do
    case System.get_env("WELCOME_CREDITS_ENABLED") do
      nil ->
        Application.get_env(:sparkline, __MODULE__, [])
        |> Keyword.get(:enabled, @default_enabled)

      "false" ->
        false

      "true" ->
        true

      _ ->
        @default_enabled
    end
  end

  # Private helpers

  defp format_amount(decimal_credits) do
    # Credits are already in the correct unit (not cents)
    # Format with exactly 2 decimal places
    formatted_credits =
      decimal_credits
      |> Decimal.to_float()
      |> Float.round(2)
      |> :erlang.float_to_binary([{:decimals, 2}])

    "$#{formatted_credits}"
  end
end
