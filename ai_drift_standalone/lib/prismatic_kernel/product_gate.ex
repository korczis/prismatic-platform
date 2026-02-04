defmodule PrismaticKernel.ProductGate do
  @moduledoc """
  Standalone stub for ProductGate to satisfy AI Drift dependencies.
  In standalone mode, everything is enabled.
  """

  @doc "Always returns true in standalone mode - all applications start"
  def should_start?(_app), do: true

  @doc "Returns 'standalone' as the mode description"
  def mode_description, do: "standalone"

  @doc "Always returns true in standalone mode"
  def standalone_mode?, do: true
end