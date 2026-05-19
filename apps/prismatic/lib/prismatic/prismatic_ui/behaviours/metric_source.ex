# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Behaviour definition
defmodule Prismatic.PrismaticUI.Behaviours.MetricSource do
  @moduledoc "Behaviour for adapters that emit metric snapshots."

  alias Prismatic.PrismaticUI.MetricSnapshot

  @callback metrics(params :: map()) ::
              {:ok, [MetricSnapshot.t()]} | {:error, term()}
end
