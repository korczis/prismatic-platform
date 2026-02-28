defmodule PrismaticCodeComponents do
  @moduledoc """
  Prismatic Code Components - Universal Syntax Highlighting System

  This module provides unified syntax highlighting components that work across
  both static sites (Zola) and dynamic Phoenix LiveView applications.

  ## Features

  - Unified Prism.js integration
  - Copy-to-clipboard with enhanced features
  - Hot-swappable themes (GitHub Dark, Prismatic Purple, High Contrast)
  - Line numbers and line highlighting
  - Mobile-optimized touch interactions
  - Language badges and validation
  - Progressive enhancement (works without JavaScript)

  ## Basic Usage

  ```elixir
  <.prismatic_code_block
    language="elixir"
    code={@generated_code}
    theme="github-dark"
    features={[:copy, :line_numbers, :badge]}
  />
  ```

  ## Theme Support

  - `"github-dark"` - GitHub Dark theme (default)
  - `"prismatic-purple"` - Prismatic brand theme
  - `"high-contrast"` - WCAG compliant high contrast theme
  - `"github-light"` - GitHub Light theme

  ## Performance

  - Bundle size optimized (60%+ reduction from 411KB to <100KB)
  - Lazy loading of language definitions
  - Progressive enhancement approach
  - Zero runtime overhead for server-side rendering
  """

  @doc """
  Returns the version of PrismaticCodeComponents.
  """
  def version do
    Application.spec(:prismatic_code_components, :vsn)
    |> to_string()
  end

  @doc """
  Returns supported themes for syntax highlighting.
  """
  def supported_themes do
    ["github-dark", "prismatic-purple", "high-contrast", "github-light"]
  end

  @doc """
  Returns supported features for code blocks.
  """
  def supported_features do
    [:copy, :line_numbers, :badge, :highlight_lines, :theme_selector]
  end

  @doc """
  Validates a language identifier for syntax highlighting.
  """
  def validate_language(language) when is_binary(language) do
    # Common programming languages supported by Prism.js
    supported_languages = [
      "elixir", "typescript", "javascript", "python", "go", "rust",
      "bash", "shell", "sh", "zsh", "console",
      "html", "css", "scss", "sass", "less",
      "json", "yaml", "yml", "toml", "xml",
      "markdown", "md", "sql", "postgresql",
      "docker", "dockerfile", "nginx",
      "lean", "lean4", "prolog", "plaintext"
    ]

    normalized = String.downcase(String.trim(language))

    if normalized in supported_languages do
      {:ok, normalized}
    else
      {:error, "Unsupported language: #{language}"}
    end
  end

  def validate_language(_), do: {:error, "Language must be a string"}

  @doc """
  Validates theme selection.
  """
  def validate_theme(theme) when is_binary(theme) do
    if theme in supported_themes() do
      {:ok, theme}
    else
      {:error, "Unsupported theme: #{theme}. Supported themes: #{Enum.join(supported_themes(), ", ")}"}
    end
  end

  def validate_theme(_), do: {:error, "Theme must be a string"}

  @doc """
  Validates feature list for code blocks.
  """
  def validate_features(features) when is_list(features) do
    supported = supported_features()

    case Enum.reject(features, &(&1 in supported)) do
      [] -> {:ok, features}
      invalid -> {:error, "Unsupported features: #{inspect(invalid)}. Supported: #{inspect(supported)}"}
    end
  end

  def validate_features(_), do: {:error, "Features must be a list of atoms"}
end