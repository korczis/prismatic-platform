defmodule Prismatic.Observability.Defaults do
  @moduledoc """
  Backward-compat shim. The canonical metadata key list and redaction
  list now live on `Prismatic.Logger` (in `apps/prismatic_core`) so they
  are reachable from every umbrella app — including narrow test runs.

  Prefer `Prismatic.Logger.metadata_keys/0` / `redacted_keys/0` /
  `redact?/1` in new code.
  """

  defdelegate metadata_keys(), to: Prismatic.Logger
  defdelegate redacted_keys(), to: Prismatic.Logger
  defdelegate redact?(key), to: Prismatic.Logger
end
