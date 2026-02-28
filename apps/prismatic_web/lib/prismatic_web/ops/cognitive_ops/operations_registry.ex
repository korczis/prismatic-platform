defmodule PrismaticWeb.Ops.CognitiveOps.OperationsRegistry do
  @moduledoc """
  Centralized registry for all Cognitive AI/ML Operations.

  Provides unified access to all 28 advanced AI/ML operations across 4 domains:
  - Multi-Model AI Orchestration (7 operations)
  - Advanced Machine Learning Pipelines (7 operations)
  - Neural Network Operations (7 operations)
  - Cognitive Intelligence Analysis (7 operations)

  Each operation includes:
  - 8-15 configurable parameters with validation
  - Multi-stage execution with progress monitoring
  - Authorization framework integration
  - Comprehensive audit trails
  - Resource utilization tracking
  """

  alias PrismaticWeb.Ops.CognitiveOps.Operations.CognitiveAnalysis
  alias PrismaticWeb.Ops.CognitiveOps.Operations.MLPipelines
  alias PrismaticWeb.Ops.CognitiveOps.Operations.MultiModelOrchestration
  alias PrismaticWeb.Ops.CognitiveOps.Operations.NeuralNetworks

  @doc """
  Get all Cognitive Operations across all categories.
  """
  @spec list_all_operations() :: list()
  def list_all_operations do
    %{
      multi_model_orchestration: MultiModelOrchestration.list_operations(),
      ml_pipelines: MLPipelines.list_operations(),
      neural_networks: NeuralNetworks.list_operations(),
      cognitive_analysis: CognitiveAnalysis.list_operations()
    }
  end

  @doc """
  Get operations by category.
  """
  def list_operations_by_category(:multi_model_orchestration), do: MultiModelOrchestration.list_operations()
  def list_operations_by_category(:ml_pipelines), do: MLPipelines.list_operations()
  def list_operations_by_category(:neural_networks), do: NeuralNetworks.list_operations()
  def list_operations_by_category(:cognitive_analysis), do: CognitiveAnalysis.list_operations()

  @doc """
  Get operation by ID (searches across all categories).
  """
  @spec get_operation(term()) :: {:ok, term()} | {:error, term()}
  def get_operation(operation_id) do
    categories = [:multi_model_orchestration, :ml_pipelines, :neural_networks, :cognitive_analysis]

    Enum.find_value(categories, fn category ->
      category
      |> list_operations_by_category()
      |> Enum.find(&(&1.id == operation_id))
    end)
  end

  @doc """
  Execute operation by ID.
  """
  @spec execute_operation(term(), term(), term()) :: term()
  def execute_operation(operation_id, executor_id, parameters) do
    cond do
      String.starts_with?(operation_id, "MMO_") ->
        MultiModelOrchestration.execute_operation(operation_id, executor_id, parameters)

      String.starts_with?(operation_id, "MLP_") ->
        MLPipelines.execute_operation(operation_id, executor_id, parameters)

      String.starts_with?(operation_id, "NNO_") ->
        NeuralNetworks.execute_operation(operation_id, executor_id, parameters)

      String.starts_with?(operation_id, "COG_") ->
        CognitiveAnalysis.execute_operation(operation_id, executor_id, parameters)

      true ->
        {:error, "Unknown operation category for ID: #{operation_id}"}
    end
  end

  @doc """
  Get operation statistics.
  """
  @spec get_statistics() :: {:ok, term()} | {:error, term()}
  def get_statistics do
    all_ops = list_all_operations()

    %{
      total_operations: count_total_operations(all_ops),
      by_category: %{
        multi_model_orchestration: length(all_ops.multi_model_orchestration),
        ml_pipelines: length(all_ops.ml_pipelines),
        neural_networks: length(all_ops.neural_networks),
        cognitive_analysis: length(all_ops.cognitive_analysis)
      },
      by_authorization_level: count_by_authorization_level(all_ops),
      by_risk_level: count_by_risk_level(all_ops),
      estimated_compute_hours: calculate_total_compute_hours(all_ops)
    }
  end

  @doc """
  Search operations by criteria.
  """
  @spec search_operations(term(), term()) :: term()
  def search_operations(query, filters \\ %{}) do
    all_ops = flatten_operations(list_all_operations())

    all_ops
    |> filter_by_query(query)
    |> filter_by_criteria(filters)
    |> Enum.sort_by(& &1.name)
  end

  @doc """
  Get operations requiring specific compute resources.
  """
  @spec get_operations_by_compute_requirements(term()) :: {:ok, term()} | {:error, term()}
  def get_operations_by_compute_requirements(requirements) do
    list_all_operations()
    |> flatten_operations()
    |> Enum.filter(&matches_compute_requirements?(&1, requirements))
  end

  # Private helper functions

  defp count_total_operations(all_ops) do
    all_ops
    |> Map.values()
    |> Enum.map(&length/1)
    |> Enum.sum()
  end

  defp count_by_authorization_level(all_ops) do
    all_ops
    |> flatten_operations()
    |> Enum.group_by(& &1.authorization_level)
    |> Map.new(fn {level, ops} -> {level, length(ops)} end)
  end

  defp count_by_risk_level(all_ops) do
    all_ops
    |> flatten_operations()
    |> Enum.group_by(& &1.risk_assessment)
    |> Map.new(fn {level, ops} -> {level, length(ops)} end)
  end

  defp calculate_total_compute_hours(all_ops) do
    all_ops
    |> flatten_operations()
    |> Enum.map(& &1.estimated_duration_minutes)
    |> Enum.sum()
    |> Kernel./(60.0)
    |> Float.round(2)
  end

  defp flatten_operations(all_ops) do
    all_ops
    |> Map.values()
    |> List.flatten()
  end

  defp filter_by_query(operations, ""), do: operations

  defp filter_by_query(operations, query) do
    query_lower = String.downcase(query)

    Enum.filter(operations, fn op ->
      String.contains?(String.downcase(op.name), query_lower) ||
        String.contains?(String.downcase(op.description), query_lower)
    end)
  end

  defp filter_by_criteria(operations, filters) do
    Enum.reduce(filters, operations, fn {key, value}, ops ->
      case key do
        :category -> Enum.filter(ops, &(&1.category == value))
        :authorization_level -> Enum.filter(ops, &(&1.authorization_level == value))
        :risk_level -> Enum.filter(ops, &(&1.risk_assessment == value))
        :max_duration -> Enum.filter(ops, &(&1.estimated_duration_minutes <= value))
        _ -> ops
      end
    end)
  end

  defp matches_compute_requirements?(operation, requirements) do
    Enum.all?(requirements, fn {key, value} ->
      case key do
        :min_gpu_memory -> Map.get(operation, :gpu_memory_required, 0) >= value
        :min_cpu_cores -> Map.get(operation, :cpu_cores_required, 1) >= value
        :distributed -> Map.get(operation, :supports_distributed, false) == value
        _ -> true
      end
    end)
  end
end
