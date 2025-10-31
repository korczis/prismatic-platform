defmodule Mix.Tasks.Prismatic.Claude.Import do
  use Mix.Task
  @shortdoc "Načti + validuj + přelož do kanonického modelu (stdout JSON)"
  alias PrismaticClaude

  @impl true
  def run([path]) do
    Mix.Task.run("app.start")

    with {:ok, items} <- PrismaticClaude.load_and_validate(path) do
      canon = PrismaticClaude.to_canonical(items)
      IO.puts(Jason.encode!(canon, pretty: true))
    else
      {:error, errs} ->
        shell = Mix.shell()
        Enum.each(errs, &shell.error/1)
        System.halt(1)
    end
  end

  def run(_), do: Mix.shell().error("Usage: mix prismatic.claude.import PATH")
end
