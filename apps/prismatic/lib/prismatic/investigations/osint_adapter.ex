defmodule Prismatic.Investigations.OSINTAdapter do
  @moduledoc """
  Adapter between the new Investigations model and legacy OSINT artifacts.

  Keep it thin: transform/load only. This file is a placeholder until the legacy side is wired.
  """

  alias Prismatic.Investigations.Investigation

  @spec attach_osint_summary(Investigation.t()) :: Investigation.t()
  def attach_osint_summary(inv) do
    _ = inv
    raise "OSINTAdapter.attach_osint_summary/1 NOT IMPLEMENTED"
  end

  @spec load_osint_artifacts(Investigation.t()) :: Investigation.t()
  def load_osint_artifacts(inv) do
    _ = inv
    raise "OSINTAdapter.load_osint_artifacts/1 NOT IMPLEMENTED"
  end
end
