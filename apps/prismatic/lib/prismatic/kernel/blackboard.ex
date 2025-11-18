defmodule Prismatic.Kernel.Blackboard do
  @moduledoc """
  Minimal stub for Prismatic.Kernel.Blackboard.
  Replace with actual implementation as needed.
  """

  @blackboard :prismatic_kernel_blackboard

  @spec get(term(), term()) :: term()
  def get(key, field) do
    ensure_table()

    case :ets.lookup(@blackboard, {key, field}) do
      [{{^key, ^field}, value}] -> value
      _ -> nil
    end
  end

  @spec put(term(), term(), term()) :: term()
  def put(key, field, value) do
    ensure_table()
    :ets.insert(@blackboard, {{key, field}, value})
    :ok
  end

  @spec delete(term(), term()) :: term()
  def delete(key, field) do
    ensure_table()
    :ets.delete(@blackboard, {key, field})
    :ok
  end

  defp ensure_table do
    unless :ets.whereis(@blackboard) != :undefined do
      :ets.new(@blackboard, [:named_table, :public, :set])
    end
  end
end
