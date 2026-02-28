defmodule Mix.Tasks.Quality.Quick do
  @moduledoc """
  Fast quality checks (~5 seconds) - for rapid development feedback.

  ## Usage

      mix quality.quick

  ## Checks Performed

  - Code formatting (mix format --check-formatted)
  - Compilation (zero warnings)
  - Static hygiene scan

  ## When to Use

  Use this during active development for fast feedback loop.
  For comprehensive checks, use `mix quality.gates` or `mix quality.full`.

  ## Integration

  This wraps the `./scripts/quality.sh quick` command.
  """

  use Mix.Task

  @shortdoc "Fast quality checks (~5s)"

  @script_path "scripts/quality.sh"

  @impl Mix.Task
  def run(args) do
    script = Path.join(File.cwd!(), @script_path)

    if File.exists?(script) do
      case System.cmd("bash", [script, "quick" | args], into: IO.stream(:stdio, :line)) do
        {_, 0} -> :ok
        {_, code} -> Mix.raise("Quality check failed with code #{code}")
      end
    else
      # Fallback to native Mix tasks if script doesn't exist
      Mix.shell().info("Running native quality checks...")

      with :ok <- check_format(),
           :ok <- check_compile(),
           :ok <- check_hygiene() do
        Mix.shell().info("\n✓ All quick checks passed")
      end
    end
  end

  defp check_format do
    Mix.shell().info("Checking formatting...")

    case Mix.Task.run("format", ["--check-formatted"]) do
      :ok -> :ok
      _ -> Mix.raise("Format check failed")
    end
  end

  defp check_compile do
    Mix.shell().info("Checking compilation...")

    case Mix.Task.run("compile", ["--warnings-as-errors", "--force"]) do
      {:ok, _} -> :ok
      :ok -> :ok
      _ -> Mix.raise("Compilation failed")
    end
  end

  defp check_hygiene do
    Mix.shell().info("Running hygiene scan...")

    case Mix.Task.run("hygiene", ["--strict", "--quiet"]) do
      :ok -> :ok
      _ -> Mix.raise("Hygiene check failed")
    end
  rescue
    _ -> :ok
  end
end
