defmodule PrismaticOsintSources.Adapters.Global.LinkedIn.ProfileExtractor do
  @moduledoc """
  Pure HTML → structured profile data extractor for LinkedIn member pages.

  Decoupled from the browser layer: takes a raw HTML string (as returned by
  `PrismaticBrowser.Adapters.Playwright.dom/1`) and returns a normalized map
  of profile fields. Uses Floki for parsing, with multiple fallback selectors
  per field because LinkedIn's DOM rotates frequently.

  ## Stability Strategy

  Each field has 2-3 selector fallbacks ordered most-stable-first:

    1. Open Graph / Twitter Card meta tags — set server-side, rarely change
    2. JSON-LD `<script type="application/ld+json">` — semantic, schema.org
    3. Visible-DOM CSS selectors — most fragile, last resort

  ## Returned Shape

      %{
        full_name: "Tomáš Korčák",
        headline: "Founder | OSINT engineer",
        location: "Prague, Czechia",
        about: "Long-form summary text…" | nil,
        current_company: "Able Security s.r.o." | nil,
        current_title: "Founder" | nil,
        profile_url: "https://www.linkedin.com/in/korczis/",
        avatar_url: "https://…",
        connections: "500+" | nil,
        experience: [%{title:, company:, dates:, location:}, …],
        education: [%{school:, degree:, dates:}, …]
      }
  """

  @type profile :: %{
          full_name: String.t() | nil,
          headline: String.t() | nil,
          location: String.t() | nil,
          about: String.t() | nil,
          current_company: String.t() | nil,
          current_title: String.t() | nil,
          profile_url: String.t() | nil,
          avatar_url: String.t() | nil,
          connections: String.t() | nil,
          experience: [map()],
          education: [map()]
        }

  @spec extract_from_html(String.t()) :: {:ok, profile()} | {:error, term()}
  def extract_from_html(html) when is_binary(html) and byte_size(html) > 0 do
    case Floki.parse_document(html) do
      {:ok, doc} -> {:ok, do_extract(doc)}
      {:error, reason} -> {:error, {:parse_error, reason}}
    end
  end

  def extract_from_html(_), do: {:error, :empty_html}

  @spec do_extract(Floki.html_tree()) :: profile()
  defp do_extract(doc) do
    json_ld = parse_json_ld(doc)

    %{
      full_name: extract_full_name(doc, json_ld),
      headline: extract_headline(doc, json_ld),
      location: extract_location(doc, json_ld),
      about: extract_about(doc, json_ld),
      current_title: extract_current_title(doc, json_ld),
      current_company: extract_current_company(doc, json_ld),
      profile_url: extract_profile_url(doc, json_ld),
      avatar_url: extract_avatar(doc, json_ld),
      connections: extract_connections(doc),
      experience: extract_experience(doc, json_ld),
      education: extract_education(doc, json_ld)
    }
  end

  # ---------------------------------------------------------------------------
  # Field-level extractors — each tries fallbacks in stability order
  # ---------------------------------------------------------------------------

  defp extract_full_name(doc, json_ld) do
    json_ld_field(json_ld, "name") ||
      meta_content(doc, "og:title") |> strip_linkedin_suffix() ||
      first_text(doc, "h1.text-heading-xlarge") ||
      first_text(doc, "h1") ||
      title_tag_name(doc)
  end

  defp extract_headline(doc, json_ld) do
    json_ld_field(json_ld, "jobTitle") ||
      meta_content(doc, "og:description") ||
      first_text(doc, "div.text-body-medium.break-words") ||
      first_text(doc, ".pv-text-details__left-panel .text-body-medium")
  end

  defp extract_location(doc, json_ld) do
    case json_ld_field(json_ld, "address") do
      %{"addressLocality" => locality} when is_binary(locality) -> locality
      addr when is_binary(addr) -> addr
      _ -> first_text(doc, ".pv-text-details__left-panel .text-body-small.inline")
    end
  end

  defp extract_about(doc, _json_ld) do
    first_text(doc, "section.summary div.display-flex") ||
      first_text(doc, "#about ~ div .display-flex .visually-hidden") ||
      first_text(doc, "[data-section='summary'] .pv-shared-text-with-see-more")
  end

  defp extract_current_title(_doc, json_ld), do: json_ld_field(json_ld, "jobTitle")

  defp extract_current_company(_doc, json_ld) do
    case json_ld_field(json_ld, "worksFor") do
      %{"name" => name} when is_binary(name) -> name
      [%{"name" => name} | _] when is_binary(name) -> name
      _ -> nil
    end
  end

  defp extract_profile_url(doc, _json_ld) do
    meta_content(doc, "og:url") ||
      link_href(doc, "link[rel='canonical']")
  end

  defp extract_avatar(doc, json_ld) do
    json_ld_field(json_ld, "image") |> normalize_image() ||
      meta_content(doc, "og:image")
  end

  defp extract_connections(doc) do
    Floki.find(doc, "li.text-body-small")
    |> Enum.map(&Floki.text/1)
    |> Enum.find(fn text ->
      text =~ ~r/connections?|spojení/i
    end)
    |> case do
      nil -> nil
      text -> String.trim(text)
    end
  end

  defp extract_experience(_doc, json_ld) do
    case json_ld_field(json_ld, "worksFor") do
      list when is_list(list) -> Enum.map(list, &normalize_org_entry/1)
      single when is_map(single) -> [normalize_org_entry(single)]
      _ -> []
    end
  end

  defp extract_education(_doc, json_ld) do
    case json_ld_field(json_ld, "alumniOf") do
      list when is_list(list) -> Enum.map(list, &normalize_org_entry/1)
      single when is_map(single) -> [normalize_org_entry(single)]
      _ -> []
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp parse_json_ld(doc) do
    doc
    |> Floki.find("script[type='application/ld+json']")
    |> Enum.map(fn node -> Floki.text(node, js: true) end)
    |> Enum.flat_map(fn raw ->
      case Jason.decode(raw) do
        {:ok, decoded} -> List.wrap(decoded)
        _ -> []
      end
    end)
    |> Enum.find(&person_schema?/1)
  end

  defp person_schema?(%{"@type" => "Person"}), do: true
  defp person_schema?(%{"@type" => list}) when is_list(list), do: "Person" in list

  defp person_schema?(%{"@graph" => graph}) when is_list(graph),
    do: Enum.any?(graph, &person_schema?/1)

  defp person_schema?(_), do: false

  defp json_ld_field(nil, _key), do: nil

  defp json_ld_field(%{"@graph" => graph}, key) when is_list(graph) do
    graph
    |> Enum.find(&person_schema?/1)
    |> case do
      nil -> nil
      person -> Map.get(person, key)
    end
  end

  defp json_ld_field(person, key) when is_map(person), do: Map.get(person, key)

  defp meta_content(doc, property) do
    case Floki.find(doc, ~s|meta[property="#{property}"]|) do
      [el | _] -> Floki.attribute(el, "content") |> List.first() |> trim_or_nil()
      [] -> meta_name_content(doc, property)
    end
  end

  defp meta_name_content(doc, name) do
    case Floki.find(doc, ~s|meta[name="#{name}"]|) do
      [el | _] -> Floki.attribute(el, "content") |> List.first() |> trim_or_nil()
      [] -> nil
    end
  end

  defp link_href(doc, selector) do
    case Floki.find(doc, selector) do
      [el | _] -> Floki.attribute(el, "href") |> List.first() |> trim_or_nil()
      [] -> nil
    end
  end

  defp first_text(doc, selector) do
    case Floki.find(doc, selector) do
      [el | _] -> el |> Floki.text() |> collapse_whitespace() |> trim_or_nil()
      [] -> nil
    end
  end

  defp title_tag_name(doc) do
    doc
    |> Floki.find("title")
    |> Floki.text()
    |> strip_linkedin_suffix()
  end

  defp strip_linkedin_suffix(nil), do: nil

  defp strip_linkedin_suffix(text) do
    text
    |> String.replace(~r/\s*[\|\-–—]\s*LinkedIn\s*$/u, "")
    |> trim_or_nil()
  end

  defp normalize_image(nil), do: nil
  defp normalize_image(url) when is_binary(url), do: url
  defp normalize_image(%{"url" => url}) when is_binary(url), do: url
  defp normalize_image([url | _]) when is_binary(url), do: url
  defp normalize_image(_), do: nil

  defp normalize_org_entry(%{"name" => name} = entry) when is_binary(name) do
    %{
      name: name,
      url: Map.get(entry, "url"),
      type: Map.get(entry, "@type")
    }
  end

  defp normalize_org_entry(_), do: %{name: nil, url: nil, type: nil}

  defp collapse_whitespace(text) when is_binary(text) do
    text |> String.replace(~r/\s+/u, " ") |> String.trim()
  end

  defp collapse_whitespace(other), do: other

  defp trim_or_nil(nil), do: nil

  defp trim_or_nil(value) when is_binary(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end
end
