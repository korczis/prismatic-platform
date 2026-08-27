# TACH:EXEMPT — Mix.Task CLI shim; logic lives in Prismatic.Dev.Env (fully tested).
defmodule Mix.Tasks.Dev.Env do
  @shortdoc "Print the canonical worktree environment (exports or JSON)"

  @moduledoc """
  Resolve and print the worktree environment owned by `Prismatic.Dev.Env`.

      mix dev.env                  # KEY=value lines (what `wt env` prints)
      mix dev.env --export         # prefixed with `export ` (eval-able)
      mix dev.env --format json    # full struct as JSON
      mix dev.env --cwd PATH       # resolve for another directory

  Everything is derived from git and the worktree registry — inherited
  `MIX_BUILD_PATH` & co. are ignored on purpose. Git runs with the discovery
  variables (`GIT_DIR`, ...) scrubbed.

  Run it from `apps/prismatic_dev` (`cd apps/prismatic_dev && mix dev.env`).
  The task only needs this app compiled; it never compiles, loads or
  inspects any other umbrella app.
  """

  use Mix.Task

  alias Prismatic.Dev.Env

  @impl Mix.Task
  def run(argv) do
    {opts, _positional, invalid} =
      OptionParser.parse(argv, strict: [export: :boolean, format: :string, cwd: :string])

    if invalid != [] do
      Mix.shell().error("invalid options: #{inspect(invalid)} — see `mix help dev.env`")
      exit({:shutdown, 2})
    end

    resolve_opts =
      case Keyword.fetch(opts, :cwd) do
        {:ok, cwd} -> [cwd: cwd]
        :error -> []
      end

    case Env.resolve(resolve_opts) do
      {:ok, env} ->
        emit(env, opts)

      {:error, reason} ->
        Mix.shell().error(reason)
        exit({:shutdown, 2})
    end
  end

  defp emit(env, opts) do
    if Keyword.get(opts, :format) == "json" do
      env |> Env.to_map() |> JSON.encode!() |> IO.puts()
    else
      prefix = if Keyword.get(opts, :export, false), do: "export ", else: ""
      IO.write(Enum.map(Env.to_exports(env), &[prefix, &1, "\n"]))
    end
  end
end
