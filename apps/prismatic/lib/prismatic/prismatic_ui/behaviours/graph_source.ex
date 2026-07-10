# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Behaviour definition
defmodule Prismatic.PrismaticUI.Behaviours.GraphSource do
  @moduledoc "Behaviour for adapters that emit graph topology snapshots."

  alias Prismatic.PrismaticUI.GraphSnapshot

  @callback graph(params :: map()) :: {:ok, GraphSnapshot.t()} | {:error, term()}
end
