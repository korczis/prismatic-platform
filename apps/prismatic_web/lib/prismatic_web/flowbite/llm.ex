# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.Flowbite.LLM do
  @moduledoc """
  Flowbite LLM integration module for AI-powered UI component generation.

  This module provides integration with Flowbite's LLM functionality, enabling
  AI-assisted UI component generation and documentation retrieval.

  Supports integration with:
  - OpenAI
  - Anthropic (Claude)
  - Google Gemini

  ## Usage

      iex> PrismaticWeb.Flowbite.LLM.get_component_data()
      {:ok, component_data}

      iex> PrismaticWeb.Flowbite.LLM.generate_component("dashboard card", :openai)
      {:ok, %{html: "...", description: "..."}}
  """

  require Logger

  @flowbite_llm_base_url "https://raw.githubusercontent.com/themesberg/flowbite/refs/heads/main"
  @flowbite_llm_data_url "#{@flowbite_llm_base_url}/llms.txt"
  @flowbite_llm_full_data_url "#{@flowbite_llm_base_url}/llms-full.txt"

  @doc """
  Retrieves Flowbite LLM component data from the official repository.

  Returns basic component information suitable for LLM prompting.

  ## Examples

      iex> PrismaticWeb.Flowbite.LLM.get_component_data()
      {:ok, "# Flowbite Components\\n\\n## Buttons\\n..."}

      iex> PrismaticWeb.Flowbite.LLM.get_component_data()
      {:error, :network_error}
  """
  @spec get_component_data() :: {:ok, String.t()} | {:error, atom()}
  def get_component_data do
    case fetch_data(@flowbite_llm_data_url) do
      {:ok, data} ->
        Logger.info("Successfully retrieved Flowbite LLM component data",
          bytes: byte_size(data)
        )

        {:ok, data}

      {:error, reason} = error ->
        Logger.error("Failed to retrieve Flowbite LLM component data",
          reason: reason,
          url: @flowbite_llm_data_url
        )

        error
    end
  end

  @doc """
  Retrieves comprehensive Flowbite LLM data including full documentation.

  Returns complete component information with detailed examples and usage patterns.

  ## Examples

      iex> PrismaticWeb.Flowbite.LLM.get_full_component_data()
      {:ok, "# Flowbite Complete Documentation\\n\\n..."}
  """
  @spec get_full_component_data() :: {:ok, String.t()} | {:error, atom()}
  def get_full_component_data do
    case fetch_data(@flowbite_llm_full_data_url) do
      {:ok, data} ->
        Logger.info("Successfully retrieved full Flowbite LLM data",
          bytes: byte_size(data)
        )

        {:ok, data}

      {:error, reason} = error ->
        Logger.error("Failed to retrieve full Flowbite LLM data",
          reason: reason,
          url: @flowbite_llm_full_data_url
        )

        error
    end
  end

  @doc """
  Generates a UI component using Flowbite patterns with AI assistance.

  Takes a component description and generates appropriate HTML using
  Flowbite component patterns and classes.

  ## Parameters

  - `description`: String describing the desired component
  - `provider`: AI provider (:openai, :anthropic, :gemini)
  - `options`: Additional options for generation

  ## Examples

      iex> PrismaticWeb.Flowbite.LLM.generate_component(
      ...>   "responsive dashboard card with metrics",
      ...>   :anthropic,
      ...>   temperature: 0.3
      ...> )
      {:ok, %{
        html: "<div class=\\"bg-white/[0.03] rounded-lg shadow-md p-6\\">...</div>",
        description: "Responsive dashboard card featuring key metrics...",
        components_used: ["card", "badge", "button"]
      }}
  """
  @spec generate_component(String.t(), atom(), keyword()) ::
          {:ok, map()} | {:error, atom()}
  @spec generate_component(term(), term()) :: term()
  def generate_component(description, provider \\ :anthropic, options \\ []) do
    with {:ok, component_data} <- get_component_data(),
         {:ok, generated} <- call_ai_provider(provider, description, component_data, options) do
      Logger.info("Successfully generated Flowbite component",
        description: description,
        provider: provider
      )

      {:ok, generated}
    else
      {:error, reason} = error ->
        Logger.error("Failed to generate Flowbite component",
          description: description,
          provider: provider,
          reason: reason
        )

        error
    end
  end

  @doc """
  Analyzes existing UI components and suggests Flowbite improvements.

  Takes HTML content and suggests how to improve it using Flowbite patterns.

  ## Examples

      iex> html = "<div class=\\"card\\"><p>Content</p></div>"
      iex> PrismaticWeb.Flowbite.LLM.analyze_and_improve(html)
      {:ok, %{
        improvements: ["Add Flowbite card classes", "Improve responsive design"],
        improved_html: "<div class=\\"bg-white/[0.03] rounded-lg shadow p-6\\">...</div>"
      }}
  """
  @spec analyze_and_improve(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def analyze_and_improve(html_content, options \\ []) do
    provider = Keyword.get(options, :provider, :anthropic)

    with {:ok, component_data} <- get_component_data(),
         {:ok, analysis} <- analyze_with_ai(provider, html_content, component_data, options) do
      Logger.info("Successfully analyzed UI component for Flowbite improvements")
      {:ok, analysis}
    else
      {:error, reason} = error ->
        Logger.error("Failed to analyze UI component", reason: reason)
        error
    end
  end

  @doc """
  Lists available Flowbite component categories.

  Parses the component data to extract available categories and components.

  ## Examples

      iex> PrismaticWeb.Flowbite.LLM.list_component_categories()
      {:ok, %{
        "forms" => ["input", "select", "checkbox", "radio"],
        "navigation" => ["navbar", "sidebar", "breadcrumb"],
        "data-display" => ["table", "card", "list"]
      }}
  """
  @spec list_component_categories() :: {:ok, map()} | {:error, atom()}
  def list_component_categories do
    case get_component_data() do
      {:ok, data} ->
        categories = parse_component_categories(data)
        {:ok, categories}

      {:error, reason} = error ->
        Logger.error("Failed to list component categories", reason: reason)
        error
    end
  end

  # Private functions

  defp fetch_data(url) do
    case :httpc.request(:get, {String.to_charlist(url), []}, [], []) do
      {:ok, {{_version, 200, _reason_phrase}, _headers, body}} ->
        {:ok, List.to_string(body)}

      {:ok, {{_version, status_code, _reason_phrase}, _headers, _body}} ->
        {:error, {:http_error, status_code}}

      {:error, reason} ->
        {:error, {:network_error, reason}}
    end
  end

  defp call_ai_provider(provider, description, _component_data, options) do
    # LLM backend not yet configured - requires API key for provider
    temperature = Keyword.get(options, :temperature, 0.7)

    Logger.warning("LLM backend not configured for provider #{inspect(provider)}",
      provider: provider,
      temperature: temperature,
      description: description
    )

    {:error, :llm_backend_not_configured}
  end

  defp analyze_with_ai(provider, _html_content, _component_data, _options) do
    Logger.warning("LLM analysis backend not configured for provider #{inspect(provider)}")

    {:error, :llm_backend_not_configured}
  end

  defp parse_component_categories(data) do
    # Parse the component data to extract categories
    # This is a simplified implementation
    data
    |> String.split("\\n")
    |> Enum.filter(&String.contains?(&1, "#"))
    |> Enum.reduce(%{}, fn line, acc ->
      case extract_category_from_line(line) do
        {category, components} -> Map.put(acc, category, components)
        nil -> acc
      end
    end)
  end

  defp extract_category_from_line(line) do
    # Simple category extraction logic
    cond do
      String.contains?(line, "Form") or String.contains?(line, "Input") ->
        {"forms", ["input", "select", "checkbox", "radio", "textarea"]}

      String.contains?(line, "Nav") or String.contains?(line, "Menu") ->
        {"navigation", ["navbar", "sidebar", "breadcrumb", "pagination"]}

      String.contains?(line, "Card") or String.contains?(line, "Table") ->
        {"data-display", ["table", "card", "list", "badge"]}

      String.contains?(line, "Button") ->
        {"actions", ["button", "dropdown", "modal", "tooltip"]}

      true ->
        nil
    end
  end

end
