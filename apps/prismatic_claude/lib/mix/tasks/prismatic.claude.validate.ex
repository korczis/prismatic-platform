defmodule Mix.Tasks.Prismatic.Claude.Validate do
  use Mix.Task
  @shortdoc "Validuje .claude manifesty proti schema"
  alias PrismaticClaude

  @impl true
  def run([path]) do
    Mix.Task.run("app.start")

    case PrismaticClaude.load_and_validate(path) do
      {:ok, items} ->
        Mix.shell().info("OK: #{length(items)} manifest(s) valid")

      {:error, errs} ->
        shell = Mix.shell()
        Enum.each(errs, &shell.error/1)
        System.halt(1)
    end
  end

  def run(_), do: Mix.shell().error("Usage: mix prismatic.claude.validate PATH")
end
