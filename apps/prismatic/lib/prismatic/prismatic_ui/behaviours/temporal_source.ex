# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Behaviour definition
defmodule Prismatic.PrismaticUI.Behaviours.TemporalSource do
  @moduledoc "Behaviour for adapters that emit time-series data."

  alias Prismatic.PrismaticUI.TemporalSeries

  @callback series(params :: map()) :: {:ok, [TemporalSeries.t()]} | {:error, term()}
end
