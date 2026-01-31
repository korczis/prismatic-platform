defmodule PrismaticApi.Spec.TagBuilder do
  @moduledoc """
  Builds OpenAPI tags from discovered endpoint app names.

  Auto-generates tag definitions with descriptions based on the Prismatic module
  naming conventions. Each unique `app_name` from discovered endpoints becomes
  a tag in the OpenAPI specification.

  ## Tag Generation

  - `"storage"` -> `%{name: "Storage", description: "PrismaticStorage operations"}`
  - `"perimeter"` -> `%{name: "Perimeter", description: "PrismaticPerimeter EASM operations"}`
  - `"labs"` -> `%{name: "Labs", description: "PrismaticLabs sandboxed execution"}`

  ## Custom Descriptions

  Well-known Prismatic modules have curated descriptions. Unknown modules
  receive auto-generated descriptions based on their name.
  """

  alias OpenApiSpex.Tag
  alias PrismaticApi.Discovery.EndpointDef

  @tag_descriptions %{
    "storage" => "PrismaticStorage operations for multi-adapter data persistence. " <>
                  "Includes ETS cache, PostgreSQL, Meilisearch, and KuzuDB backends.",
    "perimeter" => "PrismaticPerimeter External Attack Surface Management (EASM). " <>
                    "Asset discovery, security ratings, and compliance assessment.",
    "labs" => "PrismaticLabs sandboxed code execution environments. " <>
               "Create isolated sessions for safe code evaluation and experimentation.",
    "agents" => "PrismaticAgents multi-agent AI coordination system. " <>
                 "Manage and orchestrate 400+ specialized AI agents.",
    "compliance" => "PrismaticCompliance regulatory compliance operations. " <>
                     "CER, NIS2, ZKB assessments and reporting.",
    "auth" => "PrismaticAuth authentication and authorization. " <>
               "User management, sessions, API tokens, and RBAC.",
    "claude" => "PrismaticClaude AI assistant integration. " <>
                 "Session management, stack-based conversations, and lifecycle hooks.",
    "osint" => "PrismaticOsint open source intelligence operations. " <>
                "27,000+ data sources, multi-engine searches, and entity analysis.",
    "web" => "PrismaticWeb interface operations. " <>
              "Dashboard, LiveView components, and frontend integration.",
    "billing" => "PrismaticBilling payment and subscription management. " <>
                  "Credits, invoices, and payment processing.",
    "safety" => "PrismaticSafety quality and safety monitoring. " <>
                 "Quality gates, autoheal, and evolution tracking.",
    "telemetry" => "PrismaticTelemetry observability and metrics. " <>
                    "Event collection, dashboards, and performance monitoring.",
    "mcp" => "PrismaticMcp Model Context Protocol integration. " <>
              "Tool execution, state management, and Claude Code support.",
    "visitor_intelligence" => "PrismaticVisitorIntelligence (HAWKEYE). " <>
                               "Website visitor tracking and analytics.",
    "core" => "Prismatic core operations. " <>
               "Central coordination and shared functionality."
  }

  @doc """
  Builds a list of OpenAPI tags from endpoint definitions.

  Extracts unique app names and generates tag definitions with
  appropriate descriptions.
  """
  @spec build_tags([EndpointDef.t()]) :: [Tag.t()]
  def build_tags(endpoints) do
    endpoints
    |> extract_app_names()
    |> Enum.sort()
    |> Enum.map(&build_tag/1)
  end

  @doc """
  Builds a single tag for an app name.
  """
  @spec build_tag(String.t()) :: Tag.t()
  def build_tag(app_name) do
    %Tag{
      name: humanize_tag_name(app_name),
      description: get_tag_description(app_name)
    }
  end

  @doc """
  Gets the tag name for an endpoint's app_name.

  Used when assigning tags to individual operations.
  """
  @spec tag_name_for_endpoint(EndpointDef.t()) :: String.t()
  def tag_name_for_endpoint(%EndpointDef{app_name: app_name}) do
    humanize_tag_name(app_name)
  end

  @doc """
  Extracts unique app names from endpoint definitions.
  """
  @spec extract_app_names([EndpointDef.t()]) :: [String.t()]
  def extract_app_names(endpoints) do
    endpoints
    |> Enum.map(& &1.app_name)
    |> Enum.uniq()
  end

  @doc """
  Converts a snake_case app name to a human-readable tag name.

  ## Examples

      iex> humanize_tag_name("storage")
      "Storage"

      iex> humanize_tag_name("visitor_intelligence")
      "Visitor Intelligence"
  """
  @spec humanize_tag_name(String.t()) :: String.t()
  def humanize_tag_name(app_name) do
    app_name
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  @doc """
  Gets the description for an app name.

  Returns a curated description for known modules, or generates
  one for unknown modules.
  """
  @spec get_tag_description(String.t()) :: String.t()
  def get_tag_description(app_name) do
    case Map.get(@tag_descriptions, app_name) do
      nil -> generate_description(app_name)
      description -> description
    end
  end

  # Private functions

  defp generate_description(app_name) do
    module_name = "Prismatic#{Macro.camelize(app_name)}"
    humanized = humanize_tag_name(app_name)
    "#{module_name} #{humanized} operations. Auto-discovered API endpoints."
  end
end
