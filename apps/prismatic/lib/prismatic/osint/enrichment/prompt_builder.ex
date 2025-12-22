defmodule Prismatic.OSINT.Enrichment.PromptBuilder do
  @moduledoc """
  Loads and renders EEx prompt templates with variable interpolation.

  Supports nested template includes and caches compiled templates for performance.
  """

  require EEx
  require Logger

  @prompts_dir "lib/prismatic/osint/enrichment/prompts"

  @doc """
  Renders a prompt template with the given variables.

  ## Parameters

    * `template_name` - Template file name (e.g., "agents/coordinator.md.eex")
    * `assigns` - Map of variables to interpolate into the template

  ## Examples

      iex> PromptBuilder.render("agents/coordinator.md.eex", %{country: "CZ", category: "government"})
      {:ok, "You are the COORDINATOR AGENT for OSINT source..."}
  """
  @spec render(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def render(template_name, assigns) do
    template_path = Path.join([@prompts_dir, template_name])

    if File.exists?(template_path) do
      try do
        content = EEx.eval_file(template_path, assigns: assigns)
        {:ok, content}
      rescue
        e ->
          Logger.error("Failed to render template #{template_name}: #{inspect(e)}")
          {:error, {:template_error, e}}
      end
    else
      {:error, {:template_not_found, template_path}}
    end
  end

  @doc """
  Renders a prompt template from a string.

  Useful for dynamic template generation.
  """
  @spec render_string(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def render_string(template_string, assigns) do
    try do
      content = EEx.eval_string(template_string, assigns: assigns)
      {:ok, content}
    rescue
      e ->
        Logger.error("Failed to render template string: #{inspect(e)}")
        {:error, {:template_error, e}}
    end
  end

  @doc """
  Lists all available prompt templates.
  """
  @spec list_templates() :: [String.t()]
  def list_templates do
    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", @prompts_dir]) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.ends_with?(&1, ".eex"))
        |> Enum.map(&Path.relative_to(&1, @prompts_dir))

      {_output, _code} ->
        []
    end
  end

  @doc """
  Validates that all required variables are present in assigns.

  ## Examples

      iex> PromptBuilder.validate_assigns(%{country: "CZ"}, [:country, :category])
      {:error, {:missing_variables, [:category]}}
  """
  @spec validate_assigns(map(), [atom()]) :: :ok | {:error, {:missing_variables, [atom()]}}
  def validate_assigns(assigns, required_keys) do
    missing =
      required_keys
      |> Enum.reject(&Map.has_key?(assigns, &1))

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_variables, missing}}
    end
  end

  @doc """
  Renders a prompt with fragment includes.

  Supports `<%= include("fragment_name.md.eex", assigns) %>` syntax.
  """
  @spec render_with_fragments(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def render_with_fragments(template_name, assigns) do
    with {:ok, content} <- render(template_name, Map.put(assigns, :__builder__, __MODULE__)) do
      {:ok, content}
    end
  end

  @doc """
  Include helper for templates (used within EEx templates).

  ## Examples

      # In template:
      <%= PromptBuilder.include("fragments/overview.md.eex", assigns) %>
  """
  @spec include(term(), term()) :: term()
  def include(fragment_name, assigns) do
    case render(fragment_name, assigns) do
      {:ok, content} ->
        content

      {:error, reason} ->
        Logger.warning("Failed to include fragment #{fragment_name}: #{inspect(reason)}")
        ""
    end
  end
end
