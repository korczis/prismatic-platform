defmodule Prismatic.Kernel.Blackboard do
  @moduledoc """
  Minimal stub for Prismatic.Kernel.Blackboard.
  Replace with actual implementation as needed.
  """

  @blackboard :prismatic_kernel_blackboard

  def get(key, field) do
    ensure_table()

    case :ets.lookup(@blackboard, {key, field}) do
      [{{^key, ^field}, value}] -> value
      _ -> nil
    end
  end

  def put(key, field, value) do
    ensure_table()
    :ets.insert(@blackboard, {{key, field}, value})
    :ok
  end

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
