defmodule PrismaticCzechAutocrawler.L1Pattern.HTMLAnalyzer do
  @moduledoc """
  L1 HTML Structure Analysis for Czech Registry Autocrawler.

  Analyzes HTML documents from Czech registries to extract structural patterns,
  form elements, tables, and metadata. Provides adaptive parsing for different
  registry layouts and responsive design detection.

  ## Features

  - Document structure analysis (forms, tables, lists, paragraphs)
  - CSS class and ID pattern detection
  - Meta tag extraction and analysis
  - Table structure parsing for registry data
  - Form field detection and validation
  - Responsive design detection
  - Performance metrics (parsing time, DOM complexity)

  ## Usage

      {:ok, structure} = HTMLAnalyzer.analyze_structure(html_content)
      %{
        forms: 2,
        tables: 5,
        paragraphs: 12,
        meta_tags: %{...},
        complexity_score: 0.75
      }

  """

  @type html_structure :: %{
          forms: non_neg_integer(),
          tables: non_neg_integer(),
          paragraphs: non_neg_integer(),
          lists: non_neg_integer(),
          images: non_neg_integer(),
          links: non_neg_integer(),
          meta_tags: map(),
          css_classes: [String.t()],
          table_structures: [map()],
          form_fields: [map()],
          complexity_score: float(),
          parsing_time_ms: float()
        }

  @spec analyze_structure(String.t()) :: {:ok, html_structure()} | {:error, term()}
  def analyze_structure(html_content) when is_binary(html_content) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Parse HTML with Floki
      {:ok, document} = Floki.parse_document(html_content)

      structure = %{
        forms: count_elements(document, "form"),
        tables: count_elements(document, "table"),
        paragraphs: count_elements(document, "p"),
        lists: count_elements(document, "ul") + count_elements(document, "ol"),
        images: count_elements(document, "img"),
        links: count_elements(document, "a"),
        meta_tags: extract_meta_tags(document),
        css_classes: extract_css_classes(document),
        table_structures: analyze_tables(document),
        form_fields: analyze_forms(document),
        complexity_score: calculate_complexity_score(document),
        parsing_time_ms: System.monotonic_time(:millisecond) - start_time
      }

      {:ok, structure}
    rescue
      error ->
        {:error, {:html_parsing_failed, error}}
    end
  end

  def analyze_structure(_), do: {:error, :invalid_input}

  @spec extract_registry_data(String.t()) :: {:ok, map()} | {:error, term()}
  def extract_registry_data(html_content) when is_binary(html_content) do
    try do
      {:ok, document} = Floki.parse_document(html_content)

      data = %{
        company_name: extract_company_name(document),
        ico: extract_ico_from_html(document),
        dic: extract_dic_from_html(document),
        address: extract_address(document),
        legal_form: extract_legal_form(document),
        registration_date: extract_registration_date(document),
        business_activities: extract_business_activities(document)
      }

      {:ok, data}
    rescue
      error ->
        {:error, {:data_extraction_failed, error}}
    end
  end

  @spec detect_registry_type(String.t()) :: {:ok, atom()} | {:error, term()}
  def detect_registry_type(html_content) when is_binary(html_content) do
    cond do
      String.contains?(html_content, "ares.gov.cz") or
          String.contains?(html_content, "Administrative Register of Economic Subjects") ->
        {:ok, :ares}

      String.contains?(html_content, "or.justice.cz") or
          String.contains?(html_content, "Obchodní rejstřík") ->
        {:ok, :justice}

      String.contains?(html_content, "nahlizeni.cuzk.cz") or
          String.contains?(html_content, "Katastr nemovitostí") ->
        {:ok, :cuzk}

      true ->
        {:ok, :unknown}
    end
  end

  ## Private Functions

  @spec count_elements(Floki.html_tree(), String.t()) :: non_neg_integer()
  defp count_elements(document, tag) do
    document
    |> Floki.find(tag)
    |> length()
  end

  @spec extract_meta_tags(Floki.html_tree()) :: map()
  defp extract_meta_tags(document) do
    document
    |> Floki.find("meta")
    |> Enum.reduce(%{}, fn meta_tag, acc ->
      case meta_tag do
        {"meta", attrs, _} ->
          name = get_attribute(attrs, "name") || get_attribute(attrs, "property")
          content = get_attribute(attrs, "content")
          if name && content, do: Map.put(acc, name, content), else: acc

        _ ->
          acc
      end
    end)
  end

  @spec extract_css_classes(Floki.html_tree()) :: [String.t()]
  defp extract_css_classes(document) do
    document
    |> Floki.find("[class]")
    |> Enum.flat_map(fn {_tag, attrs, _content} ->
      case get_attribute(attrs, "class") do
        nil -> []
        classes -> String.split(classes, ~r/\s+/)
      end
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  @spec analyze_tables(Floki.html_tree()) :: [map()]
  defp analyze_tables(document) do
    document
    |> Floki.find("table")
    |> Enum.map(fn table ->
      rows = count_elements([table], "tr")
      cols = estimate_columns([table])

      %{
        rows: rows,
        columns: cols,
        has_header: has_table_header?([table]),
        css_classes: extract_table_classes([table])
      }
    end)
  end

  @spec analyze_forms(Floki.html_tree()) :: [map()]
  defp analyze_forms(document) do
    document
    |> Floki.find("form")
    |> Enum.map(fn form ->
      %{
        action: get_form_attribute([form], "action"),
        method: get_form_attribute([form], "method") || "get",
        input_count: count_elements([form], "input"),
        select_count: count_elements([form], "select"),
        textarea_count: count_elements([form], "textarea"),
        button_count: count_elements([form], "button")
      }
    end)
  end

  @spec calculate_complexity_score(Floki.html_tree()) :: float()
  defp calculate_complexity_score(document) do
    element_count = count_all_elements(document)
    nesting_depth = calculate_max_nesting_depth(document)

    # Normalize complexity score between 0.0 and 1.0
    base_score = :math.log(element_count + 1) / 10 + nesting_depth / 20
    min(base_score, 1.0)
  end

  @spec extract_company_name(Floki.html_tree()) :: String.t() | nil
  defp extract_company_name(document) do
    # Try multiple selectors for company name
    selectors = [
      "h1",
      "h2",
      ".company-name",
      ".firm-name",
      "[data-field='name']",
      ".main-title"
    ]

    Enum.find_value(selectors, fn selector ->
      case Floki.find(document, selector) |> List.first() do
        {_tag, _attrs, content} when is_list(content) ->
          content |> List.first() |> to_string() |> String.trim()

        _ ->
          nil
      end
    end)
  end

  @spec extract_ico_from_html(Floki.html_tree()) :: String.t() | nil
  defp extract_ico_from_html(document) do
    # Look for IČO patterns in text content
    text_content = Floki.text(document)

    case Regex.run(~r/IČO?[:\s]*(\d{8})/, text_content) do
      [_, ico] -> ico
      _ -> nil
    end
  end

  @spec extract_dic_from_html(Floki.html_tree()) :: String.t() | nil
  defp extract_dic_from_html(document) do
    # Look for DIČ patterns in text content
    text_content = Floki.text(document)

    case Regex.run(~r/DIČ[:\s]*(CZ\d{8,11})/, text_content) do
      [_, dic] -> dic
      _ -> nil
    end
  end

  @spec extract_address(Floki.html_tree()) :: String.t() | nil
  defp extract_address(document) do
    # Try multiple selectors for address
    selectors = [
      ".address",
      ".location",
      "[data-field='address']",
      ".contact-info",
      ".company-address"
    ]

    Enum.find_value(selectors, fn selector ->
      case Floki.find(document, selector) |> List.first() do
        {_tag, _attrs, content} when is_list(content) ->
          Floki.text([{nil, [], content}]) |> String.trim()

        _ ->
          nil
      end
    end)
  end

  @spec extract_legal_form(Floki.html_tree()) :: String.t() | nil
  defp extract_legal_form(document) do
    text_content = Floki.text(document)

    legal_forms = ["s.r.o.", "a.s.", "v.o.s.", "k.s.", "družstvo", "o.p.s."]

    Enum.find(legal_forms, fn form ->
      String.contains?(String.downcase(text_content), form)
    end)
  end

  @spec extract_registration_date(Floki.html_tree()) :: String.t() | nil
  defp extract_registration_date(document) do
    text_content = Floki.text(document)

    # Czech date patterns
    case Regex.run(~r/(\d{1,2}\.\s?\d{1,2}\.\s?\d{4})/, text_content) do
      [_, date] -> date
      _ -> nil
    end
  end

  @spec extract_business_activities(Floki.html_tree()) :: [String.t()]
  defp extract_business_activities(document) do
    # Look for NACE codes or activity descriptions
    text_content = Floki.text(document)

    # Simple implementation - could be enhanced with NACE code recognition
    if String.contains?(text_content, "NACE") do
      Regex.scan(~r/\d{5}/, text_content) |> Enum.map(&List.first/1)
    else
      []
    end
  end

  # Helper functions

  defp get_attribute(attrs, name) do
    case Enum.find(attrs, fn {attr_name, _} -> attr_name == name end) do
      {_, value} -> value
      _ -> nil
    end
  end

  defp estimate_columns([{_tag, _attrs, content}]) do
    case Floki.find([{nil, [], content}], "tr") |> List.first() do
      {_tag, _attrs, row_content} ->
        count_elements([{nil, [], row_content}], "td") +
          count_elements([{nil, [], row_content}], "th")

      _ ->
        0
    end
  end

  defp has_table_header?([{_tag, _attrs, content}]) do
    count_elements([{nil, [], content}], "th") > 0
  end

  defp extract_table_classes([{_tag, attrs, _content}]) do
    case get_attribute(attrs, "class") do
      nil -> []
      classes -> String.split(classes, ~r/\s+/)
    end
  end

  defp get_form_attribute([{_tag, attrs, _content}], attr_name) do
    get_attribute(attrs, attr_name)
  end

  defp count_all_elements(document) do
    Floki.traverse_and_update(document, 0, fn element, acc ->
      {element, acc + 1}
    end)
    |> elem(1)
  end

  defp calculate_max_nesting_depth(document) do
    # Simplified depth calculation
    calculate_depth(document, 0)
  end

  defp calculate_depth([], depth), do: depth

  defp calculate_depth([{_tag, _attrs, content} | rest], depth) when is_list(content) do
    child_depth = calculate_depth(content, depth + 1)
    sibling_depth = calculate_depth(rest, depth)
    max(child_depth, sibling_depth)
  end

  defp calculate_depth([_text | rest], depth) do
    calculate_depth(rest, depth)
  end
end
