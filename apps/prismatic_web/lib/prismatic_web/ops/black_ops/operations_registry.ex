defmodule PrismaticWeb.Ops.BlackOps.OperationsRegistry do
  @moduledoc """
  Centralized registry for all Black Operations.

  Provides unified access to all 28 professional-grade Black Ops operations across 4 domains:
  - Psychological Warfare (7 operations)
  - Digital Infiltration (7 operations)
  - Deception & Misdirection (7 operations)
  - Advanced OSINT & Surveillance (7 operations)

  Each operation includes:
  - 10-15 configurable parameters with validation
  - Multi-stage execution with progress monitoring
  - Authorization framework integration
  - Comprehensive audit trails
  - Legal compliance checking
  """

  alias PrismaticWeb.Ops.BlackOps.Operations.AdvancedOSINTSurveillance
  alias PrismaticWeb.Ops.BlackOps.Operations.DeceptionMisdirection
  alias PrismaticWeb.Ops.BlackOps.Operations.DigitalInfiltration
  alias PrismaticWeb.Ops.BlackOps.Operations.PsychologicalWarfare

  @doc """
  Get all Black Operations across all categories.
  """
  @spec list_all_operations() :: list()
  def list_all_operations do
    %{
      psychological_warfare: PsychologicalWarfare.list_operations(),
      digital_infiltration: DigitalInfiltration.list_operations(),
      deception_misdirection: DeceptionMisdirection.list_operations(),
      advanced_osint_surveillance: AdvancedOSINTSurveillance.list_operations()
    }
  end

  @doc """
  Get operations by category.
  """
  def list_operations_by_category(:psychological_warfare), do: PsychologicalWarfare.list_operations()
  def list_operations_by_category(:digital_infiltration), do: DigitalInfiltration.list_operations()
  def list_operations_by_category(:deception_misdirection), do: DeceptionMisdirection.list_operations()
  def list_operations_by_category(:advanced_osint_surveillance), do: AdvancedOSINTSurveillance.list_operations()

  @doc """
  Get operation by ID (searches across all categories).
  """
  @spec get_operation(term()) :: {:ok, term()} | {:error, term()}
  def get_operation(operation_id) do
    categories = [:psychological_warfare, :digital_infiltration, :deception_misdirection, :advanced_osint_surveillance]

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
      String.starts_with?(operation_id, "PSYOP_") ->
        PsychologicalWarfare.execute_operation(operation_id, executor_id, parameters)

      String.starts_with?(operation_id, "INFIL_") ->
        DigitalInfiltration.execute_operation(operation_id, executor_id, parameters)

      String.starts_with?(operation_id, "DECEPT_") ->
        DeceptionMisdirection.execute_operation(operation_id, executor_id, parameters)

      String.starts_with?(operation_id, "OSINT_") ->
        AdvancedOSINTSurveillance.execute_operation(operation_id, executor_id, parameters)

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

    # Helper to safely get length (handles error tuples)
    safe_length = fn
      list when is_list(list) -> length(list)
      _ -> 0
    end

    %{
      total_operations: count_total_operations(all_ops),
      by_category: %{
        psychological_warfare: safe_length.(all_ops.psychological_warfare),
        digital_infiltration: safe_length.(all_ops.digital_infiltration),
        deception_misdirection: safe_length.(all_ops.deception_misdirection),
        advanced_osint_surveillance: safe_length.(all_ops.advanced_osint_surveillance)
      },
      by_authorization_level: count_by_authorization_level(all_ops),
      by_risk_level: count_by_risk_level(all_ops)
    }
  end

  @doc """
  Search operations by criteria.
  """
  @spec search_operations(term()) :: term()
  def search_operations(criteria) do
    all_operations_list =
      list_all_operations()
      |> Map.values()
      |> List.flatten()

    Enum.filter(all_operations_list, fn op ->
      matches_criteria?(op, criteria)
    end)
  end

  # Private helper functions

  defp count_total_operations(all_ops) do
    all_ops
    |> Map.values()
    |> Enum.map(&length/1)
    |> Enum.sum()
  end

  defp count_by_authorization_level(all_ops) do
    all_operations_list =
      all_ops
      |> Map.values()
      |> List.flatten()

    all_operations_list
    |> Enum.group_by(& &1.authorization_level)
    |> Map.new(fn {level, ops} -> {level, length(ops)} end)
  end

  defp count_by_risk_level(all_ops) do
    all_operations_list =
      all_ops
      |> Map.values()
      |> List.flatten()

    all_operations_list
    |> Enum.group_by(& &1.risk_assessment)
    |> Map.new(fn {level, ops} -> {level, length(ops)} end)
  end

  defp matches_criteria?(operation, criteria) do
    Enum.all?(criteria, fn {key, value} ->
      case key do
        :category -> operation.category == value
        :authorization_level -> operation.authorization_level == value
        :risk_assessment -> operation.risk_assessment == value
        :name_contains -> String.contains?(String.downcase(operation.name), String.downcase(value))
        :description_contains -> String.contains?(String.downcase(operation.description), String.downcase(value))
        _ -> true
      end
    end)
  end
end
