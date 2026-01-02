defmodule PrismaticIrPvm.Workflows do
  @moduledoc """
  High-level context for workflow management with integrated caching.

  Provides a clean API for LiveView components with automatic cache management,
  invalidation strategies, and performance optimization.

  ## Architecture

  This module acts as a facade over the store layer, adding:
  - ETS-based caching for frequently-accessed data
  - Automatic cache invalidation on mutations
  - Multi-tenant isolation
  - Performance monitoring hooks

  ## Caching Strategy

  - **List queries**: Cached for 5 minutes, invalidated on create/update/delete
  - **Detail queries**: Cached for 5 minutes, invalidated on update
  - **Statistics**: Cached for 1 minute (frequent updates expected)
  - **Search**: Not cached (results vary too much)

  ## Examples

      # List workflows with caching
      workflows = Workflows.list_workflows(tenant_id, page: 1)

      # Get workflow (cached)
      workflow = Workflows.get_workflow(tenant_id, "case-123")

      # Create workflow (invalidates cache)
      {:ok, workflow} = Workflows.create_workflow(attrs)

      # Update workflow (invalidates specific cache entry)
      {:ok, updated} = Workflows.update_workflow(workflow, attrs)
  """

  alias PrismaticIrPvm.{Cache, Stores.CaseStore, Stores.ExecutionStore}
  alias PrismaticIrPvm.Schemas.IRCase

  @cache_ttl_list :timer.minutes(5)
  @cache_ttl_detail :timer.minutes(5)
  @cache_ttl_stats :timer.minutes(1)

  # Workflow queries

  @doc """
  Lists workflows with pagination and caching.

  Results are cached for 5 minutes and automatically invalidated on mutations.

  ## Options
    * `:page` - Page number (default: 1)
    * `:per_page` - Items per page (default: 20)
    * `:search` - Search term
    * `:status` - Filter by status

  ## Examples

      iex> Workflows.list_workflows("tenant-123", page: 1, per_page: 20)
      %{cases: [...], total: 100, page: 1, per_page: 20, total_pages: 5}
  """
  @spec list_workflows(Ecto.UUID.t(), keyword()) :: map()
  def list_workflows(tenant_id, opts \\ []) do
    cache_key = {:workflows_list, tenant_id, opts}

    Cache.fetch(:workflow, cache_key, fn ->
      CaseStore.list_cases_paginated(tenant_id, opts)
    end, @cache_ttl_list)
  end

  @doc """
  Gets a workflow by case_id with caching.

  Returns the workflow with full associations for detail view.

  ## Examples

      Workflows.get_workflow("tenant-123", "case-456")
      # => %IRCase{id: "case-456", ...}

      Workflows.get_workflow("tenant-123", "nonexistent")
      # => nil
  """
  @spec get_workflow(Ecto.UUID.t(), String.t()) :: IRCase.t() | nil
  @doc """
  Gets workflow given tenant id and given case id.

    iex> PrismaticIrPvm.Workflows.get_workflow("id_1", "id_1")
    {:ok, result}

    iex> PrismaticIrPvm.Workflows.get_workflow("id_2", "id_2")
    {:ok, result}

    iex> PrismaticIrPvm.Workflows.get_workflow("id_3", "id_3")
    {:ok, result}
  """
  def get_workflow(tenant_id, case_id) do
    cache_key = {:workflow_detail, tenant_id, case_id}

    Cache.fetch(:workflow, cache_key, fn ->
      CaseStore.get_case_detailed(tenant_id, case_id)
    end, @cache_ttl_detail)
  end

  @doc """
  Searches workflows (not cached due to variable results).

  ## Examples

      iex> Workflows.search_workflows("tenant-123", "analysis")
      [%IRCase{}, ...]
  """
  @spec search_workflows(Ecto.UUID.t(), String.t()) :: [IRCase.t()]
  def search_workflows(tenant_id, search_term) do
    CaseStore.search_cases(tenant_id, search_term)
  end

  @doc """
  Gets workflow statistics with short-lived caching.

  Statistics are cached for 1 minute to balance freshness and performance.

  ## Examples

      iex> Workflows.get_statistics("tenant-123")
      %{
        total: 100,
        by_status: %{"active" => 75, "draft" => 20},
        recent_count: 15
      }
  """
  @spec get_statistics(Ecto.UUID.t()) :: map()
  def get_statistics(tenant_id) do
    cache_key = {:workflow_stats, tenant_id}

    Cache.fetch(:workflow, cache_key, fn ->
      CaseStore.get_statistics(tenant_id)
    end, @cache_ttl_stats)
  end

  # Workflow mutations

  @doc """
  Creates a workflow and invalidates cache.

  ## Examples

      iex> Workflows.create_workflow(%{case_id: "new-workflow", ...})
      {:ok, %IRCase{}}
  """
  @spec create_workflow(map()) :: {:ok, IRCase.t()} | {:error, Ecto.Changeset.t()}
  def create_workflow(attrs) do
    with {:ok, workflow} <- CaseStore.create_case(attrs) do
      invalidate_workflow_cache(workflow.tenant_id)
      {:ok, workflow}
    end
  end

  @doc """
  Updates a workflow and invalidates cache.

  ## Examples

      iex> Workflows.update_workflow(workflow, %{description: "Updated"})
      {:ok, %IRCase{}}
  """
  @spec update_workflow(IRCase.t(), map()) :: {:ok, IRCase.t()} | {:error, Ecto.Changeset.t()}
  def update_workflow(%IRCase{} = workflow, attrs) do
    with {:ok, updated} <- CaseStore.update_case(workflow, attrs) do
      invalidate_workflow_cache(updated.tenant_id, updated.case_id)
      {:ok, updated}
    end
  end

  @doc """
  Deletes a workflow and invalidates cache.

  ## Examples

      iex> Workflows.delete_workflow(workflow)
      {:ok, %IRCase{}}
  """
  @spec delete_workflow(IRCase.t()) :: {:ok, IRCase.t()} | {:error, Ecto.Changeset.t()}
  def delete_workflow(%IRCase{} = workflow) do
    with {:ok, deleted} <- CaseStore.delete_case(workflow) do
      invalidate_workflow_cache(deleted.tenant_id, deleted.case_id)
      {:ok, deleted}
    end
  end

  # Execution queries

  @doc """
  Lists executions with pagination and caching.

  ## Options
    * `:page` - Page number (default: 1)
    * `:per_page` - Items per page (default: 20)
    * `:status` - Filter by status

  ## Examples

      iex> Workflows.list_executions("tenant-123", page: 1, status: "running")
      %{executions: [...], total: 50, page: 1}
  """
  @spec list_executions(Ecto.UUID.t(), keyword()) :: map()
  def list_executions(tenant_id, opts \\ []) do
    cache_key = {:executions_list, tenant_id, opts}

    Cache.fetch(:execution, cache_key, fn ->
      ExecutionStore.list_executions_live(tenant_id, opts)
    end, @cache_ttl_list)
  end

  @doc """
  Gets active executions for real-time monitoring (not cached).

  Active executions change frequently, so we always fetch from database.

  ## Examples

      iex> Workflows.list_active_executions("tenant-123")
      [%Execution{status: "running"}, ...]
  """
  @spec list_active_executions(Ecto.UUID.t()) :: [PrismaticIrPvm.Schemas.Execution.t()]
  def list_active_executions(tenant_id) do
    ExecutionStore.list_active_executions(tenant_id)
  end

  @doc """
  Gets execution details with caching.

  ## Examples

      iex> Workflows.get_execution("execution-uuid")
      %Execution{...}
  """
  @spec get_execution(Ecto.UUID.t()) ::
          PrismaticIrPvm.Schemas.Execution.t() | nil
  def get_execution(execution_id) do
    cache_key = {:execution_detail, execution_id}

    Cache.fetch(:execution, cache_key, fn ->
      ExecutionStore.get_execution_detailed(execution_id)
    end, @cache_ttl_detail)
  end

  @doc """
  Gets recent executions for a case with caching.

  ## Examples

      iex> Workflows.list_recent_executions("case-123", "tenant-456")
      [%Execution{}, ...]
  """
  @spec list_recent_executions(String.t(), Ecto.UUID.t(), keyword()) :: [
          PrismaticIrPvm.Schemas.Execution.t()
        ]
  def list_recent_executions(case_id, tenant_id, opts \\ []) do
    cache_key = {:executions_recent, tenant_id, case_id, opts}

    Cache.fetch(:execution, cache_key, fn ->
      ExecutionStore.list_recent_for_case(case_id, tenant_id, opts)
    end, @cache_ttl_list)
  end

  @doc """
  Gets execution statistics with caching.

  ## Examples

      iex> Workflows.get_execution_statistics("tenant-123")
      %{total: 100, completed: 85, failed: 10, running: 5}
  """
  @spec get_execution_statistics(Ecto.UUID.t()) :: map()
  def get_execution_statistics(tenant_id) do
    cache_key = {:execution_stats, tenant_id}

    Cache.fetch(:execution, cache_key, fn ->
      ExecutionStore.get_execution_stats(tenant_id)
    end, @cache_ttl_stats)
  end

  # Cache invalidation helpers

  @doc """
  Invalidates all workflow cache entries for a tenant.

  Used after create/delete operations.
  """
  @spec invalidate_workflow_cache(Ecto.UUID.t()) :: :ok
  @doc """
  Executes invalidate workflow cache.

    iex> PrismaticIrPvm.Workflows.invalidate_workflow_cache("id_1")
    result

    iex> PrismaticIrPvm.Workflows.invalidate_workflow_cache("id_2")
    result

    iex> PrismaticIrPvm.Workflows.invalidate_workflow_cache("id_3")
    result
  """
  def invalidate_workflow_cache(tenant_id) do
    Cache.invalidate_pattern({:workflows_list, tenant_id, :_})
    Cache.invalidate_pattern({:workflow_stats, tenant_id})
    :ok
  end

  @doc """
  Invalidates specific workflow cache entry.

  Used after update operations to clear both detail and list caches.
  """
  @spec invalidate_workflow_cache(Ecto.UUID.t(), String.t()) :: :ok
  def invalidate_workflow_cache(tenant_id, case_id) do
    Cache.delete(:workflow, {:workflow_detail, tenant_id, case_id})
    invalidate_workflow_cache(tenant_id)
  end

  @doc """
  Invalidates all execution cache entries for a tenant.
  """
  @spec invalidate_execution_cache_for_tenant(Ecto.UUID.t()) :: :ok
  @doc """
  Executes invalidate execution cache for tenant.

    iex> PrismaticIrPvm.Workflows.invalidate_execution_cache_for_tenant("id_1")
    result

    iex> PrismaticIrPvm.Workflows.invalidate_execution_cache_for_tenant("id_2")
    result

    iex> PrismaticIrPvm.Workflows.invalidate_execution_cache_for_tenant("id_3")
    result
  """
  def invalidate_execution_cache_for_tenant(tenant_id) do
    Cache.invalidate_pattern({:executions_list, tenant_id, :_})
    Cache.invalidate_pattern({:executions_recent, tenant_id, :_, :_})
    Cache.invalidate_pattern({:execution_stats, tenant_id})
    :ok
  end

  @doc """
  Invalidates specific execution cache entry by execution ID.
  """
  @spec invalidate_execution_cache_for_execution(Ecto.UUID.t()) :: :ok
  @doc """
  Executes invalidate execution cache for execution.

    iex> PrismaticIrPvm.Workflows.invalidate_execution_cache_for_execution("id_1")
    result

    iex> PrismaticIrPvm.Workflows.invalidate_execution_cache_for_execution("id_2")
    result

    iex> PrismaticIrPvm.Workflows.invalidate_execution_cache_for_execution("id_3")
    result
  """
  def invalidate_execution_cache_for_execution(execution_id) do
    Cache.delete(:execution, {:execution_detail, execution_id})
    :ok
  end
end
