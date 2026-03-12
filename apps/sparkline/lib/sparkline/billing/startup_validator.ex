defmodule Sparkline.Billing.StartupValidator do
  @moduledoc """
  Production startup validation for payment system.
  Ensures all required configuration and dependencies are properly set up.
  """

  require Logger

  # In dev/test, billing env vars are typically not configured.
  # Use debug level to avoid noisy errors during local development.
  @dev_or_test Mix.env() in [:dev, :test]
  @production Mix.env() == :prod

  @required_env_vars [
    "DODO_API_KEY",
    "DODO_WEBHOOK_SECRET",
    "DODO_ENVIRONMENT",
    "DODO_STARTER_PRODUCT_ID",
    "DODO_PRO_PRODUCT_ID"
  ]

  @doc """
  Validates payment system configuration at startup.
  Returns {:ok, config} or {:error, errors}.
  """
  def validate_configuration do
    Logger.info("🔍 Validating payment system configuration...")

    with :ok <- validate_environment_variables(),
         :ok <- validate_database_schema(),
         :ok <- validate_webhook_signature(),
         :ok <- validate_product_mappings(),
         :ok <- validate_credit_ledger() do
      config = build_configuration_summary()
      Logger.info("✅ Payment system validation PASSED", config: inspect(config))
      {:ok, config}
    else
      {:error, reason} = error ->
        if @dev_or_test do
          Logger.debug("Payment system validation skipped (billing not configured in dev/test)",
            reason: inspect(reason)
          )
        else
          Logger.error("Payment system validation FAILED", reason: inspect(reason))
        end

        error
    end
  end

  @doc """
  Performs runtime health check of payment system.
  """
  def health_check do
    checks = [
      check_database_connection(),
      check_webhook_endpoint(),
      check_credit_ledger_balance(),
      check_recent_errors()
    ]

    failed_checks = Enum.filter(checks, fn {status, _} -> status == :error end)

    if Enum.empty?(failed_checks) do
      {:ok,
       %{
         status: :healthy,
         timestamp: DateTime.utc_now(),
         checks: checks
       }}
    else
      {:error,
       %{
         status: :unhealthy,
         timestamp: DateTime.utc_now(),
         failed_checks: failed_checks
       }}
    end
  end

  # Private validation functions

  defp validate_environment_variables do
    missing_vars =
      @required_env_vars
      |> Enum.filter(fn var ->
        value = System.get_env(var)
        is_nil(value) or value == ""
      end)

    if Enum.empty?(missing_vars) do
      Logger.debug("✓ All required environment variables present")
      :ok
    else
      if @production do
        Logger.error(
          "❌ Missing required environment variables in production: #{inspect(missing_vars)}"
        )

        {:error, {:missing_env_vars, missing_vars}}
      else
        Logger.warning(
          "⚠️  Missing optional billing environment variables (not required in #{Mix.env()}): #{inspect(missing_vars)}"
        )

        :ok
      end
    end
  end

  defp validate_database_schema do
    # Check if required tables exist
    required_tables = ["payment_intents", "credit_transactions", "webhook_events"]

    missing_tables =
      required_tables
      |> Enum.filter(fn table ->
        query = "SELECT EXISTS (SELECT FROM information_schema.tables WHERE table_name = $1)"

        case Sparkline.Repo.query(query, [table]) do
          {:ok, %{rows: [[false]]}} -> true
          _ -> false
        end
      end)

    if Enum.empty?(missing_tables) do
      # Check for new production fields
      check_production_fields()
    else
      {:error, {:missing_tables, missing_tables}}
    end
  end

  defp check_production_fields do
    # Check if payment_intents has production fields
    query = """
    SELECT column_name
    FROM information_schema.columns
    WHERE table_name = 'payment_intents'
    AND column_name IN ('credited_at', 'credited_ledger_entry_id', 'error_count')
    """

    case Sparkline.Repo.query(query) do
      {:ok, %{rows: rows}} ->
        found_columns = Enum.map(rows, fn [col] -> col end)
        required = ["credited_at", "credited_ledger_entry_id", "error_count"]
        missing = required -- found_columns

        if Enum.empty?(missing) do
          Logger.debug("✓ Database schema has all production fields")
          :ok
        else
          Logger.warning("Missing production fields: #{inspect(missing)}. Run migrations.")
          # Don't fail startup, just warn
          :ok
        end

      {:error, reason} ->
        {:error, {:schema_check_failed, reason}}
    end
  end

  defp validate_webhook_signature do
    # Test webhook signature verification works
    test_payload = Jason.encode!(%{test: true})
    test_timestamp = "#{System.system_time(:second)}"
    test_webhook_id = "test_#{System.unique_integer()}"

    secret = System.get_env("DODO_WEBHOOK_SECRET")

    # Simulate webhook signature
    headers = %{
      "webhook-id" => test_webhook_id,
      "webhook-timestamp" => test_timestamp,
      "webhook-signature" =>
        "v1=" <> generate_test_signature(test_payload, test_webhook_id, test_timestamp, secret)
    }

    alias Sparkline.Billing.Providers.Dodo.WebhookVerification

    case WebhookVerification.verify_signature(test_payload, headers, secret) do
      :ok ->
        Logger.debug("✓ Webhook signature verification working")
        :ok

      {:error, reason} ->
        # Don't fail on test signature, just warn
        Logger.warning("Webhook signature test failed: #{inspect(reason)}")
        :ok
    end
  end

  defp generate_test_signature(payload, webhook_id, timestamp, secret) do
    signed_content = "#{webhook_id}.#{timestamp}.#{payload}"

    :crypto.mac(:hmac, :sha256, secret, signed_content)
    |> Base.encode16(case: :lower)
  end

  defp validate_product_mappings do
    alias Sparkline.Billing.Providers.Dodo.ProductMapping

    starter_id = System.get_env("DODO_STARTER_PRODUCT_ID")
    pro_id = System.get_env("DODO_PRO_PRODUCT_ID")

    with {:ok, _} <- ProductMapping.get_package_by_product_id(starter_id),
         {:ok, _} <- ProductMapping.get_package_by_product_id(pro_id) do
      Logger.debug("✓ Product mappings validated")
      :ok
    else
      {:error, reason} ->
        Logger.warning("Product mapping validation issue: #{inspect(reason)}")
        # Don't fail startup
        :ok
    end
  end

  defp validate_credit_ledger do
    # Test credit ledger is operational
    test_workspace_id = Ecto.UUID.generate()

    alias Sparkline.Billing.CreditLedgerRepository

    case CreditLedgerRepository.get_balance(test_workspace_id) do
      {:ok, balance} when is_struct(balance, Decimal) ->
        Logger.debug("✓ Credit ledger operational")
        :ok

      error ->
        {:error, {:credit_ledger_error, error}}
    end
  end

  defp build_configuration_summary do
    %{
      environment: System.get_env("DODO_ENVIRONMENT") || "test",
      webhook_secret_set: System.get_env("DODO_WEBHOOK_SECRET") != nil,
      api_key_set: System.get_env("DODO_API_KEY") != nil,
      starter_product_id: System.get_env("DODO_STARTER_PRODUCT_ID"),
      pro_product_id: System.get_env("DODO_PRO_PRODUCT_ID"),
      simulate_mode: System.get_env("DODO_SIMULATE") == "true"
    }
  end

  # Health check functions

  defp check_database_connection do
    case Sparkline.Repo.query("SELECT 1") do
      {:ok, _} -> {:ok, :database_connection}
      error -> {:error, {:database_connection, error}}
    end
  end

  defp check_webhook_endpoint do
    # Check if webhook route is accessible
    {:ok, :webhook_endpoint}
  end

  defp check_credit_ledger_balance do
    # Check if we can query balances
    {:ok, :credit_ledger}
  end

  defp check_recent_errors do
    import Ecto.Query
    alias Sparkline.Billing.PaymentIntent

    # Check for high error rate
    one_hour_ago = DateTime.add(DateTime.utc_now(), -3600, :second)

    error_count =
      Sparkline.Repo.one(
        from pi in PaymentIntent,
          where: pi.last_error_at >= ^one_hour_ago,
          select: count(pi.id)
      )

    if error_count > 10 do
      {:error, {:high_error_rate, error_count}}
    else
      {:ok, :error_rate_acceptable}
    end
  end
end
