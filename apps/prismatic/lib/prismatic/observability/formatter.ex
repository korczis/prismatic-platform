defmodule Prismatic.Observability.Formatter do
  @moduledoc """
  Backward-compat shim. The canonical formatter now lives in
  `Prismatic.Logger` (`apps/prismatic_core`) so it is available to every
  umbrella app — including narrowly-scoped test runs that do not start
  `:prismatic`.

  All callers should migrate to `Prismatic.Logger` directly. This module
  remains so that any out-of-tree config or releases referencing
  `{Prismatic.Observability.Formatter, :format}` keep working.
  """

  defdelegate format(level, message, timestamp, metadata), to: Prismatic.Logger
  defdelegate mode(), to: Prismatic.Logger
end
