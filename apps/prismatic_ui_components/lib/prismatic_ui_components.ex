defmodule PrismaticUiComponents do
  @moduledoc """
  Prismatic UI Components Library

  Production-ready React, Vue, and Web Components for building sophisticated
  intelligence dashboards. This module provides the main API for generating
  and managing UI components across different frameworks.

  ## Features

  - **Framework Agnostic**: Support for React, Vue.js, and Web Components
  - **Intelligence Dashboard Components**: Pre-built components for security analysis
  - **OSINT Visualization**: Components for threat intelligence data display
  - **Risk Assessment**: Interactive charts and graphs for risk analysis
  - **Network Analysis**: D3.js-powered visualizations for entity relationships

  ## Component Categories

  - Security Rating Components: `SecurityRatingCard`, `RiskMeter`, `ComplianceScorecard`
  - OSINT Data Components: `IntelligenceGrid`, `ThreatFeedList`, `DomainAnalysisPanel`
  - Risk Visualization: `RiskHeatmap`, `ThreatTimeline`, `VulnerabilityChart`
  - Network Analysis: `EntityGraph`, `RelationshipMap`, `AttackPathVisualizer`

  ## Quick Start

      # Generate React components
      PrismaticUiComponents.generate_react_library("/path/to/output")

      # Generate Vue components
      PrismaticUiComponents.generate_vue_library("/path/to/output")

      # Generate Web Components
      PrismaticUiComponents.generate_web_components("/path/to/output")

  """

  alias PrismaticUiComponents.{ComponentRegistry, CodeGenerator, AssetManager}

  @doc """
  Get all available component definitions.
  """
  @spec list_components() :: [map()]
  def list_components do
    ComponentRegistry.list_all()
  end

  @doc """
  Get a specific component definition by name.
  """
  @spec get_component(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_component(name) do
    ComponentRegistry.get(name)
  end

  @doc """
  Generate complete React component library.
  """
  @spec generate_react_library(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def generate_react_library(output_path, options \\ %{}) do
    with {:ok, components} <- ComponentRegistry.list_by_framework("react"),
         {:ok, generated_path} <- CodeGenerator.generate_react_library(components, output_path, options) do
      {:ok, generated_path}
    end
  end

  @doc """
  Generate complete Vue.js component library.
  """
  @spec generate_vue_library(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def generate_vue_library(output_path, options \\ %{}) do
    with {:ok, components} <- ComponentRegistry.list_by_framework("vue"),
         {:ok, generated_path} <- CodeGenerator.generate_vue_library(components, output_path, options) do
      {:ok, generated_path}
    end
  end

  @doc """
  Generate complete Web Components library.
  """
  @spec generate_web_components(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def generate_web_components(output_path, options \\ %{}) do
    with {:ok, components} <- ComponentRegistry.list_by_framework("web"),
         {:ok, generated_path} <- CodeGenerator.generate_web_components(components, output_path, options) do
      {:ok, generated_path}
    end
  end

  @doc """
  Generate component for specific framework and name.
  """
  @spec generate_component(String.t(), String.t(), String.t(), map()) ::
          {:ok, String.t()} | {:error, term()}
  def generate_component(framework, name, output_path, options \\ %{}) do
    with {:ok, component} <- ComponentRegistry.get(name),
         {:ok, generated_path} <-
           CodeGenerator.generate_single_component(framework, component, output_path, options) do
      {:ok, generated_path}
    end
  end

  @doc """
  Get component TypeScript definitions.
  """
  @spec get_typescript_definitions(String.t()) :: {:ok, String.t()} | {:error, :not_found}
  def get_typescript_definitions(name) do
    with {:ok, component} <- ComponentRegistry.get(name) do
      {:ok, CodeGenerator.generate_typescript_definitions(component)}
    end
  end

  @doc """
  Get component CSS styles.
  """
  @spec get_component_styles(String.t()) :: {:ok, String.t()} | {:error, :not_found}
  def get_component_styles(name) do
    with {:ok, component} <- ComponentRegistry.get(name) do
      {:ok, AssetManager.generate_component_styles(component)}
    end
  end

  @doc """
  Package all components as npm packages.
  """
  @spec package_npm_libraries(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def package_npm_libraries(output_path) do
    with {:ok, react_path} <- generate_react_library(Path.join(output_path, "react")),
         {:ok, vue_path} <- generate_vue_library(Path.join(output_path, "vue")),
         {:ok, web_path} <- generate_web_components(Path.join(output_path, "web")),
         {:ok, packages} <- AssetManager.create_npm_packages([react_path, vue_path, web_path]) do
      {:ok, packages}
    end
  end

  @doc """
  Get library version information.
  """
  @spec version_info() :: map()
  def version_info do
    %{
      version: "0.6.0",
      library_name: "Prismatic UI Components",
      frameworks_supported: ["React", "Vue.js", "Web Components"],
      component_count: length(list_components()),
      license: "MIT",
      repository: "https://github.com/prismatic-platform/prismatic-ui-components"
    }
  end
end