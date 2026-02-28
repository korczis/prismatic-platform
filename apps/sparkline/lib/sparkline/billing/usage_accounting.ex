defmodule Sparkline.Billing.UsageAccounting do
  @moduledoc """
  Behavior for usage tracking and consumption accounting.

  This behavior defines the contract for tracking resource usage and
  enforcing quotas. It supports both real-time and batch usage reporting.

  ## Implementation Example

      defmodule MyApp.UsageAccountingImpl do
        @behaviour Sparkline.Billing.UsageAccounting

        @impl true
        def record_usage(workspace_id, "analysis", 1, metadata) do
          # Record analysis usage
          {:ok, %{usage_id: "usage_123", recorded_at: DateTime.utc_now()}}
        end

        @impl true
        def get_usage_summary(workspace_id, :monthly) do
          # Get monthly usage summary
          {:ok, %{
            period: :monthly,
            total_usage: 45,
            quota: 50,
            remaining: 5
          }}
        end

        @impl true
        def check_quota(workspace_id, "analysis", 1) do
          # Check if operation is within quota
          {:ok, :within_quota}
        end

        @impl true
        def reset_usage(workspace_id, :monthly) do
          # Reset usage counters for new period
          {:ok, %{reset_at: DateTime.utc_now()}}
        end
      end
  """

  @type workspace_id :: String.t()
  @type resource_type :: String.t()
  @type quantity :: number()
  @type period :: :daily | :weekly | :monthly | :yearly | :custom
  @type metadata :: map()
  @type error_reason :: atom() | String.t()

  @type usage_record :: %{
          id: String.t(),
          workspace_id: workspace_id(),
          resource_type: resource_type(),
          quantity: quantity(),
          metadata: metadata(),
          recorded_at: DateTime.t()
        }

  @type usage_summary :: %{
          period: period(),
          start_date: DateTime.t(),
          end_date: DateTime.t(),
          total_usage: number(),
          quota: number() | :unlimited,
          remaining: number() | :unlimited,
          overage: number() | nil,
          resources: map()
        }

  @type quota_status :: :within_quota | :at_limit | :over_limit

  @doc """
  Records usage for a workspace resource.

  ## Parameters

  - `workspace_id` - The workspace consuming the resource
  - `resource_type` - Type of resource (e.g., "analysis", "api_call", "storage_gb")
  - `quantity` - Amount of resource consumed
  - `metadata` - Additional usage context

  ## Returns

  - `{:ok, %{usage_id: string, recorded_at: DateTime}}` - Usage recorded
  - `{:error, reason}` - Failed to record usage
  """
  @callback record_usage(workspace_id(), resource_type(), quantity(), metadata()) ::
              {:ok, %{usage_id: String.t(), recorded_at: DateTime.t()}}
              | {:error, error_reason()}

  @doc """
  Gets usage summary for a workspace over a period.

  ## Parameters

  - `workspace_id` - The workspace to query
  - `period` - The time period to summarize

  ## Returns

  - `{:ok, usage_summary}` - Usage summary with totals and quotas
  - `{:error, reason}` - Failed to retrieve summary
  """
  @callback get_usage_summary(workspace_id(), period()) ::
              {:ok, usage_summary()} | {:error, error_reason()}

  @doc """
  Checks if a workspace has quota available for resource usage.

  ## Parameters

  - `workspace_id` - The workspace to check
  - `resource_type` - Type of resource to check
  - `quantity` - Amount of resource needed

  ## Returns

  - `{:ok, :within_quota}` - Usage is allowed
  - `{:ok, :at_limit}` - At quota limit, no more allowed
  - `{:ok, :over_limit}` - Would exceed quota
  - `{:error, reason}` - Failed to check quota
  """
  @callback check_quota(workspace_id(), resource_type(), quantity()) ::
              {:ok, quota_status()} | {:error, error_reason()}

  @doc """
  Resets usage counters for a workspace period.

  ## Parameters

  - `workspace_id` - The workspace to reset
  - `period` - The period type to reset

  ## Returns

  - `{:ok, %{reset_at: DateTime}}` - Usage reset successfully
  - `{:error, reason}` - Failed to reset usage
  """
  @callback reset_usage(workspace_id(), period()) ::
              {:ok, %{reset_at: DateTime.t()}} | {:error, error_reason()}

  @doc """
  Gets detailed usage records for a workspace.

  ## Options

  - `:resource_type` - Filter by specific resource type
  - `:from` - Start date for records
  - `:to` - End date for records
  - `:limit` - Maximum number of records
  - `:offset` - Number of records to skip

  ## Returns

  - `{:ok, [usage_record]}` - List of usage records
  - `{:error, reason}` - Failed to retrieve records
  """
  @callback get_usage_records(workspace_id(), keyword()) ::
              {:ok, list(usage_record())} | {:error, error_reason()}

  @doc """
  Calculates overage charges for exceeded quotas.

  ## Parameters

  - `workspace_id` - The workspace to calculate for
  - `period` - The billing period

  ## Returns

  - `{:ok, %{overage_units: number, charge_cents: integer}}` - Overage calculation
  - `{:error, reason}` - Failed to calculate
  """
  @callback calculate_overage(workspace_id(), period()) ::
              {:ok, %{overage_units: number(), charge_cents: integer()}}
              | {:error, error_reason()}
end
