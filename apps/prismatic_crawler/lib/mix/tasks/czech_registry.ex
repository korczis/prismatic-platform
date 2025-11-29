defmodule Mix.Tasks.CzechRegistry do
  @moduledoc """
  Mix task for Czech Registry Investigation System

  Provides easy command-line access to comprehensive Czech registry investigations.

  ## Usage

  Investigate a target:
      mix czech_registry.investigate "Zdenek Svoboda"

  Check investigation status:
      mix czech_registry.status <investigation_id>

  View investigation report:
      mix czech_registry.report <investigation_id>

  List all investigations:
      mix czech_registry.list

  ## Examples

      # Start a comprehensive investigation
      mix czech_registry.investigate "Zdenek Svoboda"

      # Monitor progress of an ongoing investigation
      mix czech_registry.status czech_registry_a1b2c3d4_1640995200

      # View the complete report
      mix czech_registry.report czech_registry_a1b2c3d4_1640995200

      # List all investigations
      mix czech_registry.list
  """

  use Mix.Task
  alias PrismaticCrawler.CzechRegistryCli

  @shortdoc "Czech Registry Investigation System"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    CzechRegistryCli.main(args)
  end
end

defmodule Mix.Tasks.CzechRegistry.Investigate do
  @moduledoc """
  Start a comprehensive Czech registry investigation.

  ## Usage

      mix czech_registry.investigate "Target Name" [options]

  ## Options

      --verbose          Enable verbose logging
      --max_retries=N    Set maximum retry attempts (default: 3)
      --delay=N          Set delay between requests in ms (default: 1000)

  ## Examples

      mix czech_registry.investigate "Zdenek Svoboda"
      mix czech_registry.investigate "Martin Novak" --verbose --max_retries=5
  """

  use Mix.Task
  alias PrismaticCrawler.CzechRegistryCli

  @shortdoc "Start Czech registry investigation"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run([target_name | opts]) do
    CzechRegistryCli.main(["investigate", target_name] ++ opts)
  end

  @impl Mix.Task
  @spec run(term()) :: term()
  def run([]) do
    Mix.shell().error("Target name is required. Usage: mix czech_registry.investigate \"Target Name\"")
  end
end

defmodule Mix.Tasks.CzechRegistry.Status do
  @moduledoc """
  Check the status of a Czech registry investigation.

  ## Usage

      mix czech_registry.status <investigation_id>

  ## Examples

      mix czech_registry.status czech_registry_a1b2c3d4_1640995200
  """

  use Mix.Task
  alias PrismaticCrawler.CzechRegistryCli

  @shortdoc "Check investigation status"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run([investigation_id]) do
    CzechRegistryCli.main(["status", investigation_id])
  end

  @impl Mix.Task
  @spec run(term()) :: term()
  def run([]) do
    Mix.shell().error("Investigation ID is required. Usage: mix czech_registry.status <investigation_id>")
  end
end

defmodule Mix.Tasks.CzechRegistry.Report do
  @moduledoc """
  View the comprehensive report of a Czech registry investigation.

  ## Usage

      mix czech_registry.report <investigation_id>

  ## Examples

      mix czech_registry.report czech_registry_a1b2c3d4_1640995200
  """

  use Mix.Task
  alias PrismaticCrawler.CzechRegistryCli

  @shortdoc "View investigation report"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run([investigation_id]) do
    CzechRegistryCli.main(["report", investigation_id])
  end

  @impl Mix.Task
  @spec run(term()) :: term()
  def run([]) do
    Mix.shell().error("Investigation ID is required. Usage: mix czech_registry.report <investigation_id>")
  end
end

defmodule Mix.Tasks.CzechRegistry.List do
  @moduledoc """
  List all Czech registry investigations.

  ## Usage

      mix czech_registry.list

  ## Examples

      mix czech_registry.list
  """

  use Mix.Task
  alias PrismaticCrawler.CzechRegistryCli

  @shortdoc "List all investigations"

  @impl Mix.Task
  @spec run(term()) :: term()
  def run([]) do
    CzechRegistryCli.main(["list"])
  end
end
