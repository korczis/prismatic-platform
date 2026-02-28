defmodule Mix.Tasks.Prod do
  @moduledoc """
  Production database query helper.

  ## Usage

      mix prod.vet VET-20251207-915696
      mix prod.console

  See `./scripts/prod-query.sh help` for more options.
  """

  use Mix.Task

  @shortdoc "Production database access"

  def run(_args) do
    Mix.shell().info("""
    Production Query Helper

    Available tasks:
      mix prod.vet <ID>     - Get VET record
      mix prod.console      - Interactive console (⚠️ DANGEROUS)

    Or use the script directly:
      ./scripts/prod-query.sh vet VET-20251207-915696
    """)
  end
end

defmodule Mix.Tasks.Prod.Vet do
  @moduledoc """
  Get VET record from production.

  ## Usage

      mix prod.vet VET-20251207-915696
  """

  use Mix.Task

  @shortdoc "Get VET from production"

  def run([vet_id]) do
    System.cmd("./scripts/prod-query.sh", ["vet", vet_id], into: IO.stream(:stdio, :line))
  end

  def run(_) do
    Mix.shell().error("Usage: mix prod.vet <VET_ID>")
    Mix.shell().error("Example: mix prod.vet VET-20251207-915696")
  end
end

defmodule Mix.Tasks.Prod.Console do
  @moduledoc """
  Open interactive console on production.

  ⚠️ WARNING: Direct access to production! Use with extreme caution!
  """

  use Mix.Task

  @shortdoc "Production console (⚠️ DANGEROUS)"

  def run(_args) do
    Mix.shell().info("⚠️  Opening PRODUCTION console")
    System.cmd("./scripts/prod-query.sh", ["console"], into: IO.stream(:stdio, :line))
  end
end
