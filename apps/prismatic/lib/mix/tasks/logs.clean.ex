defmodule Mix.Tasks.Logs.Clean do
  @shortdoc "Delete archived FileSink log files (keeps the active one)."

  @moduledoc """
  Removes every `.log` file in the `Prismatic.Observability.FileSink`
  directory except the file currently being written to.

      mix logs.clean
  """

  use Mix.Task

  alias Prismatic.Observability.FileSink

  @impl Mix.Task
  def run(_argv) do
    Mix.Task.run("app.start")

    case FileSink.clean() do
      {:ok, n} -> Mix.shell().info("[logs.clean] removed #{n} archived log file(s).")
      _ -> Mix.shell().error("[logs.clean] failed to clean — FileSink not running?")
    end
  end
end
