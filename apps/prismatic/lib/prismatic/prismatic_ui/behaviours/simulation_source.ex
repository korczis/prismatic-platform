# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Behaviour definition
defmodule Prismatic.PrismaticUI.Behaviours.SimulationSource do
  @moduledoc "Behaviour for adapters that expose simulation scenarios + runs."

  @callback scenarios(params :: map()) :: {:ok, map()} | {:error, term()}
  @callback run(params :: map()) :: {:ok, map()} | {:error, term()}
end
