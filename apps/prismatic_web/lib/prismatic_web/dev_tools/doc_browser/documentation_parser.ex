defmodule PrismaticWeb.DevTools.DocBrowser.DocumentationParser do
  @moduledoc """
  Parses and processes documentation content for the documentation browser.
  """

  require Logger

  @doc """
  Parse HTML documentation file and extract structured information.
  """
  @spec parse_html_doc(String.t()) :: {:ok, map()} | {:error, term()}
  def parse_html_doc(file_path) when is_binary(file_path) do
    if File.exists?(file_path) do
      content = File.read!(file_path)
      parsed = parse_html_content(content)
      {:ok, parsed}
    else
      {:error, :file_not_found}
    end
  rescue
    error ->
      Logger.warning("[DocParser] Failed to parse HTML doc #{file_path}: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Parse markdown documentation content.
  """
  @spec parse_markdown(String.t()) :: {:ok, String.t()} | {:error, term()}
  def parse_markdown(content) when is_binary(content) do
    case Earmark.as_html(content) do
      {:ok, html, _messages} -> {:ok, html}
      {:error, _html, messages} -> {:error, {:earmark_error, messages}}
    end
  rescue
    error ->
      Logger.warning("[DocParser] Failed to parse markdown: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Extract documentation sections from module documentation.
  """
  @spec extract_doc_sections(String.t()) :: [%{type: atom(), title: String.t(), content: String.t()}]
  def extract_doc_sections(doc_content) when is_binary(doc_content) do
    doc_content
    |> String.split(~r/\n## /)
    |> Enum.with_index()
    |> Enum.map(fn {section, index} ->
      if index == 0 do
        %{type: :overview, title: "Overview", content: String.trim(section)}
      else
        case String.split(section, "\n", parts: 2) do
          [title] ->
            %{type: :section, title: String.trim(title), content: ""}

          [title, content] ->
            %{type: :section, title: String.trim(title), content: String.trim(content)}
        end
      end
    end)
    |> Enum.filter(fn section -> section.content != "" or section.type == :overview end)
  end

  @doc """
  Extract code examples from documentation content.
  """
  @spec extract_code_examples(String.t()) :: [%{language: String.t(), code: String.t()}]
  def extract_code_examples(content) when is_binary(content) do
    ~r/```(\w+)?\n(.*?)```/s
    |> Regex.scan(content)
    |> Enum.map(fn
      [_full, "", code] -> %{language: "elixir", code: String.trim(code)}
      [_full, lang, code] -> %{language: String.trim(lang), code: String.trim(code)}
    end)
  end

  @doc """
  Generate search index from documentation content.
  """
  @spec generate_search_index(String.t(), map()) :: %{keywords: [String.t()], weight: integer()}
  def generate_search_index(content, metadata \\ %{}) do
    keywords =
      content
      |> String.downcase()
      |> String.replace(~r/[^\w\s]/, " ")
      |> String.split()
      |> Enum.filter(&(String.length(&1) > 2))
      |> Enum.uniq()
      # Limit keywords
      |> Enum.take(50)

    weight = calculate_content_weight(content, metadata)

    %{keywords: keywords, weight: weight}
  end

  @doc """
  Clean and sanitize HTML content for display.
  """
  @spec sanitize_html(String.t()) :: String.t()
  def sanitize_html(html_content) when is_binary(html_content) do
    # Basic HTML sanitization - remove script tags and dangerous attributes
    html_content
    |> String.replace(~r/<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>/mi, "")
    |> String.replace(~r/on\w+\s*=\s*"[^"]*"/i, "")
    |> String.replace(~r/javascript:/i, "")
    |> String.replace(~r/<iframe\b[^>]*>.*?<\/iframe>/mi, "")
    |> String.replace(~r/<object\b[^>]*>.*?<\/object>/mi, "")
    |> String.replace(~r/<embed\b[^>]*>/i, "")
  end

  # Private functions

  defp parse_html_content(html_content) do
    %{
      title: extract_title(html_content),
      sections: extract_html_sections(html_content),
      code_examples: extract_code_examples(html_content),
      module_info: extract_module_info(html_content)
    }
  end

  defp extract_title(html_content) do
    case Regex.run(~r/<title>(.*?)<\/title>/i, html_content) do
      [_full, title] -> String.trim(title)
      nil -> "Untitled"
    end
  end

  defp extract_html_sections(html_content) do
    ~r/<h[1-6][^>]*>(.*?)<\/h[1-6]>/i
    |> Regex.scan(html_content)
    |> Enum.map(fn [_full, heading] ->
      clean_heading = heading |> strip_html_tags() |> String.trim()
      %{type: :heading, title: clean_heading, content: clean_heading}
    end)
  end

  defp extract_module_info(html_content) do
    %{
      functions: extract_functions_from_html(html_content),
      types: extract_types_from_html(html_content),
      callbacks: extract_callbacks_from_html(html_content)
    }
  end

  defp extract_functions_from_html(html_content) do
    ~r/id="([a-z_]+\/\d+)"/
    |> Regex.scan(html_content)
    |> Enum.map(fn [_full, func_id] -> func_id end)
    |> Enum.uniq()
  end

  defp extract_types_from_html(html_content) do
    ~r/id="t:([a-z_]+\/\d+)"/
    |> Regex.scan(html_content)
    |> Enum.map(fn [_full, type_id] -> type_id end)
    |> Enum.uniq()
  end

  defp extract_callbacks_from_html(html_content) do
    ~r/id="c:([a-z_]+\/\d+)"/
    |> Regex.scan(html_content)
    |> Enum.map(fn [_full, callback_id] -> callback_id end)
    |> Enum.uniq()
  end

  defp strip_html_tags(content) do
    content
    |> String.replace(~r/<[^>]+>/, "")
    |> String.replace("&nbsp;", " ")
    |> String.replace("&amp;", "&")
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&quot;", "\"")
  end

  defp calculate_content_weight(content, metadata) do
    base_weight = String.length(content)

    # Bonus weight for certain content types
    bonus_weight =
      cond do
        Map.get(metadata, :type) == :module -> 100
        Map.get(metadata, :type) == :function -> 50
        String.contains?(content, "@doc") -> 25
        String.contains?(content, "## Examples") -> 25
        true -> 0
      end

    base_weight + bonus_weight
  end
end
