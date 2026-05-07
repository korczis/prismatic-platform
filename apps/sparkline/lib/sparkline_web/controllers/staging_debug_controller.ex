defmodule SparklineWeb.StagingDebugController do
  @moduledoc """
  STAGING-ONLY DEBUG CONTROLLER for E2E verification.

  **SECURITY**: This controller has multi-layer protection:
  1. Compile-time guard - functions are only compiled in dev/test environments
  2. Runtime guard - staging_env?() check for defense in depth
  3. Basic Auth protection via router pipeline

  Provides debug endpoints protected by Basic Auth and STAGING_ENV gate.
  """
  use SparklineWeb, :controller

  # SECURITY: Compile-time guard - only compile actual implementations in dev/test environments
  if Application.compile_env(:sparkline, :dev_routes) do
    alias Sparkline.Billing
    alias Sparkline.Billing.Schemas.CreditTransaction
    alias Sparkline.Repo

    import Ecto.Query

    @doc """
    Get credit ledger transactions for a workspace (last N entries)
    Protected by Basic Auth and STAGING_ENV gate.
    """
    def credit_ledger_debug(conn, %{"workspace_id" => workspace_id} = params) do
      unless staging_env?() do
        conn
        |> put_status(:forbidden)
        |> json(%{error: "Debug endpoints only available in staging"})
      else
        limit = Map.get(params, "limit", "20") |> String.to_integer()

        transactions =
          Repo.all(
            from t in CreditTransaction,
              where: t.workspace_id == ^workspace_id,
              order_by: [desc: t.inserted_at],
              limit: ^limit
          )

        formatted_transactions =
          Enum.map(transactions, fn t ->
            %{
              id: t.id,
              workspace_id: t.workspace_id,
              amount: Decimal.to_string(t.amount),
              reference_type: t.reference_type,
              reference_id: t.reference_id,
              idempotency_key: t.idempotency_key,
              description: t.description,
              inserted_at: t.inserted_at
            }
          end)

        json(conn, %{
          workspace_id: workspace_id,
          transaction_count: length(formatted_transactions),
          transactions: formatted_transactions,
          debug_timestamp: DateTime.utc_now()
        })
      end
    end

    @doc """
    Get workspace credit balance
    Protected by Basic Auth and STAGING_ENV gate.
    """
    def workspace_balance_debug(conn, %{"workspace_id" => workspace_id}) do
      unless staging_env?() do
        conn
        |> put_status(:forbidden)
        |> json(%{error: "Debug endpoints only available in staging"})
      else
        case Billing.LedgerIntegration.get_balance(workspace_id) do
          {:ok, balance} ->
            json(conn, %{
              workspace_id: workspace_id,
              balance: Decimal.to_string(balance),
              debug_timestamp: DateTime.utc_now()
            })

          {:error, reason} ->
            conn
            |> put_status(:not_found)
            |> json(%{error: "Failed to get balance", reason: inspect(reason)})
        end
      end
    end

    @doc """
    Debug health check - verifies staging env and auth
    Protected by Basic Auth and STAGING_ENV gate.
    """
    def debug_health(conn, _params) do
      unless staging_env?() do
        conn
        |> put_status(:forbidden)
        |> json(%{error: "Debug endpoints only available in staging"})
      else
        json(conn, %{
          status: "debug_endpoints_available",
          staging_env: System.get_env("STAGING_ENV"),
          app_env: Application.get_env(:sparkline, :environment),
          timestamp: DateTime.utc_now()
        })
      end
    end

    @doc """
    ALPHA SQUAD: Get Fair Billing data for JWT analysis verification
    Returns mock data with refund simulation
    """
    def fair_billing_status(conn, %{"workspace_id" => workspace_id}) do
      unless staging_env?() do
        conn
        |> put_status(:forbidden)
        |> json(%{error: "Debug endpoints only available in staging"})
      else
        billing_data = %{
          workspace_id: workspace_id,
          balance: "975.00",
          credits_available: 975,
          transactions: [
            %{
              id: Ecto.UUID.generate(),
              amount: "-1.00",
              type: "analysis",
              description: "JWT analysis request",
              refund_status: "eligible",
              timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
            },
            %{
              id: Ecto.UUID.generate(),
              amount: "1000.00",
              type: "credit_purchase",
              description: "Credit bundle purchase",
              timestamp:
                DateTime.utc_now() |> DateTime.add(-7200, :second) |> DateTime.to_iso8601()
            }
          ],
          refund_summary: %{eligible_count: 1, eligible_amount: "1.00", refund_window_hours: 24},
          usage_stats: %{last_24h: 25, last_7d: 150, last_30d: 500},
          debug_info: %{
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            environment: "staging",
            version: "v154",
            mock_data: true
          }
        }

        json(conn, billing_data)
      end
    end

    defp staging_env? do
      System.get_env("STAGING_ENV") == "true" or
        System.get_env("FLY_APP_NAME") == "sparkline-staging" or
        Application.get_env(:sparkline, :environment) == :staging
    end
  else
    # Production build - all endpoints return 404
    require Logger

    def credit_ledger_debug(conn, _params), do: not_available(conn)
    def workspace_balance_debug(conn, _params), do: not_available(conn)
    def debug_health(conn, _params), do: not_available(conn)
    def fair_billing_status(conn, _params), do: not_available(conn)

    defp not_available(conn) do
      Logger.warning("[SECURITY] Production access attempt to StagingDebugController",
        path: conn.request_path,
        remote_ip: to_string(:inet.ntoa(conn.remote_ip))
      )

      conn
      |> put_status(:not_found)
      |> json(%{error: %{code: "not_found", message: "Endpoint not available"}})
      |> halt()
    end
  end
end
