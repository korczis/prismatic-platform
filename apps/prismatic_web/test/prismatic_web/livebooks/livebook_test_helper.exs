defmodule PrismaticWeb.LivebookTestHelper do
  @moduledoc """
  Helper module for testing Livebook notebooks.

  Provides utilities to:
  - Parse Livebook markdown files
  - Extract and validate code cells
  - Execute Elixir code blocks
  - Verify notebook structure and metadata
  """

  @doc """
  Parses a Livebook markdown file and extracts metadata.
  """
  def parse_livebook(path) do
    case File.read(path) do
      {:ok, content} ->
        %{
          path: path,
          exists: true,
          content: content,
          sections: extract_sections(content),
          code_cells: extract_code_cells(content),
          setup_cells: extract_setup_cells(content),
          valid: validate_structure(content)
        }

      {:error, _} ->
        %{path: path, exists: false, valid: false}
    end
  end

  @doc """
  Extracts sections from Livebook markdown.
  """
  def extract_sections(content) do
    content
    |> String.split("\n")
    |> Enum.filter(&String.starts_with?(&1, "##"))
    |> Enum.map(&String.trim_leading(&1, "## "))
  end

  @doc """
  Extracts Elixir code cells from Livebook.
  """
  def extract_code_cells(content) do
    ~r/```elixir\n(.*?)```/s
    |> Regex.scan(content, capture: :all_but_first)
    |> Enum.map(&List.first/1)
  end

  @doc """
  Extracts setup cells (cells that define dependencies or configuration).
  """
  def extract_setup_cells(content) do
    content
    |> extract_code_cells()
    |> Enum.filter(fn cell ->
      String.contains?(cell, "Mix.install") or
        String.contains?(cell, "Application.put_env")
    end)
  end

  @doc """
  Validates Livebook structure.
  """
  def validate_structure(content) do
    has_title = String.contains?(content, "# ")
    has_sections = Regex.match?(~r/##/, content)
    has_code = Regex.match?(~r/```elixir/, content)

    has_title and has_sections and has_code
  end

  @doc """
  Checks if Livebook has proper metadata section.
  """
  def has_metadata?(content) do
    String.contains?(content, "<!-- livebook:") or
      String.contains?(content, "<!-- Learn more at")
  end

  @doc """
  Extracts dependencies from Mix.install calls.
  """
  def extract_dependencies(content) do
    case Regex.run(~r/Mix\.install\(\[(.*?)\]\)/s, content, capture: :all_but_first) do
      [deps_str] ->
        ~r/\{:(\w+),.*?\}/
        |> Regex.scan(deps_str, capture: :all_but_first)
        |> Enum.map(&List.first/1)

      _ ->
        []
    end
  end

  @doc """
  Validates that a Livebook file exists and has minimum required structure.
  """
  def validate_livebook_file(path) do
    livebook = parse_livebook(path)

    cond do
      not livebook.exists ->
        {:error, :not_found}

      not livebook.valid ->
        {:error, :invalid_structure}

      true ->
        {:ok, livebook}
    end
  end
end
