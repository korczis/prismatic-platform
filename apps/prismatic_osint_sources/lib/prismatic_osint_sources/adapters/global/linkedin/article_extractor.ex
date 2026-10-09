defmodule PrismaticOsintSources.Adapters.Global.LinkedIn.ArticleExtractor do
  @moduledoc """
  Pure HTML → structured data extractor for LinkedIn articles (`/pulse/…`) and an
  author's article list (`/in/<slug>/recent-activity/articles/`).

  Decoupled from the browser layer like `ProfileExtractor`: it takes the DOM
  string a browser session returned and never touches the network.

  ## Markup it relies on

  Measured against the logged-in reader in September 2026:

  - title `h1.reader-article-header__title`
  - cover caption `figcaption.reader-cover-image__caption`
  - author `.reader-author-info__content` → `a[href^="/in/"]` with the name in
    `h2`, headline in `.artdeco-entity-lockup__subtitle`
  - date `.reader-author-info__container time` ("February 10, 2020")
  - body `.reader-article-content` (h2/h3/p/ul/ol/blockquote/figure children)
  - list items `li.profile-creator-shared-article__container`

  The logged-in reader serves no JSON-LD. The public (logged-out) article page
  does, so JSON-LD `Article` and `og:` meta are used as fallbacks for every field.

  ## Returned shapes

      extract_article/2 ->
        %{
          url: "https://www.linkedin.com/pulse/…/",
          title: "…", subtitle: "…" | nil,
          author: %{name: "…", profile_url: "https://www.linkedin.com/in/…/" | nil,
                    headline: "…" | nil},
          published_on: ~D[2020-02-10] | nil, published_text: "February 10, 2020" | nil,
          body_text: "paragraphs separated by blank lines",
          body_html: "<p>…</p>",
          word_count: 801,
          links: ["https://…"],
          link_anchors: [%{text: "anchor text", url: "https://…"}]
        }

      extract_article_list/1 ->
        [%{url: "https://www.linkedin.com/pulse/…/", title: "…", snippet: "…" | nil,
           read_time: "4 min read" | nil}]
  """

  @type author :: %{
          name: String.t() | nil,
          profile_url: String.t() | nil,
          headline: String.t() | nil
        }

  @type article :: %{
          url: String.t(),
          title: String.t(),
          subtitle: String.t() | nil,
          author: author(),
          published_on: Date.t() | nil,
          published_text: String.t() | nil,
          body_text: String.t(),
          body_html: String.t(),
          word_count: non_neg_integer(),
          links: [String.t()],
          link_anchors: [%{text: String.t(), url: String.t()}]
        }

  @type list_item :: %{
          url: String.t(),
          title: String.t() | nil,
          snippet: String.t() | nil,
          read_time: String.t() | nil
        }

  @base "https://www.linkedin.com"
  @block_tags ~w(h1 h2 h3 h4 p li blockquote figcaption pre)

  @doc """
  Extracts one article. `url` is the address the page was loaded from and is the
  fallback when the page names no canonical URL. Returns `{:error, :not_an_article}`
  when neither a title nor a body can be found — a login wall, a 404 page or a
  profile page must not come back as an empty article.
  """
  @spec extract_article(String.t(), String.t()) :: {:ok, article()} | {:error, term()}
  def extract_article(html, url) when is_binary(html) and byte_size(html) > 0 do
    with {:ok, doc} <- parse(html) do
      json_ld = json_ld_article(doc)
      body = Floki.find(doc, ".reader-article-content") |> List.first()
      body_text = if body, do: body_text(body), else: json_ld["articleBody"] || ""

      title =
        first_text(doc, "h1.reader-article-header__title") || json_ld["headline"] ||
          meta(doc, "og:title")

      if is_nil(title) or body_text == "",
        do: {:error, :not_an_article},
        else: {:ok, build_article(doc, json_ld, url, title, body, body_text)}
    end
  end

  def extract_article(_html, _url), do: {:error, :empty_html}

  @doc """
  Extracts the article cards on an author's article list, deduplicated by URL.
  Zero cards is `{:error, {:no_article_items, :markup_changed | :no_article_links}}`,
  never `{:ok, []}`.
  """
  @spec extract_article_list(String.t()) :: {:ok, [list_item()]} | {:error, term()}
  def extract_article_list(html) when is_binary(html) and byte_size(html) > 0 do
    with {:ok, doc} <- parse(html) do
      items =
        doc
        |> Floki.find("li.profile-creator-shared-article__container")
        |> Enum.flat_map(&list_item/1)
        |> Enum.uniq_by(& &1.url)

      list_result(items, doc)
    end
  end

  def extract_article_list(_html), do: {:error, :empty_html}

  # An empty list is never reported as "this author has no articles": the markup
  # of a genuinely empty list has not been observed, so zero cards is an error that
  # says whether the page had article links the card selector failed to match.
  defp list_result([], doc) do
    if Floki.find(doc, "a[href*='/pulse/']") == [],
      do: {:error, {:no_article_items, :no_article_links}},
      else: {:error, {:no_article_items, :markup_changed}}
  end

  defp list_result(items, _doc), do: {:ok, items}

  @doc """
  Normalizes an article URL to `https://www.linkedin.com/pulse/<slug>/` (country
  subdomains, query strings and missing trailing slashes removed). Returns the
  input unchanged when it is not a `/pulse/` URL.
  """
  @spec normalize_article_url(String.t()) :: String.t()
  def normalize_article_url(url) do
    case Regex.run(~r"\Ahttps?://(?:[a-z]{2,3}\.|www\.)?linkedin\.com/pulse/([^/?#]+)"i, url) do
      [_, slug] -> "#{@base}/pulse/#{slug}/"
      nil -> url
    end
  end

  # ---------------------------------------------------------------------------
  # Article fields
  # ---------------------------------------------------------------------------

  defp build_article(doc, json_ld, url, title, body, body_text) do
    %{
      url: canonical_url(doc) || normalize_article_url(url),
      title: title,
      subtitle: first_text(doc, "figcaption.reader-cover-image__caption"),
      author: author(doc, json_ld),
      published_on: published_on(doc, json_ld),
      published_text: first_text(doc, ".reader-author-info__container time"),
      body_text: body_text,
      body_html: body_html(body),
      word_count: word_count(body_text),
      links: if(body, do: links(body), else: []),
      link_anchors: if(body, do: link_anchors(body), else: [])
    }
  end

  defp body_html(nil), do: ""
  defp body_html(body), do: body |> Floki.children() |> Floki.raw_html()

  defp author(doc, json_ld) do
    content = Floki.find(doc, ".reader-author-info__content")
    link = Floki.find(content, "a[href*='/in/']") |> List.first()
    ld_author = ld_author(json_ld)

    %{
      name: first_text(content, "h2") || ld_author["name"],
      profile_url:
        (link && link |> Floki.attribute("href") |> List.first() |> absolute() |> profile_url()) ||
          (ld_author["url"] && profile_url(ld_author["url"])),
      headline: first_text(content, ".artdeco-entity-lockup__subtitle")
    }
  end

  defp ld_author(%{"author" => [first | _]}), do: ld_author(%{"author" => first})
  defp ld_author(%{"author" => %{} = author}), do: author
  defp ld_author(_), do: %{}

  defp published_on(doc, json_ld) do
    with nil <- doc |> first_text(".reader-author-info__container time") |> parse_date(),
         nil <- iso_date(json_ld["datePublished"]) do
      doc |> meta("article:published_time") |> iso_date()
    end
  end

  defp canonical_url(doc) do
    href =
      doc |> Floki.attribute("link[rel='canonical']", "href") |> List.first() ||
        meta(doc, "og:url")

    if is_binary(href) and href =~ "/pulse/", do: normalize_article_url(href)
  end

  # Block elements become paragraphs separated by a blank line; list items get a
  # "- " prefix so structure survives into plain text. The walk stops at the first
  # block element on each path, so a <p> inside an <li> or <blockquote> is emitted
  # once, as part of its container.
  defp body_text(body) do
    body
    |> Floki.children()
    |> Enum.flat_map(&blocks/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n\n")
  end

  defp blocks({tag, _attrs, children} = el) when tag in @block_tags do
    text = el |> Floki.text(sep: " ") |> squash()

    cond do
      text == "" -> []
      tag == "li" -> ["- " <> text]
      tag in ["ul", "ol"] -> Enum.flat_map(children, &blocks/1)
      true -> [text]
    end
  end

  defp blocks({tag, _attrs, _children}) when tag in ["script", "style", "iframe"], do: []
  defp blocks({_tag, _attrs, children}), do: Enum.flat_map(children, &blocks/1)
  defp blocks(text) when is_binary(text), do: [squash(text)]
  defp blocks(_other), do: []

  defp links(body) do
    body
    |> Floki.attribute("a", "href")
    |> Enum.map(&absolute/1)
    |> Enum.filter(&String.starts_with?(&1, "http"))
    |> Enum.uniq()
  end

  # The visible text of each outbound link, so a claim can be tied to the link
  # that sits inside it (text extraction keeps anchor text, drops the URL).
  defp link_anchors(body) do
    body
    |> Floki.find("a")
    |> Enum.map(fn a ->
      %{
        text: a |> Floki.text(sep: " ") |> squash(),
        url: a |> Floki.attribute("href") |> List.first() |> absolute_or_nil()
      }
    end)
    |> Enum.filter(&(&1.text != "" and is_binary(&1.url) and String.starts_with?(&1.url, "http")))
    |> Enum.uniq()
  end

  defp absolute_or_nil(nil), do: nil
  defp absolute_or_nil(url), do: absolute(url)

  defp word_count(text), do: text |> String.split(~r/\s+/u, trim: true) |> length()

  # ---------------------------------------------------------------------------
  # List items
  # ---------------------------------------------------------------------------

  defp list_item(li) do
    case li |> Floki.attribute("a[href*='/pulse/']", "href") |> List.first() do
      nil ->
        []

      href ->
        texts =
          li
          |> Floki.find(
            ".inline-show-more-text--is-collapsed span, [class*='inline-show-more-text'] span"
          )
          |> Enum.map(&(&1 |> Floki.text() |> squash()))
          |> Enum.reject(&(&1 == ""))
          |> Enum.uniq()

        meta_line = first_text(li, "p.text-body-small")

        [
          %{
            url: href |> absolute() |> normalize_article_url(),
            title: Enum.at(texts, 0),
            snippet: Enum.at(texts, 1),
            read_time: read_time(meta_line)
          }
        ]
    end
  end

  defp read_time(nil), do: nil

  defp read_time(line) do
    case Regex.run(~r/(\d+\s+min\s+read)/i, line) do
      [_, t] -> t
      nil -> nil
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp parse(html) do
    case Floki.parse_document(html) do
      {:ok, doc} -> {:ok, doc}
      {:error, reason} -> {:error, {:parse_error, reason}}
    end
  end

  defp first_text(doc, selector) do
    doc
    |> Floki.find(selector)
    |> Enum.map(&(&1 |> Floki.text(sep: " ") |> squash()))
    |> Enum.find(&(&1 != ""))
  end

  defp meta(doc, property) do
    (Floki.attribute(doc, "meta[property='#{property}']", "content") ++
       Floki.attribute(doc, "meta[name='#{property}']", "content"))
    |> Enum.map(&squash/1)
    |> Enum.find(&(&1 != ""))
  end

  defp json_ld_article(doc) do
    doc
    |> Floki.find("script[type='application/ld+json']")
    |> Enum.flat_map(fn script ->
      case script |> Floki.children() |> Enum.join() |> Jason.decode() do
        {:ok, list} when is_list(list) -> list
        {:ok, %{"@graph" => graph}} when is_list(graph) -> graph
        {:ok, map} when is_map(map) -> [map]
        _ -> []
      end
    end)
    |> Enum.find(%{}, &(&1["@type"] in ["Article", "NewsArticle", "BlogPosting"]))
  end

  # Text is joined with spaces so adjacent inline elements do not run together;
  # that leaves "word ," around inline tags, which is undone here.
  defp squash(text) do
    text
    |> String.replace(~r/\s+/u, " ")
    |> String.replace(~r/\s+([,.;:!?)\]])/u, "\\1")
    |> String.replace(~r/([(\[])\s+/u, "\\1")
    |> String.trim()
  end

  defp absolute("/" <> _ = path), do: @base <> path
  defp absolute(url), do: url

  defp profile_url(url) do
    case Regex.run(~r{linkedin\.com/in/([^/?#]+)}i, url) do
      [_, slug] -> "#{@base}/in/#{slug}/"
      nil -> nil
    end
  end

  @months ~w(january february march april may june july august september october november december)

  @doc false
  @spec parse_date(String.t() | nil) :: Date.t() | nil
  def parse_date(nil), do: nil

  def parse_date(text) do
    case Regex.run(~r/([A-Za-z]{3,9})\.?\s+(\d{1,2}),\s+(\d{4})/, text) do
      [_, month, day, year] ->
        with index when is_integer(index) <- month_index(month),
             {:ok, date} <-
               Date.new(String.to_integer(year), index, String.to_integer(day)) do
          date
        else
          _ -> nil
        end

      nil ->
        nil
    end
  end

  defp month_index(name) do
    prefix = name |> String.downcase() |> String.slice(0, 3)

    case Enum.find_index(@months, &String.starts_with?(&1, prefix)) do
      nil -> nil
      i -> i + 1
    end
  end

  defp iso_date(nil), do: nil

  defp iso_date(text) do
    case text |> String.slice(0, 10) |> Date.from_iso8601() do
      {:ok, date} -> date
      _ -> nil
    end
  end
end
