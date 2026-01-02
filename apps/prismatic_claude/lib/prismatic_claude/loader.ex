defmodule PrismaticClaude.Loader do
  @moduledoc """
  Najde a načte .claude YAML manifesty: agents/, tasks/, flows/.
  Neblokuje na konkrétní strom; jen heuristicky rozlišuje typ.
  """
  alias PrismaticClaude.Util

  @spec discover(String.t()) :: {:ok, list()} | {:error, list()}
  @doc """
  Executes discover.

    iex> PrismaticClaude.Loader.discover(arg_1)
    result

    iex> PrismaticClaude.Loader.discover(arg_2)
    result

    iex> PrismaticClaude.Loader.discover(arg_3)
    result
  """
  def discover(root) do
    paths =
      case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", root],
             stderr_to_stdout: true
           ) do
        {output, 0} ->
          output
          |> String.split("\n", trim: true)
          |> Enum.filter(fn path ->
            (String.ends_with?(path, ".yml") or String.ends_with?(path, ".yaml")) and
              (String.contains?(path, "/agents/") or String.contains?(path, "/flows/") or
                 String.contains?(path, "/tasks/"))
          end)
          |> Enum.uniq()

        _ ->
          []
      end

    if paths == [] do
      {:error, ["No .claude manifests found under #{root}"]}
    else
      items =
        for p <- paths do
          {:ok, bin} = File.read(p)
          {:ok, doc} = YamlElixir.read_from_string(bin)

          %{
            path: p,
            sha256: Util.sha256(bin),
            kind: guess_kind(p, doc),
            doc: doc
          }
        end

      {:ok, items}
    end
  end

  defp guess_kind(path, doc) do
    cond do
      String.contains?(path, "/agents/") -> :agent
      String.contains?(path, "/flows/") -> :flow
      String.contains?(path, "/tasks/") -> :task
      match?(%{"agent" => _}, doc) -> :agent
      match?(%{"flow" => _}, doc) -> :flow
      true -> :unknown
    end
  end
end
