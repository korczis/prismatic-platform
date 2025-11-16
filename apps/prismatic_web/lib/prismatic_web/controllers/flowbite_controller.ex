defmodule PrismaticWeb.FlowbiteController do
  @moduledoc """
  API controller for Flowbite-powered UI component generation.

  Provides REST endpoints for generating production-ready Flowbite/TailwindCSS
  components using LLM-enhanced prompts with complete Flowbite documentation context.

  ## Endpoints

  - `POST /api/flowbite/generate` - Generate a UI component from description
  - `POST /api/flowbite/enhance` - Enhance existing HTML with Flowbite patterns
  - `GET /api/flowbite/components` - List available Flowbite components
  - `GET /api/flowbite/knowledge` - Get Flowbite knowledge for specific component

  ## Authentication

  Requires API authentication via bearer token or valid session.
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.LLM.FlowbiteKnowledge
  alias PrismaticWeb.LLM.Gateway

  require Logger

  @doc """
  Generate a Flowbite component from natural language description.

  ## Request Body

      {
        "prompt": "Create a responsive navbar with dropdown menu",
        "runtime": "ollama",  # optional, defaults to "auto"
        "model": "llama2",    # optional
        "mode": "auto",       # auto|compact|full|disabled
        "temperature": 0.7,   # optional
        "max_tokens": 2000    # optional
      }

  ## Response

      {
        "success": true,
        "component": "<nav class=\"...\">...</nav>",
        "metadata": {
          "runtime": "ollama",
          "model": "llama2",
          "tokens_used": 1234,
          "generation_time_ms": 567
        }
      }
  """
  @spec generate(term(), term()) :: term()
  def generate(conn, %{"prompt" => prompt} = params) do
    start_time = System.monotonic_time(:millisecond)

    runtime = params |> Map.get("runtime", "auto") |> parse_runtime()
    model = Map.get(params, "model", "llama2")
    mode = params |> Map.get("mode", "auto") |> String.to_existing_atom()
    temperature = Map.get(params, "temperature", 0.7)
    max_tokens = Map.get(params, "max_tokens", 2000)

    Logger.info("[Flowbite] Generating component: #{String.slice(prompt, 0..50)}...")

    opts = [
      model: model,
      mode: mode,
      temperature: temperature,
      max_tokens: max_tokens
    ]

    case Gateway.generate_flowbite_component(prompt, runtime, opts) do
      {:ok, component} ->
        generation_time = System.monotonic_time(:millisecond) - start_time

        Logger.info("[Flowbite] Component generated successfully in #{generation_time}ms")

        json(conn, %{
          success: true,
          component: component,
          metadata: %{
            runtime: runtime,
            model: model,
            generation_time_ms: generation_time,
            prompt_length: String.length(prompt),
            mode: mode
          }
        })

      {:error, reason} ->
        Logger.error("[Flowbite] Component generation failed: #{inspect(reason)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          success: false,
          error: "Component generation failed",
          details: inspect(reason)
        })
    end
  end

  @spec generate(term(), term()) :: term()
  def generate(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      success: false,
      error: "Missing required parameter: prompt"
    })
  end

  @doc """
  Enhance existing HTML with Flowbite patterns and best practices.

  ## Request Body

      {
        "html": "<div>Original HTML</div>",
        "enhancements": ["dark_mode", "accessibility", "responsive"],
        "runtime": "ollama"
      }

  ## Response

      {
        "success": true,
        "enhanced_html": "<div class=\"...\">Enhanced HTML</div>",
        "changes_made": ["Added dark mode classes", "Improved accessibility"]
      }
  """
  @spec enhance(term(), term()) :: term()
  def enhance(conn, %{"html" => html} = params) do
    enhancements = Map.get(params, "enhancements", ["dark_mode", "accessibility", "responsive"])
    runtime = params |> Map.get("runtime", "auto") |> parse_runtime()

    enhancement_prompt = """
    Enhance this HTML with Flowbite/TailwindCSS patterns:

    Original HTML:
    ```html
    #{html}
    ```

    Required enhancements:
    #{Enum.map_join(enhancements, "\n", fn e -> "- #{e}" end)}

    Return ONLY the enhanced HTML with proper Flowbite classes and patterns.
    """

    case Gateway.generate_flowbite_component(enhancement_prompt, runtime, mode: :full) do
      {:ok, enhanced_html} ->
        json(conn, %{
          success: true,
          enhanced_html: enhanced_html,
          enhancements_applied: enhancements
        })

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> json(%{
          success: false,
          error: "Enhancement failed",
          details: inspect(reason)
        })
    end
  end

  @spec enhance(term(), term()) :: term()
  def enhance(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      success: false,
      error: "Missing required parameter: html"
    })
  end

  @doc """
  Get list of available Flowbite components with descriptions.

  ## Response

      {
        "components": [
          {
            "name": "accordion",
            "description": "Collapsible content sections",
            "category": "content"
          },
          ...
        ]
      }
  """
  @spec list_components(term(), term()) :: list()
  def list_components(conn, _params) do
    components = [
      %{name: "accordion", description: "Collapsible content sections", category: "content"},
      %{name: "alert", description: "Contextual feedback messages", category: "feedback"},
      %{name: "avatar", description: "User profile images", category: "media"},
      %{name: "badge", description: "Small status indicators", category: "feedback"},
      %{name: "breadcrumb", description: "Navigation trail", category: "navigation"},
      %{name: "button", description: "Interactive buttons", category: "forms"},
      %{name: "button_group", description: "Grouped buttons", category: "forms"},
      %{name: "card", description: "Content containers", category: "content"},
      %{name: "carousel", description: "Image/content slider", category: "media"},
      %{name: "dropdown", description: "Contextual menus", category: "navigation"},
      %{name: "footer", description: "Page footer sections", category: "layout"},
      %{name: "form", description: "Input forms and validation", category: "forms"},
      %{name: "modal", description: "Dialog overlays", category: "overlay"},
      %{name: "navbar", description: "Navigation bars", category: "navigation"},
      %{name: "pagination", description: "Page navigation", category: "navigation"},
      %{name: "sidebar", description: "Side navigation panels", category: "layout"},
      %{name: "table", description: "Data tables", category: "content"},
      %{name: "tabs", description: "Tabbed content", category: "navigation"},
      %{name: "toast", description: "Notification popups", category: "feedback"},
      %{name: "tooltip", description: "Hover information", category: "overlay"}
    ]

    json(conn, %{
      success: true,
      components: components,
      total: length(components)
    })
  end

  @doc """
  Get Flowbite knowledge/documentation for specific component.

  ## Query Parameters

  - `component` - Component name (required)
  - `format` - Response format: "raw" or "structured" (optional, default: "raw")

  ## Response

      {
        "component": "modal",
        "documentation": "...",
        "examples": "...",
        "best_practices": "..."
      }
  """
  @spec get_knowledge(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_knowledge(conn, %{"component" => component_name}) do
    component = String.to_existing_atom(component_name)

    case FlowbiteKnowledge.get_component(component) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          success: false,
          error: "Component not found",
          component: component_name
        })

      documentation ->
        json(conn, %{
          success: true,
          component: component_name,
          documentation: documentation,
          best_practices: FlowbiteKnowledge.get_best_practices()
        })
    end
  rescue
    ArgumentError ->
      conn
      |> put_status(:bad_request)
      |> json(%{
        success: false,
        error: "Invalid component name",
        component: component_name
      })
  end

  @spec get_knowledge(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_knowledge(conn, _params) do
    conn
    |> put_status(:bad_request)
    |> json(%{
      success: false,
      error: "Missing required parameter: component"
    })
  end

  @doc """
  Health check endpoint for Flowbite service.

  ## Response

      {
        "status": "healthy",
        "flowbite_loaded": true,
        "cache_status": "ready",
        "llm_runtimes": ["ollama", "lmstudio"]
      }
  """
  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    runtimes = Gateway.get_available_runtimes()

    # Test cache by getting summary size
    summary = FlowbiteKnowledge.get_summary()
    cache_ready = String.length(summary) > 0

    json(conn, %{
      status: "healthy",
      flowbite_loaded: true,
      cache_status: if(cache_ready, do: "ready", else: "loading"),
      llm_runtimes: runtimes,
      cache_size_kb: div(String.length(summary), 1024)
    })
  end

  # Private Helpers

  defp parse_runtime("ollama"), do: :ollama
  defp parse_runtime("llamacpp"), do: :llamacpp
  defp parse_runtime("lmstudio"), do: :lmstudio
  defp parse_runtime("auto"), do: :auto
  defp parse_runtime(_), do: :auto
end
