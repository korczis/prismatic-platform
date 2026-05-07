defmodule Mix.Tasks.Logs.Files do
  @shortdoc "List FileSink log files in the configured directory."

  @moduledoc """
  Lists every `.log` file the dev `Prismatic.Observability.FileSink`
  knows about, with size and the active file marker.

      mix logs.files
  """

  use Mix.Task

  alias Prismatic.Observability.FileSink

  @impl Mix.Task
  def run(_argv) do
    Mix.Task.run("app.start")

    current = FileSink.current_path()
    files = FileSink.list_files()

    if files == [] do
      Mix.shell().info("[logs.files] no log files in FileSink directory.")
    else
      Mix.shell().info("[logs.files] active = #{current || "(none)"}")

      Enum.each(files, &print_file_row(&1, current))
    end
  end

  defp print_file_row({path, size}, current) do
    marker = if path == current, do: "*", else: " "
    IO.puts("#{marker} #{format_size(size)}\t#{path}")
  end

  defp format_size(n) when n < 1024, do: "#{n}B"
  defp format_size(n) when n < 1024 * 1024, do: "#{div(n, 1024)}KB"
  defp format_size(n), do: "#{div(n, 1024 * 1024)}MB"
end
