defmodule Mix.Tasks.Refs.Resolve do
  @moduledoc """
  Resolves an identifier (canonical id or alias) to its reference node.

  ## Usage

      mix refs.resolve some.canonical.id
      mix refs.resolve some-alias --scope=docs
      mix refs.resolve some.canonical.id --json

  Exits non-zero if the identifier does not resolve.
  """
  use Mix.Task

  alias Prismatic.Evidence.Reference.Node

  @shortdoc "Resolve a canonical id or alias to a reference node"

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, positional, _} =
      OptionParser.parse(args, strict: [json: :boolean, scope: :string])

    case positional do
      [identifier] ->
        resolve_opts = if opts[:scope], do: [scope: opts[:scope]], else: []

        case Node.resolve(identifier, resolve_opts) do
          nil ->
            report_not_found(identifier, opts[:json])
            exit({:shutdown, 1})

          node ->
            report_found(node, opts[:json])
        end

      _ ->
        Mix.shell().error("usage: mix refs.resolve <identifier> [--scope=SCOPE] [--json]")
        exit({:shutdown, 1})
    end
  end

  defp report_found(node, true) do
    Mix.shell().info(
      Jason.encode!(%{
        id: node.id,
        canonical_id: node.canonical_id,
        kind: node.kind,
        status: node.status,
        title: node.title
      })
    )
  end

  defp report_found(node, _) do
    Mix.shell().info("#{node.canonical_id} (#{node.kind}, #{node.status}) — #{node.title}")
  end

  defp report_not_found(identifier, true) do
    Mix.shell().info(Jason.encode!(%{error: "not_found", identifier: identifier}))
  end

  defp report_not_found(identifier, _) do
    Mix.shell().error("not found: #{identifier}")
  end
end
