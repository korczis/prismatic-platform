# apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/global/facebook/profile_extractor.ex
# Pure HTML -> Structured Facebook Profile, Page & Feed Item Extractor
# Doctrine: SEAL · ZERO · NMND · TACH · SCTX

defmodule PrismaticOsintSources.Adapters.Global.Facebook.ProfileExtractor do
  @moduledoc """
  Pure HTML → structured data extractor for Facebook profile pages, public pages,
  and feed items.

  Parses DOM trees using Floki to extract profile attributes (name, bio, location,
  followers, likes, work, education) and feed posts (author, content, reaction counts).

  ## No fabricated data

  Every field is either read from the page or `nil` — never a placeholder. A page
  that is not a profile (login wall, security checkpoint, "content isn't available",
  or a page without any profile marker) is an `{:error, reason}`, not an `{:ok, _}`
  profile named "Log into Facebook". Counts are parsed from the visible or
  `aria-label` text (`1.2K`, `3M`, `1,234`, `1,2 tis.`); an unparseable or
  ambiguous count is `nil` (profile) or omitted (post reactions). Thousands
  grouped with a plain ASCII space (`7 120`) are ambiguous - the page may show
  "Posts 7" next to "120 followers" - so they are `nil`, never a truncated or
  merged number; Facebook groups with a non-breaking space (U+00A0 / U+202F),
  which is read normally.

  Text matching (the "Intro" card and its "Lives in" / "Works at" / "Studied at"
  facts) is done in Elixir: Floki does not implement Playwright's `:has-text()`
  pseudo-class and silently matches nothing for it. A line is an Intro fact when
  it opens with a fact prefix and either sits in the card's facts list (`li`,
  where Facebook also shows unlinked, hand-typed entries) or carries a link
  whose text follows the prefix ("Works at <a>Acme</a> in Prague"). The bio is
  read outside the facts list, so a bio sentence such as "From Prague with
  love" stays the bio and never becomes a hometown.
  """

  @type error_reason ::
          :empty_html
          | :login_wall
          | :checkpoint
          | :content_unavailable
          | :no_profile_markers
          | {:no_posts, :markup_changed}
          | {:no_posts, :unparsed_articles}
          | {:html_parse_failed, term()}

  @type profile :: %{
          name: String.t(),
          profile_url: String.t() | nil,
          bio: String.t() | nil,
          headline: String.t() | nil,
          location: String.t() | nil,
          hometown: String.t() | nil,
          likes_count: non_neg_integer() | nil,
          followers_count: non_neg_integer() | nil,
          work: String.t() | nil,
          education: String.t() | nil,
          raw_data: map()
        }

  @type post :: %{
          post_url: String.t() | nil,
          author_name: String.t() | nil,
          author_url: String.t() | nil,
          published_at: String.t() | nil,
          content: String.t(),
          reaction_counts: %{String.t() => non_neg_integer()}
        }

  @article_selector "div[role='article']"

  @login_titles [
    "log into facebook",
    "log in to facebook",
    "facebook – log in or sign up",
    "facebook - log in or sign up",
    "přihlásit se k facebooku",
    "přihlaste se k facebooku",
    "facebook – přihlášení nebo registrace"
  ]

  @checkpoint_titles ["security check", "bezpečnostní kontrola"]

  @unavailable_phrases [
    "this content isn't available",
    "this content isn't available right now",
    "this page isn't available",
    "tento obsah teď není dostupný",
    "tento obsah není dostupný",
    "tato stránka není dostupná"
  ]

  @generic_names ["facebook", "meta" | @login_titles]

  @intro_headings ["intro", "úvod"]

  @location_prefixes ["Lives in", "Žije v"]
  @hometown_prefixes ["From", "Pochází z"]
  @work_prefixes ["Works at", "Pracuje ve společnosti", "Pracuje v"]
  @education_prefixes [
    "Studies at",
    "Studied at",
    "Went to",
    "Studuje na",
    "Studoval na",
    "Studovala na"
  ]

  @fact_prefixes @location_prefixes ++
                   @hometown_prefixes ++ @work_prefixes ++ @education_prefixes

  # Either thousands-grouped ("1,234", "12\u00A0345") or a plain/decimal mantissa
  # ("1.2", "1,2"); never glued to a preceding digit, so "2023 13,456" cannot read as
  # one number. The ASCII space stays in the group class so that an ASCII-grouped
  # run ("7 120") is captured whole and then rejected as ambiguous by parse_count/1,
  # instead of matching its tail ("120") as a confident wrong count.
  @number_pattern "(?<![\\d.,])(?:\\d{1,3}(?:[.,\\x{00A0}\\x{202F} ]\\d{3})+|\\d+(?:[.,]\\d+)?)"
  @suffix_pattern "(?:[KkMmBb]|tis\\.|mil\\.|mld\\.)"

  @followers_regex Regex.compile!(
                     "(#{@number_pattern}\\s?#{@suffix_pattern}?)\\s+" <>
                       "(?:followers|people follow this|sledujících|sledující)",
                     "iu"
                   )

  @likes_regex Regex.compile!(
                 "(#{@number_pattern}\\s?#{@suffix_pattern}?)\\s+" <>
                   "(?:likes|people like this|to se mi líbí|lidem se to líbí)",
                 "iu"
               )

  @reaction_label_regex Regex.compile!(
                          "^\\s*([\\p{L}][\\p{L} ]*?)\\s*:\\s*" <>
                            "(#{@number_pattern}\\s?#{@suffix_pattern}?)(?:\\s|$)",
                          "u"
                        )

  @count_regex Regex.compile!(
                 "^(#{@number_pattern})\\s?(#{@suffix_pattern})?$",
                 "u"
               )

  @reaction_kinds %{
    "like" => "like",
    "to se mi líbí" => "like",
    "love" => "love",
    "super" => "love",
    "care" => "care",
    "máme se rádi" => "care",
    "haha" => "haha",
    "wow" => "wow",
    "paráda" => "wow",
    "sad" => "sad",
    "smutné" => "sad",
    "to mě mrzí" => "sad",
    "angry" => "angry",
    "zlobí mě" => "angry",
    "all reactions" => "total",
    "reactions" => "total",
    "všechny reakce" => "total",
    "reakce" => "total"
  }

  @total_reaction_text_regex Regex.compile!(
                               "(?:All reactions|Všechny reakce):\\s*" <>
                                 "(#{@number_pattern}\\s?#{@suffix_pattern}?)",
                               "u"
                             )

  # Intro-card lines that are never the bio: the page category, a phone number,
  # an e-mail address, a bare URL or domain.
  @non_bio_line_patterns [
    ~r/^(?:Page|Stránka)\s*·/u,
    ~r/^\+?[\d\s().\-\x{00A0}]{7,}$/u,
    ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/u,
    ~r/^(?:https?:\/\/|www\.)\S+$/iu,
    ~r/^[\w-]+(?:\.[\w-]+)*\.[a-z]{2,}(?:\/\S*)?$/iu
  ]

  # A whole line that is just a count ("1,2 tis. followers", "310 following").
  @count_line_regex Regex.compile!(
                      "^#{@number_pattern}\\s?#{@suffix_pattern}?\\s+" <>
                        "(?:followers|following|likes|people follow this|people like this|" <>
                        "sledujících|sledující|sleduje|to se mi líbí|lidem se to líbí)$",
                      "iu"
                    )

  @doc """
  Extracts structured profile/page attributes from raw HTML string.

  Returns `{:error, reason}` when the HTML is not a readable profile — see
  `t:error_reason/0`.
  """
  @spec extract_from_html(String.t(), keyword()) :: {:ok, profile()} | {:error, error_reason()}
  def extract_from_html(html, opts \\ [])

  def extract_from_html(html, opts) when is_binary(html) and byte_size(html) > 0 do
    url = Keyword.get(opts, :url)

    with {:ok, document} <- parse(html),
         :ok <- ensure_readable_page(document),
         {:ok, name} <- require_name(document) do
      {:ok, build_profile(document, name, url)}
    end
  end

  def extract_from_html(_html, _opts), do: {:error, :empty_html}

  @doc """
  Extracts feed posts from raw HTML string.

  A post unit is the outermost `role="article"` or `div.userContentWrapper`
  element; the walk does not descend into a unit, so a wrapper inside an article
  is that post's content, not a second post, and identical sibling posts are
  each kept. Articles nested inside a unit (comments) are excluded from both the
  post list and the post content.

  - No post units and no `role="feed"` container:
    `{:error, {:no_posts, :markup_changed}}`.
  - A feed container with no post units: `{:ok, []}` - a genuinely empty feed.
  - Post units present but none yielding an author or content:
    `{:error, {:no_posts, :unparsed_articles}}` - the page had posts this
    extractor could not read, which is not an empty feed.
  - Some units readable and others not: `{:ok, readable_posts}`; units without
    an author or content are dropped.
  """
  @spec extract_posts_from_html(String.t()) :: {:ok, [post()]} | {:error, error_reason()}
  def extract_posts_from_html(html) when is_binary(html) and byte_size(html) > 0 do
    with {:ok, document} <- parse(html),
         :ok <- ensure_readable_page(document) do
      units = top_level_articles(document)

      units
      |> Enum.map(&build_post/1)
      |> Enum.filter(fn post -> post.content != "" or post.author_name != nil end)
      |> finish_posts(units, document)
    end
  end

  def extract_posts_from_html(_html), do: {:error, :empty_html}

  @doc """
  Parses a Facebook display count into an integer.

  Handles thousands separators (`1,234`, `1.234`, and digit groups separated by
  a non-breaking space, U+00A0 or U+202F), magnitude suffixes with decimals
  (`1.2K` → 1200, `3M`, `1,2 tis.`) and plain integers. With a suffix, a `,`
  followed by exactly three digits groups thousands (`1,234K` → 1_234_000) and any
  other single `.`/`,` is a decimal point; two or more separators before a suffix
  (`1.234.567K`) are ambiguous. Digits grouped with a plain ASCII space
  (`1 234`) are ambiguous too: in page text they are as likely two numbers as
  one. Returns `nil` for anything it cannot read unambiguously — a count is
  never guessed.

      iex> ProfileExtractor.parse_count("1.2K")
      1200
      iex> ProfileExtractor.parse_count("1,234")
      1234
      iex> ProfileExtractor.parse_count("1 234")
      nil
      iex> ProfileExtractor.parse_count("n/a")
      nil
  """
  @spec parse_count(String.t() | nil) :: non_neg_integer() | nil
  def parse_count(nil), do: nil

  def parse_count(str) when is_binary(str) do
    case Regex.run(@count_regex, String.trim(str)) do
      [_, number | _] = match ->
        if ascii_space_grouped?(number), do: nil, else: parse_matched_count(match)

      nil ->
        nil
    end
  end

  defp parse_matched_count([_, number]), do: parse_plain_count(number)
  defp parse_matched_count([_, number, ""]), do: parse_plain_count(number)

  defp parse_matched_count([_, number, suffix]),
    do: parse_scaled_count(number, multiplier(suffix))

  # The count regexes accept an ASCII space between digit groups on purpose: if
  # they did not, "Posts 7 120 followers" would match only "120" and report a
  # confident wrong value. Capturing "7 120" and rejecting it here is fail-closed.
  defp ascii_space_grouped?(number), do: String.contains?(number, " ")

  # ---------------------------------------------------------------------------
  # Page classification
  # ---------------------------------------------------------------------------

  defp parse(html) do
    case Floki.parse_document(html) do
      {:ok, document} -> {:ok, document}
      {:error, reason} -> {:error, {:html_parse_failed, reason}}
    end
  end

  defp ensure_readable_page(document) do
    raw_title = first_text(document, "title")
    title = downcase(raw_title)
    # "Log in to Facebook | Facebook" carries the same login title behind the
    # site suffix; compared bare, it is a login wall rather than a page with no
    # profile markers.
    bare_title = raw_title |> strip_facebook_suffix() |> downcase()
    headings = document |> Floki.find("h1, h2") |> Enum.map(&(&1 |> text() |> downcase()))

    cond do
      checkpoint?(document, title) -> {:error, :checkpoint}
      unavailable?(document) -> {:error, :content_unavailable}
      login_wall?(document, [title, bare_title], headings) -> {:error, :login_wall}
      true -> :ok
    end
  end

  defp checkpoint?(document, title) do
    title in @checkpoint_titles or
      Floki.find(document, "form[action*='/checkpoint/']") != []
  end

  defp unavailable?(document) do
    page_text =
      (text(without_articles(document)) || "") |> String.downcase() |> String.replace("’", "'")

    Enum.any?(@unavailable_phrases, &String.contains?(page_text, &1))
  end

  # A logged-out view of a public profile can carry a login overlay, so a login
  # form alone is a wall only when the page shows no profile heading.
  defp login_wall?(document, titles, headings) do
    login_prompt? = login_form?(document) or Enum.any?(headings, &(&1 in @login_titles))

    Enum.any?(titles, &(&1 in @login_titles)) or
      (login_prompt? and profile_heading(document) == nil)
  end

  defp login_form?(document) do
    Floki.find(
      document,
      "form#login_form, input[name='pass']"
    ) != []
  end

  defp require_name(document) do
    case extract_name(document) do
      nil -> {:error, :no_profile_markers}
      name -> {:ok, name}
    end
  end

  # ---------------------------------------------------------------------------
  # Profile fields
  # ---------------------------------------------------------------------------

  defp build_profile(document, name, url) do
    scope = without_articles(document)
    facts = intro_fact_texts(scope)
    {likes, followers} = extract_metrics(scope)

    %{
      name: name,
      profile_url: url || meta_content(document, "og:url"),
      bio: extract_bio(scope),
      headline: extract_headline(scope),
      location: fact(facts, @location_prefixes),
      hometown: fact(facts, @hometown_prefixes),
      likes_count: likes,
      followers_count: followers,
      work: fact(facts, @work_prefixes),
      education: fact(facts, @education_prefixes),
      raw_data: %{
        "extracted_at" => DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }
  end

  defp extract_name(document) do
    [
      profile_heading(document),
      document |> meta_content("og:title") |> strip_facebook_suffix(),
      document |> first_text("title") |> title_name()
    ]
    |> Enum.find(&real_name?/1)
  end

  defp profile_heading(document) do
    document
    |> Floki.find("div[role='main'] h1, h1")
    |> Enum.map(&text/1)
    |> Enum.find(&real_name?/1)
  end

  defp real_name?(nil), do: false
  defp real_name?(name), do: downcase(name) not in @generic_names

  # The <title> only names the profile in its "<name> | Facebook" form; a bare
  # "Facebook" title belongs to a shell page.
  defp title_name(nil), do: nil

  defp title_name(title) do
    if String.match?(title, ~r/\s[|–-]\s*Facebook\s*$/u),
      do: strip_facebook_suffix(title),
      else: nil
  end

  defp strip_facebook_suffix(nil), do: nil

  defp strip_facebook_suffix(title) do
    title
    |> String.replace(~r/^\(\d+\)\s*/u, "")
    |> String.replace(~r/\s*[|–-]\s*Facebook\s*$/u, "")
    |> clean_text()
  end

  defp extract_bio(scope) do
    first_text(scope, "[data-bio]") || intro_bio(scope)
  end

  defp intro_bio(scope) do
    case find_intro_card(scope) do
      nil ->
        nil

      card ->
        # Facts-list entries are facts even without a link, never the bio.
        card
        |> Floki.filter_out("li")
        |> Floki.find("[dir='auto']")
        |> Enum.find_value(fn node -> if bio_candidate?(node), do: text(node) end)
    end
  end

  # The bio is a leaf text block of the Intro card. Rejected:
  #   * wrappers - a [dir=auto] holding other [dir=auto] blocks, headings or
  #     list items repeats the whole card (Floki.find returns ancestors first);
  #   * the heading itself and link-anchored facts ("Lives in <a>Prague</a>");
  #   * the page category ("Page · Restaurant"), contact lines (phone, e-mail,
  #     URL) and count lines ("1,2 tis. followers"), which Facebook renders in
  #     the same card and in the same [dir=auto] blocks as the bio.
  defp bio_candidate?({_tag, _attrs, children} = node) do
    candidate = text(node)

    candidate != nil and
      Floki.find(children, "[dir='auto'], h1, h2, h3, h4, h5, h6, li, ul") == [] and
      downcase(candidate) not in @intro_headings and
      not linked_fact?(node) and
      not non_bio_line?(candidate)
  end

  defp bio_candidate?(_node), do: false

  defp non_bio_line?(line) do
    Enum.any?(@non_bio_line_patterns, &Regex.match?(&1, line)) or
      Regex.match?(@count_line_regex, line)
  end

  # Innermost element that has an "Intro" heading child plus other content.
  defp find_intro_card(nodes) when is_list(nodes), do: Enum.find_value(nodes, &find_intro_card/1)

  defp find_intro_card({_tag, _attrs, children} = node) when is_list(children) do
    find_intro_card(children) ||
      if intro_card?(node, children), do: node, else: nil
  end

  defp find_intro_card(_node), do: nil

  defp intro_card?(node, children) do
    Enum.any?(children, &intro_heading?/1) and downcase(text(node)) not in @intro_headings
  end

  defp intro_heading?({_tag, _attrs, _children} = node),
    do: downcase(text(node)) in @intro_headings

  defp intro_heading?(_node), do: false

  # Facebook pages show their category as "Page · <category>".
  defp extract_headline(scope) do
    scope
    |> Floki.find("span")
    |> Enum.find_value(fn node ->
      case Regex.run(~r/^(?:Page|Stránka)\s*·\s*(.+)$/u, text(node) || "") do
        [_, category] -> clean_text(category)
        nil -> nil
      end
    end)
  end

  # Profile facts are read from the Intro card only. Read from the whole page,
  # any span opening with a fact prefix ("From 120 Kč", "Studies at ..." in a
  # post preview) would become a structured fact the page never stated.
  defp intro_fact_texts(scope) do
    case find_intro_card(scope) do
      nil -> []
      card -> fact_texts(card)
    end
  end

  # Inside the Intro card the bio is free text and may itself open with a
  # prefix ("From Prague with love"), so a prefixed line counts as a fact only
  # in the facts list (`li`, linked or hand-typed) or when it carries a link.
  defp fact_texts(card) do
    listed =
      card
      |> Floki.find("li")
      |> Enum.flat_map(&[&1 | Floki.find(&1, "span")])
      |> Enum.filter(&prefixed_fact?/1)

    linked =
      card
      |> Floki.filter_out("li")
      |> Floki.find("span")
      |> Enum.filter(&linked_fact?/1)

    Enum.map(listed ++ linked, &text/1)
  end

  defp prefixed_fact?(node) do
    node_text = text(node)
    node_text != nil and Enum.any?(@fact_prefixes, &starts_with_word?(node_text, &1))
  end

  # A prefixed line whose remainder contains the text of a link inside it:
  # "Lives in <a>Prague</a>", "Works at <a>Acme</a> in Prague".
  defp linked_fact?(node) do
    node_text = text(node)

    node_text != nil and
      Enum.any?(@fact_prefixes, fn prefix ->
        starts_with_word?(node_text, prefix) and
          linked_remainder?(strip_prefix(node_text, prefix), link_texts(node))
      end)
  end

  defp linked_remainder?(remainder, links) do
    Enum.any?(links, &(&1 != "" and String.contains?(remainder, &1)))
  end

  defp link_texts(node) do
    node |> Floki.find("a") |> Enum.map(&text/1) |> Enum.reject(&is_nil/1)
  end

  # The shortest element text that starts with the prefix is the fact itself;
  # longer ones are its ancestors, which also contain sibling facts.
  defp fact(texts, prefixes) do
    Enum.find_value(prefixes, fn prefix ->
      texts
      |> Enum.filter(&starts_with_word?(&1, prefix))
      |> Enum.min_by(&String.length/1, fn -> nil end)
      |> strip_prefix(prefix)
    end)
  end

  defp starts_with_word?(text, prefix) do
    String.starts_with?(text, prefix <> " ")
  end

  defp strip_prefix(nil, _prefix), do: nil

  defp strip_prefix(text, prefix) do
    text |> String.replace_prefix(prefix, "") |> clean_text()
  end

  defp extract_metrics(scope) do
    page_text = text(scope) || ""

    {
      page_text |> regex_capture(@likes_regex) |> parse_count(),
      page_text |> regex_capture(@followers_regex) |> parse_count()
    }
  end

  # ---------------------------------------------------------------------------
  # Posts
  # ---------------------------------------------------------------------------

  defp finish_posts([], [], document) do
    if Floki.find(document, "div[role='feed']") == [],
      do: {:error, {:no_posts, :markup_changed}},
      else: {:ok, []}
  end

  # Post units were on the page but none yielded an author or content: the
  # extractor failed to read them, which must not look like an empty feed.
  defp finish_posts([], [_ | _], _document), do: {:error, {:no_posts, :unparsed_articles}}

  defp finish_posts(posts, _units, _document), do: {:ok, posts}

  # One walk over the tree: collect the outermost post unit on each path and do
  # not descend into it. This replaces a comma selector plus Enum.uniq plus a
  # set of nested articles, which (a) kept a userContentWrapper inside an
  # article as a second post, (b) collapsed structurally identical sibling
  # posts into one, and (c) dropped a top-level post that happened to equal a
  # nested comment elsewhere on the page.
  defp top_level_articles(document) do
    document
    |> collect_post_units([])
    |> Enum.reverse()
    |> Enum.map(fn {tag, attrs, children} ->
      {tag, attrs, Floki.filter_out(children, @article_selector)}
    end)
  end

  defp collect_post_units(nodes, acc) when is_list(nodes),
    do: Enum.reduce(nodes, acc, &collect_post_units/2)

  defp collect_post_units({_tag, _attrs, children} = node, acc) when is_list(children) do
    if post_unit?(node), do: [node | acc], else: collect_post_units(children, acc)
  end

  defp collect_post_units(_node, acc), do: acc

  defp post_unit?({"div", attrs, _children}) do
    attribute(attrs, "role") == "article" or
      "userContentWrapper" in String.split(attribute(attrs, "class") || "")
  end

  defp post_unit?(_node), do: false

  defp attribute(attrs, name) do
    case List.keyfind(attrs, name, 0) do
      {^name, value} -> value
      nil -> nil
    end
  end

  defp build_post(article) do
    {author_name, author_url} = extract_author(article)

    %{
      post_url: extract_post_url(article),
      author_name: author_name,
      author_url: author_url,
      published_at: nil,
      content: extract_content(article),
      reaction_counts: extract_reactions(article)
    }
  end

  defp extract_author(article) do
    case first_node(article, ["h2", "h3", "h4", "strong"]) do
      nil ->
        {nil, nil}

      node ->
        href =
          case Floki.find([node], "a[href]") do
            [link | _] -> link |> Floki.attribute("href") |> List.first()
            [] -> nil
          end

        {text(node), href}
    end
  end

  defp extract_post_url(article) do
    article
    |> Floki.find("a[href*='/posts/'], a[href*='/permalink'], a[href*='story_fbid']")
    |> Floki.attribute("href")
    |> List.first()
  end

  defp extract_content(article) do
    case first_node(article, ["div[data-ad-preview='message']", "div.userContent"]) do
      nil -> article |> Floki.find("div[dir='auto']") |> Enum.map(&text/1) |> outermost_texts()
      node -> text(node) || ""
    end
  end

  # Nested `dir="auto"` blocks repeat their parent's text; keep each text once.
  defp outermost_texts(texts) do
    texts = texts |> Enum.reject(&is_nil/1) |> Enum.uniq()

    texts
    |> Enum.reject(fn t -> Enum.any?(texts, &(&1 != t and String.contains?(&1, t))) end)
    |> Enum.join("\n")
  end

  defp extract_reactions(article) do
    labelled =
      article
      |> Floki.find("[aria-label]")
      |> Floki.attribute("aria-label")
      |> Enum.flat_map(&reaction_from_label/1)

    counts = Map.new(labelled)

    case Map.has_key?(counts, "total") do
      true -> counts
      false -> maybe_put_total(counts, article)
    end
  end

  defp reaction_from_label(label) do
    with [_, kind, number] <- Regex.run(@reaction_label_regex, label),
         {:ok, key} <- Map.fetch(@reaction_kinds, downcase(kind)),
         count when is_integer(count) <- parse_count(number) do
      [{key, count}]
    else
      _ -> []
    end
  end

  defp maybe_put_total(counts, article) do
    total =
      article
      |> text()
      |> regex_capture(@total_reaction_text_regex)
      |> parse_count()

    if is_integer(total), do: Map.put(counts, "total", total), else: counts
  end

  # ---------------------------------------------------------------------------
  # Count parsing
  # ---------------------------------------------------------------------------

  # Without a magnitude suffix every separator must group thousands ("1,234",
  # "1\u00A0234\u00A0567"); "1,5" or "1.23" is not a count and is rejected. An
  # ASCII space never reaches here (parse_count/1 rejects it as ambiguous).
  defp parse_plain_count(number) do
    [head | groups] = String.split(number, ~r/[.,\x{00A0}\x{202F}]/u)

    if Enum.all?(groups, &(String.length(&1) == 3)),
      do: digits_to_integer(head <> Enum.join(groups)),
      else: nil
  end

  defp parse_scaled_count(number, multiplier) do
    if String.match?(number, ~r/[\x{00A0}\x{202F}]/u),
      do: scale_integer(parse_plain_count(number), multiplier),
      else: parse_decimal_count(number, multiplier)
  end

  defp scale_integer(nil, _multiplier), do: nil
  defp scale_integer(count, multiplier), do: count * multiplier

  # With a magnitude suffix at most one '.' or ',' separator is allowed and it is
  # resolved deterministically:
  #
  #   * ',' followed by exactly three digits groups thousands: "1,234K" = 1_234_000
  #   * any other single separator is a decimal point: "1.2K" = "1,2K" = 1_200,
  #     "1.234K" = 1_234
  #   * more than one separator ("1.234.567K") is ambiguous and yields nil
  #
  # Scaling uses integer arithmetic (round half up), so no float rounding leaks in.
  defp parse_decimal_count(number, multiplier) do
    case String.split(number, ~r/[.,]/u, include_captures: true) do
      [whole] ->
        scale_integer(digits_to_integer(whole), multiplier)

      [whole, ",", <<_::binary-size(3)>> = group] ->
        scale_integer(digits_to_integer(whole <> group), multiplier)

      [whole, _separator, fraction] ->
        scale_fraction(whole, fraction, multiplier)

      _ ->
        nil
    end
  end

  defp scale_fraction(whole, fraction, multiplier) do
    case digits_to_integer(whole <> fraction) do
      nil ->
        nil

      numerator ->
        denominator = Integer.pow(10, byte_size(fraction))
        div(2 * numerator * multiplier + denominator, 2 * denominator)
    end
  end

  # The count regexes run in Unicode mode, where \d also matches non-ASCII
  # digits; anything that is not plain ASCII digits is rejected instead of raising.
  defp digits_to_integer(digits) do
    case Integer.parse(digits) do
      {value, ""} when value >= 0 -> value
      _ -> nil
    end
  end

  defp multiplier(suffix) do
    case String.downcase(suffix) do
      "k" -> 1_000
      "tis." -> 1_000
      "m" -> 1_000_000
      "mil." -> 1_000_000
      "b" -> 1_000_000_000
      "mld." -> 1_000_000_000
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp without_articles(document), do: Floki.filter_out(document, @article_selector)

  defp first_node(tree, selectors) do
    Enum.find_value(selectors, fn selector ->
      tree
      |> Floki.find(selector)
      |> Enum.find(&(text(&1) != nil))
    end)
  end

  defp first_text(tree, selector) do
    tree |> Floki.find(selector) |> Enum.find_value(&text/1)
  end

  defp meta_content(document, property) do
    document
    |> Floki.find("meta[property='#{property}']")
    |> Floki.attribute("content")
    |> Enum.find_value(&clean_text/1)
  end

  # Element text with whitespace-separated children, normalized; nil when empty.
  defp text(node) do
    node |> Floki.text(sep: " ") |> clean_text()
  end

  defp clean_text(nil), do: nil

  defp clean_text(str) when is_binary(str) do
    case str |> String.split() |> Enum.join(" ") do
      "" -> nil
      normalized -> normalized
    end
  end

  defp downcase(nil), do: nil
  defp downcase(str), do: String.downcase(str)

  defp regex_capture(nil, _regex), do: nil

  defp regex_capture(text, regex) do
    case Regex.run(regex, text) do
      [_, value | _] -> value
      _ -> nil
    end
  end
end
