defmodule PrismaticWeb.DevTools.DocBrowser.DocumentationGenerator do
  @moduledoc """
  Handles generation of documentation using ExDoc and other tools.
  """

  require Logger

  @doc """
  Generate HTML documentation for a specific app using ExDoc.
  """
  @spec generate_html_docs(String.t()) :: {:ok, String.t()} | {:error, term()}
  def generate_html_docs(app_name) when is_binary(app_name) do
    _app_atom = String.to_existing_atom(app_name)
    app_path = Path.join(["apps", app_name])

    # Check if app directory exists
    if File.dir?(app_path) do
      # Run mix docs for the app
      case System.cmd("mix", ["docs"], cd: app_path, stderr_to_stdout: true) do
        {_output, 0} ->
          docs_path = Path.join([app_path, "doc"])

          if File.dir?(docs_path) do
            {:ok, docs_path}
          else
            {:error, :docs_not_generated}
          end

        {error_output, _exit_code} ->
          Logger.warning("[DocGenerator] Failed to generate docs for #{app_name}: #{error_output}")
          {:error, {:mix_docs_failed, error_output}}
      end
    else
      {:error, :app_not_found}
    end
  rescue
    ArgumentError ->
      {:error, :invalid_app_name}

    error ->
      Logger.error("[DocGenerator] Exception generating docs for #{app_name}: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  List all available HTML documentation directories.
  """
  @spec list_html_docs() :: [%{app: String.t(), path: String.t(), generated_at: DateTime.t()}]
  def list_html_docs do
    "apps"
    |> File.ls!()
    |> Enum.map(fn app_name ->
      docs_path = Path.join(["apps", app_name, "doc"])

      if File.dir?(docs_path) do
        stat = File.stat!(docs_path)

        %{
          app: app_name,
          path: docs_path,
          generated_at: DateTime.from_unix!(stat.mtime)
        }
      end
    end)
    |> Enum.filter(&(&1 != nil))
    |> Enum.sort_by(& &1.app)
  end

  @doc """
  Get the main index.html path for an app's documentation.
  """
  @spec get_app_index_path(String.t()) :: {:ok, String.t()} | {:error, :not_found}
  def get_app_index_path(app_name) when is_binary(app_name) do
    index_path = Path.join(["apps", app_name, "doc", "index.html"])

    if File.exists?(index_path) do
      {:ok, index_path}
    else
      {:error, :not_found}
    end
  end

  @doc """
  Extract module list from generated documentation.
  """
  @spec extract_modules_from_docs(String.t()) :: [String.t()]
  def extract_modules_from_docs(docs_path) do
    index_path = Path.join([docs_path, "index.html"])

    if File.exists?(index_path) do
      index_path
      |> File.read!()
      |> extract_module_names_from_html()
    else
      []
    end
  rescue
    error ->
      Logger.warning("[DocGenerator] Failed to extract modules from #{docs_path}: #{inspect(error)}")
      []
  end

  @doc """
  Check if documentation is up to date for an app.
  """
  @spec docs_up_to_date?(String.t()) :: boolean()
  def docs_up_to_date?(app_name) when is_binary(app_name) do
    docs_path = Path.join(["apps", app_name, "doc"])
    mix_exs_path = Path.join(["apps", app_name, "mix.exs"])

    cond do
      not File.dir?(docs_path) ->
        false

      not File.exists?(mix_exs_path) ->
        false

      true ->
        docs_stat = File.stat!(docs_path)
        mix_stat = File.stat!(mix_exs_path)

        # Check if docs are newer than mix.exs
        docs_stat.mtime >= mix_stat.mtime
    end
  end

  # Private functions

  defp extract_module_names_from_html(html_content) do
    # Simple regex to extract module names from ExDoc HTML
    # This is a basic implementation - could be enhanced with proper HTML parsing
    html_content
    |> String.split("\n")
    |> Enum.flat_map(fn line ->
      case Regex.scan(~r/href="([A-Z][A-Za-z0-9_.]+)\.html"/, line) do
        [] -> []
        matches -> Enum.map(matches, fn [_, module_name] -> module_name end)
      end
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end
end
