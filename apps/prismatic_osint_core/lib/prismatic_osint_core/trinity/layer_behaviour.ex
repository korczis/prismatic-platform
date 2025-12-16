defmodule PrismaticOsintCore.Trinity.LayerBehaviour do
  @moduledoc """
  Behaviour for Trinity Gate layers.

  Each layer (Kuzu, Prolog, Lean) must implement this behaviour
  to participate in hypothesis evaluation.
  """

  alias PrismaticOsintCore.Hypothesis

  @doc """
  Returns the layer name.
  """
  @callback name() :: atom()

  @doc """
  Evaluate a hypothesis with given context.
  """
  @callback evaluate_hypothesis(Hypothesis.t(), map()) :: map()
end
