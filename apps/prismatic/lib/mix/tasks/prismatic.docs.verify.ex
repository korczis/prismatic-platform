defmodule Mix.Tasks.Prismatic.Docs.Verify do
  @moduledoc """
  Verify that the documentation portal output (`doc/`) is complete, without
  regenerating it.

  Re-runs the same required-artifact checks `mix prismatic.docs.build` uses
  to validate its own staged output (`Prismatic.Docs.PortalOutput.validate/1`)
  against the already-published `doc/` directory. Useful as a standalone CI
  step after `mix prismatic.docs.build` has already run, to confirm the
  published output wasn't tampered with or partially cleaned since.

  ## Usage

      mix prismatic.docs.verify

  ## Exit codes

      0 - `doc/` contains all required artifacts
      1 - `doc/` is missing one or more required artifacts (listed)
      2 - unexpected error
  """

  @shortdoc "Verify the built documentation portal (doc/) without rebuilding it"

  use Mix.Task

  alias Prismatic.Docs.PortalOutput

  @impl Mix.Task
  @spec run(list(String.t())) :: no_return()
  def run(_args) do
    dir = PortalOutput.doc_dir()

    case PortalOutput.validate(dir) do
      {:ok, _meta} ->
        IO.puts("✅ Documentation portal output verified at #{dir}")
        System.halt(0)

      {:error, missing} ->
        IO.puts("❌ Documentation portal output at #{dir} is missing required artifacts:")
        Enum.each(missing, &IO.puts("  - #{&1}"))
        IO.puts("\nRun `mix prismatic.docs.build` to (re)generate documentation.")
        System.halt(1)
    end
  rescue
    e in File.Error ->
      IO.puts("❌ Unexpected error verifying documentation portal: #{Exception.message(e)}")
      System.halt(2)
  end
end
