defmodule Prismatic.OSINT.CzechLegal.Clients.CommercialRegister.Parser do
  @moduledoc """
  Pure parser for the public register pages served by `or.justice.cz`.

  Two page kinds are understood, both built against captured live HTML
  (`apps/prismatic/test/fixtures/or_justice/`):

    * the subject search result list (`rejstrik-$firma?ico=…` / `?nazev=…`),
    * the current extract (`rejstrik-firma.vysledky?subjektId=…&typ=PLATNY`).

  ## Confirmed empty versus unreadable

  A search page is only reported as `{:ok, []}` when the register itself says
  so: the `#SearchResults` container is present and its heading reads
  `Počet nalezených subjektů: 0`. A page without that container (the site
  re-renders the bare form for a query it refuses), a page whose stated count
  disagrees with the rows found, or a row that carries no `subjektId` is an
  `{:error, {:unexpected_page, reason}}`. "Could not read the register" is
  never reported as "not in the register".

  ## No invented values

  A field that the page does not carry is `nil` (or `[]` for a list). Nothing
  is defaulted, guessed, or generated.
  """

  @search_container "#SearchResults"
  @result_row "#SearchResults .search-results li.result"
  @extract_container ".vypis-c"

  @months %{
    "ledna" => 1,
    "února" => 2,
    "března" => 3,
    "dubna" => 4,
    "května" => 5,
    "června" => 6,
    "července" => 7,
    "srpna" => 8,
    "září" => 9,
    "října" => 10,
    "listopadu" => 11,
    "prosince" => 12
  }

  @typedoc "Why a page could not be read as a register answer."
  @type page_error ::
          {:unexpected_page, term()}
          | {:parse_error, term()}

  @typedoc "One row of the subject search result list."
  @type search_hit :: %{
          subjekt_id: String.t(),
          company_name: String.t(),
          ico: String.t() | nil,
          file_reference: String.t() | nil,
          file_number: String.t() | nil,
          registration_court: String.t() | nil,
          registration_date: Date.t() | nil,
          registered_office: String.t() | nil,
          subject_state: String.t() | nil,
          struck_off: boolean(),
          has_current_extract: boolean()
        }

  @typedoc "Search result list plus what the page states about its own size."
  @type search_page :: %{
          hits: [search_hit()],
          stated_count: non_neg_integer() | nil,
          truncated: boolean()
        }

  @typedoc "One labelled entry of an extract, with its nested entries."
  @type section :: %{
          label: String.t() | nil,
          value: String.t() | nil,
          children: [section()]
        }

  # ---------------------------------------------------------------------------
  # Search result list
  # ---------------------------------------------------------------------------

  @doc """
  Parses a subject search result page.

  Returns the hits together with the count the page states, so a caller can
  tell a complete list from one the register cut off ("prvních 50").
  """
  @spec parse_search_page(binary()) :: {:ok, search_page()} | {:error, page_error()}
  def parse_search_page(html) when is_binary(html) do
    with {:ok, document} <- parse_document(html),
         {:ok, container} <- find_search_container(document),
         {:ok, stated} <- stated_count(container),
         {:ok, hits} <- parse_rows(Floki.find(document, @result_row)) do
      check_count(stated, hits)
    end
  end

  @doc """
  Parses a subject search result page into the list of hits.

  `{:ok, []}` means the register answered and reported zero subjects.
  """
  @spec parse_search_results(binary()) :: {:ok, [search_hit()]} | {:error, page_error()}
  def parse_search_results(html) when is_binary(html) do
    with {:ok, page} <- parse_search_page(html), do: {:ok, page.hits}
  end

  defp find_search_container(document) do
    case Floki.find(document, @search_container) do
      [container | _] -> {:ok, container}
      [] -> {:error, {:unexpected_page, :no_result_container}}
    end
  end

  # The heading reads "Počet nalezených subjektů: <span>N</span>" where N is a
  # number, or "prvních 50" when the register cut the list off.
  defp stated_count(container) do
    text =
      container
      |> Floki.find(".section-h h2 span")
      |> List.first()
      |> node_text()

    cond do
      is_nil(text) ->
        {:error, {:unexpected_page, :no_result_count}}

      Regex.match?(~r/^\d+$/, text) ->
        {:ok, {:exact, String.to_integer(text)}}

      match = Regex.run(~r/^prvních\s+(\d+)$/u, text) ->
        {:ok, {:first, match |> List.last() |> String.to_integer()}}

      true ->
        {:error, {:unexpected_page, {:unreadable_result_count, text}}}
    end
  end

  defp check_count({:exact, count}, hits) when length(hits) == count do
    {:ok, %{hits: hits, stated_count: count, truncated: false}}
  end

  defp check_count({:first, count}, hits) when length(hits) == count do
    {:ok, %{hits: hits, stated_count: nil, truncated: true}}
  end

  defp check_count({_kind, count}, hits) do
    {:error, {:unexpected_page, {:result_count_mismatch, stated: count, parsed: length(hits)}}}
  end

  defp parse_rows(rows) do
    rows
    |> Enum.with_index(1)
    |> Enum.reduce_while({:ok, []}, fn {row, index}, {:ok, acc} ->
      case parse_row(row) do
        {:ok, hit} ->
          {:cont, {:ok, [hit | acc]}}

        {:error, reason} ->
          {:halt, {:error, {:unexpected_page, {:unreadable_result, index, reason}}}}
      end
    end)
    |> case do
      {:ok, hits} -> {:ok, Enum.reverse(hits)}
      {:error, _reason} = error -> error
    end
  end

  defp parse_row(row) do
    fields = row_fields(row)
    links = row |> Floki.find("ul.result-links a") |> Floki.attribute("href")
    name_cell = Map.get(fields, "Název subjektu")
    state_node = name_cell && name_cell |> Floki.find(".subject-state") |> List.first()

    name =
      name_cell && name_cell |> Floki.find("strong") |> List.first() |> node_text()

    with {:ok, subjekt_id} <- subjekt_id(links),
         {:ok, company_name} <- required(name, :no_subject_name) do
      file_reference = fields |> Map.get("Spisová značka") |> node_text()
      {file_number, court} = split_file_reference(file_reference)

      {:ok,
       %{
         subjekt_id: subjekt_id,
         company_name: company_name,
         ico: fields |> Map.get("IČO") |> node_text() |> digits(),
         file_reference: file_reference,
         file_number: file_number,
         registration_court: court,
         registration_date: fields |> Map.get("Den zápisu") |> node_text() |> parse_date(),
         registered_office: fields |> Map.get("Sídlo") |> node_text(),
         subject_state: node_text(state_node),
         struck_off: has_class?(state_node, "vymazano"),
         has_current_extract: Enum.any?(links, &String.contains?(&1, "typ=PLATNY"))
       }}
    end
  end

  # Each result is a table of `<th>label:</th><td>value</td>` pairs, two per row.
  defp row_fields(row) do
    row
    |> Floki.find("table.result-details tr")
    |> Enum.flat_map(fn {_tag, _attrs, cells} -> pair_cells(element_children(cells)) end)
    |> Map.new()
  end

  defp pair_cells([{"th", _, _} = th, {"td", _, _} = td | rest]) do
    case node_text(th) do
      nil -> pair_cells(rest)
      label -> [{String.trim_trailing(label, ":"), td} | pair_cells(rest)]
    end
  end

  defp pair_cells([_other | rest]), do: pair_cells(rest)
  defp pair_cells([]), do: []

  defp subjekt_id(links) do
    links
    |> Enum.find_value(fn href ->
      case Regex.run(~r/[?&]subjektId=(\d+)/, href) do
        [_, id] -> id
        nil -> nil
      end
    end)
    |> required(:no_subjekt_id)
  end

  defp required(nil, reason), do: {:error, reason}
  defp required(value, _reason), do: {:ok, value}

  # ---------------------------------------------------------------------------
  # Extract (výpis)
  # ---------------------------------------------------------------------------

  @doc """
  Parses a current extract (`typ=PLATNY`) into the fields it carries.

  The full labelled tree is returned under `:sections`, so anything the
  typed fields do not cover is still available verbatim.
  """
  @spec parse_extract(binary()) :: {:ok, map()} | {:error, page_error()}
  def parse_extract(html) when is_binary(html) do
    with {:ok, document} <- parse_document(html),
         {:ok, container} <- find_extract_container(document),
         {:ok, sections} <- extract_sections(container) do
      {:ok, extract_fields(sections)}
    end
  end

  defp find_extract_container(document) do
    case Floki.find(document, @extract_container) do
      [container | _] ->
        {:ok, container}

      [] ->
        heading = document |> Floki.find("#page-c h1") |> List.first() |> node_text()

        case heading do
          "Nenalezeno" -> {:error, {:unexpected_page, :invalid_subjekt_id}}
          _other -> {:error, {:unexpected_page, :no_extract_container}}
        end
    end
  end

  defp extract_sections({_tag, _attrs, children}) do
    case collect(children, %{labels: [], values: [], children: []}) do
      %{children: [root | rest]} ->
        # The page nests every entry under the first one (the registration date).
        {:ok, [%{root | children: []} | root.children] ++ rest}

      %{children: []} ->
        {:error, {:unexpected_page, :empty_extract}}
    end
  end

  # Walks the markup. Every `.aunp-content` element is one entry; its label is
  # the `.vr-hlavicka` text and its value the `.div-cell` that holds no label.
  # Entries nest through `.vr-child > .aunp-content`.
  defp collect(nodes, acc) when is_list(nodes), do: Enum.reduce(nodes, acc, &collect/2)

  defp collect({_tag, _attrs, children} = node, acc) do
    cond do
      has_class?(node, "aunp-content") ->
        entry = collect(children, %{labels: [], values: [], children: []})
        %{acc | children: acc.children ++ non_empty(to_section(entry))}

      has_class?(node, "vr-hlavicka") ->
        %{acc | labels: acc.labels ++ List.wrap(node_text(node))}

      has_class?(node, "div-cell") and Floki.find(children, ".vr-hlavicka") == [] ->
        %{acc | values: acc.values ++ List.wrap(node_text(node))}

      true ->
        collect(children, acc)
    end
  end

  defp collect(_text_or_comment, acc), do: acc

  defp to_section(%{labels: labels, values: values, children: children}) do
    %{
      label: labels |> Enum.join(" ") |> String.trim_trailing(":") |> blank_to_nil(),
      value: values |> Enum.join(" ") |> blank_to_nil(),
      children: children
    }
  end

  # The page carries structural `.aunp-content` wrappers with nothing in them.
  defp non_empty(%{label: nil, value: nil, children: []}), do: []
  defp non_empty(section), do: [section]

  defp extract_fields(sections) do
    file_reference = value_of(sections, ["Spisová značka"])
    {file_number, court} = split_file_reference(file_reference)
    capital_text = value_of(sections, ["Základní kapitál"])
    {capital, currency} = parse_money(capital_text)

    %{
      company_name: value_of(sections, ["Obchodní firma", "Název"]),
      ico: sections |> value_of(["Identifikační číslo"]) |> digits(),
      legal_form: value_of(sections, ["Právní forma"]),
      registration_date:
        sections
        |> value_of(["Datum vzniku a zápisu", "Datum zápisu", "Datum vzniku"])
        |> parse_date(),
      file_reference: file_reference,
      file_number: file_number,
      registration_court: court,
      registered_office: value_of(sections, ["Sídlo"]),
      business_activities: business_activities(sections),
      share_capital: capital,
      share_capital_currency: currency,
      share_capital_text: capital_text,
      statutory_body: body(sections, "Statutární orgán"),
      supervisory_board: body(sections, "Dozorčí rada"),
      shareholders: shareholders(sections),
      sections: sections
    }
  end

  defp value_of(sections, labels) do
    Enum.find_value(labels, fn label ->
      Enum.find_value(sections, fn section -> section.label == label && section.value end)
    end)
  end

  defp sections_starting_with(sections, prefix) do
    Enum.filter(sections, fn section ->
      is_binary(section.label) and String.starts_with?(section.label, prefix)
    end)
  end

  defp business_activities(sections) do
    (sections_starting_with(sections, "Předmět podnikání") ++
       sections_starting_with(sections, "Předmět činnosti"))
    |> Enum.flat_map(fn section -> [section.value | Enum.map(section.children, & &1.value)] end)
    |> Enum.reject(&is_nil/1)
  end

  # A body ("Statutární orgán - představenstvo", "Dozorčí rada") lists its
  # members as labelled children next to "Počet členů" and "Způsob jednání".
  defp body(sections, prefix) do
    case sections_starting_with(sections, prefix) do
      [] ->
        nil

      [section | _] ->
        {facts, members} =
          Enum.split_with(section.children, &(&1.label in ["Počet členů", "Způsob jednání"]))

        %{
          name: section.label,
          members: members |> Enum.reject(&is_nil(&1.value)) |> Enum.map(&member/1),
          member_count: facts |> value_of(["Počet členů"]) |> parse_integer(),
          acting: value_of(facts, ["Způsob jednání"])
        }
    end
  end

  defp member(%{label: role, value: text}) do
    %{
      role: role,
      name: party_name(text),
      birth_date: text |> capture(~r/dat\. nar\. (\d{1,2}\. \p{L}+ \d{4})/u) |> parse_date(),
      since:
        (capture(text, ~r/Den vzniku funkce: (\d{1,2}\. \p{L}+ \d{4})/u) ||
           capture(text, ~r/Den vzniku členství: (\d{1,2}\. \p{L}+ \d{4})/u))
        |> parse_date(),
      text: text
    }
  end

  defp shareholders(sections) do
    ["Společníci", "Jediný akcionář", "Jediný společník", "Akcionář"]
    |> Enum.flat_map(fn label -> Enum.filter(sections, &(&1.label == label)) end)
    |> Enum.flat_map(fn section ->
      section.children
      |> Enum.reject(&is_nil(&1.value))
      |> Enum.map(&shareholder(&1, section.label))
    end)
  end

  defp shareholder(%{label: label, value: text, children: children}, parent_label) do
    share_text = value_of(children, ["Podíl"])

    %{
      role: label || parent_label,
      name: party_name(text),
      ico: text |> capture(~r/IČ: (\d{3} ?\d{2} ?\d{3})/u) |> digits(),
      share_text: share_text,
      share_percent:
        share_text |> capture(~r/Obchodní podíl: (\d+(?:[.,]\d+)?)\s*%/u) |> parse_decimal(),
      text: text
    }
  end

  # A natural person reads "NAME, dat. nar. …", a legal entity "NAME, IČ: …".
  defp party_name(text) do
    capture(text, ~r/^(.+?), (?:dat\. nar\.|IČ:)/u)
  end

  # ---------------------------------------------------------------------------
  # Shared helpers
  # ---------------------------------------------------------------------------

  defp parse_document(html) do
    case Floki.parse_document(html) do
      {:ok, document} -> {:ok, document}
      {:error, reason} -> {:error, {:parse_error, reason}}
    end
  end

  # "B 29579 vedená u Městského soudu v Praze" -> {"B 29579", "Městský soud v Praze"}
  defp split_file_reference(nil), do: {nil, nil}

  defp split_file_reference(reference) do
    case Regex.run(~r/^(.+?) vedená u (.+)$/u, reference) do
      [_, file_number, court] -> {file_number, court_nominative(court)}
      nil -> {nil, nil}
    end
  end

  # The page names the court in the genitive. Only the two regular forms the
  # register uses are turned back; anything else is kept as printed.
  defp court_nominative("Městského soudu " <> rest), do: "Městský soud " <> rest
  defp court_nominative("Krajského soudu " <> rest), do: "Krajský soud " <> rest
  defp court_nominative(other), do: other

  # "7. ledna 1999" -> ~D[1999-01-07]
  defp parse_date(nil), do: nil

  defp parse_date(text) do
    with [_, day, month_name, year] <- Regex.run(~r/(\d{1,2})\. (\p{L}+) (\d{4})/u, text),
         {:ok, month} <- Map.fetch(@months, month_name),
         {:ok, date} <- Date.new(String.to_integer(year), month, String.to_integer(day)) do
      date
    else
      _no_date -> nil
    end
  end

  # "350 000 000,- Kč …" -> {Decimal.new("350000000"), "CZK"}
  # "3 332 977 562,28 Kč …" -> {Decimal.new("3332977562.28"), "CZK"}
  defp parse_money(nil), do: {nil, nil}

  defp parse_money(text) do
    case Regex.run(~r/^(\d[\d ]*)(?:,(\d{1,2}))?(?:,-)?\s*(Kč|EUR)/u, text) do
      [_, whole, fraction, currency] ->
        number =
          String.replace(whole, " ", "") <> if(fraction == "", do: "", else: "." <> fraction)

        {Decimal.new(number), currency_code(currency)}

      nil ->
        {nil, nil}
    end
  end

  defp currency_code("Kč"), do: "CZK"
  defp currency_code("EUR"), do: "EUR"

  defp parse_integer(nil), do: nil

  defp parse_integer(text) do
    case Integer.parse(text) do
      {number, ""} -> number
      _other -> nil
    end
  end

  defp parse_decimal(nil), do: nil
  defp parse_decimal(text), do: text |> String.replace(",", ".") |> Decimal.new()

  defp capture(nil, _regex), do: nil

  defp capture(text, regex) do
    case Regex.run(regex, text) do
      [_, captured | _] -> captured
      _no_match -> nil
    end
  end

  defp digits(nil), do: nil
  defp digits(text), do: text |> String.replace(~r/\D/, "") |> blank_to_nil()

  defp element_children(nodes), do: Enum.filter(nodes, &is_tuple/1)

  defp has_class?({_tag, attrs, _children}, class) when is_list(attrs) do
    attrs
    |> Enum.find_value("", fn {name, value} -> name == "class" && value end)
    |> String.split()
    |> Enum.member?(class)
  end

  defp has_class?(_other, _class), do: false

  # Text of a node with whitespace collapsed; `nil` when there is none.
  defp node_text(nil), do: nil

  defp node_text(node) do
    node
    |> Floki.text(sep: " ")
    |> String.replace(" ", " ")
    |> String.replace(~r/\s+/u, " ")
    |> String.replace(~r/ ([,%])/u, "\\1")
    |> String.trim()
    |> blank_to_nil()
  end

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(text), do: text
end
