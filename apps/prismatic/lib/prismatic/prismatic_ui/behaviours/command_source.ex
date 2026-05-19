# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Behaviour definition
defmodule Prismatic.PrismaticUI.Behaviours.CommandSource do
  @moduledoc "Behaviour for adapters that expose imperative commands."

  @callback commands(params :: map()) :: {:ok, [map()]} | {:error, term()}
  @callback execute(command :: term(), params :: map()) :: {:ok, map()} | {:error, term()}
end
