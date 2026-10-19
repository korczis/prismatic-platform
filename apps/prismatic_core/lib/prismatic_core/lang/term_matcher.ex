defmodule PrismaticCore.Lang.TermMatcher do
  @moduledoc """
  Whole-word lexicon matching with diacritics folding and support reporting.

  Lexicon-driven analysers across the platform decide whether a term occurs in a text.
  Doing that with `String.contains?/2` is substring matching, which is wrong for any
  inflected language and silently corrupts scores: the Czech negation `"ne"` matches
  inside `"nemůže"`, `"nejdřív"` and `"jedné"`, so a negation counter never reaches zero
  and sentiment flips sign. This module replaces that with Unicode-aware boundaries.

  Two properties make it usable on real user-generated text:

  * **Folding** — Czech is frequently typed without diacritics. Folding compares
    `"nezaplacené"` and `"nezaplacene"` as the same term.
  * **Support** — a lexicon that fires on 2 % of the corpus is not measuring the corpus.
    `coverage/3` reports that share so callers can refuse to emit a confident number.

  ## Matching rules

  A term matches when it appears delimited by non-word characters, where a word
  character is any Unicode letter, digit or underscore. Multi-word terms tolerate
  arbitrary whitespace between their parts, so `"za kazdou cenu"` matches text that
  wrapped the phrase across a newline.

      iex> alias PrismaticCore.Lang.TermMatcher
      iex> TermMatcher.contains_term?("nemuze to byt", "ne")
      false
      iex> TermMatcher.contains_term?("ne, to nejde", "ne")
      true

  ## Stems

  Czech declines nouns and adjectives, so a lexicon of nominative forms matched as
  whole words misses most of what it is meant to find: `"podvod"` does not occur in
  `"podezření z podvodu"`. A term ending in `*` is a **stem**: it matches any word that
  *starts* with it, and still requires a word boundary before it. The boundary is what
  keeps the stem `"kvalitn*"` out of `"nekvalitní"`, which substring matching could not.

      iex> alias PrismaticCore.Lang.TermMatcher
      iex> TermMatcher.contains_term?("podezření z podvodu", "podvod*")
      true
      iex> TermMatcher.contains_term?("podezření z podvodu", "podvod")
      false
      iex> TermMatcher.contains_term?("nekvalitní výrobek", "kvalitn*")
      false

  Use whole words for short function words (negations, particles) whose stems would
  swallow unrelated words, and stems for content words. In a multi-word term only the
  last word is a stem. `matched_terms/3` reports a stem with its trailing `*`.

  ## Performance

  Every term compiles to one regular expression. Compile the lexicon once with
  `compile/2` and reuse the result; passing a plain list to `count_terms/3` and friends
  recompiles on every call, which is acceptable for one-off checks and wasteful in a loop.
  """

  @word_char "[\\p{L}\\p{N}_]"
  @combining_marks ~r/[\x{0300}-\x{036F}]/u
  @token_separator ~r/[^\p{L}\p{N}_]+/u
  @whitespace ~r/\s+/u

  @enforce_keys [:patterns, :fold]
  defstruct [:patterns, :fold]

  @typedoc "A lexicon compiled to one regular expression per term."
  @type t :: %__MODULE__{patterns: [{String.t(), Regex.t()}], fold: boolean()}

  @typedoc "A lexicon, either raw terms or already compiled."
  @type lexicon :: [String.t()] | t()

  @typedoc """
  Options accepted by every public function.

  * `:fold` — strip diacritics before comparing, defaults to `true`.
  """
  @type opts :: [fold: boolean()]

  @typedoc "How much of a corpus the lexicon actually reaches."
  @type support :: %{
          documents: non_neg_integer(),
          matched_documents: non_neg_integer(),
          ratio: float()
        }

  @doc """
  Strips diacritics from `text`, leaving the base letters.

      iex> PrismaticCore.Lang.TermMatcher.fold("Nezaplacené faktury")
      "Nezaplacene faktury"

      iex> PrismaticCore.Lang.TermMatcher.fold("k8s")
      "k8s"
  """
  @spec fold(String.t()) :: String.t()
  def fold(text) when is_binary(text) do
    text
    |> String.replace_invalid()
    |> String.normalize(:nfd)
    |> String.replace(@combining_marks, "")
  end

  @doc """
  Downcases `text` and, unless `fold: false`, strips its diacritics.

  The text is first put in Unicode NFC, so a decomposed `ně` (`n`, `e`, U+030C, as
  the macOS clipboard and some PDF extractors produce it) compares as the composed
  one even with `fold: false`; otherwise the combining mark would end the word after
  `ne`. Invalid UTF-8, common in scraped pages, is replaced with U+FFFD rather than
  raising.

      iex> PrismaticCore.Lang.TermMatcher.normalize("Příliš Žluťoučký")
      "prilis zlutoucky"

      iex> PrismaticCore.Lang.TermMatcher.normalize("Příliš", fold: false)
      "příliš"
  """
  @spec normalize(String.t(), opts()) :: String.t()
  def normalize(text, opts \\ []) when is_binary(text) and is_list(opts) do
    downcased =
      text
      |> String.replace_invalid()
      |> String.normalize(:nfc)
      |> String.downcase()

    if fold?(opts), do: fold(downcased), else: downcased
  end

  @doc """
  Splits `text` into word tokens, dropping punctuation and whitespace.

      iex> PrismaticCore.Lang.TermMatcher.tokenize("Ahoj, jak se máš?")
      ["ahoj", "jak", "se", "mas"]

      iex> PrismaticCore.Lang.TermMatcher.tokenize("   ")
      []
  """
  @spec tokenize(String.t(), opts()) :: [String.t()]
  def tokenize(text, opts \\ []) when is_binary(text) and is_list(opts) do
    text
    |> normalize(opts)
    |> String.split(@token_separator, trim: true)
  end

  @doc """
  Compiles `terms` into a reusable matcher.

  Terms without a letter or digit (blank or punctuation-only) are dropped and
  duplicates collapse, so the compiled lexicon carries each distinct term exactly once.

      iex> matcher = PrismaticCore.Lang.TermMatcher.compile(["problém", "problém", ""])
      iex> length(matcher.patterns)
      1
  """
  @spec compile(lexicon(), opts()) :: t()
  def compile(lexicon, opts \\ [])

  def compile(%__MODULE__{fold: fold} = matcher, opts) when is_list(opts) do
    case Keyword.fetch(opts, :fold) do
      {:ok, requested} when requested != fold ->
        raise ArgumentError,
              "matcher was compiled with fold: #{fold}, but fold: #{requested} was requested"

      _ ->
        matcher
    end
  end

  def compile(terms, opts) when is_list(terms) and is_list(opts) do
    fold = fold?(opts)

    patterns =
      terms
      |> Enum.map(&normalize(&1, fold: fold))
      |> Enum.map(&parse_term/1)
      # A term with no word character ("", "-", "!") is not a word: an empty one
      # matches at every position, and a punctuation-only one matches every dash or
      # exclamation mark. Drop both rather than let them report coverage.
      |> Enum.filter(fn {_term, parts, _mode} -> Enum.any?(parts, &word_content?/1) end)
      |> Enum.uniq_by(fn {term, _parts, _mode} -> term end)
      |> Enum.map(fn {term, parts, mode} -> {term, pattern_for(parts, mode)} end)

    %__MODULE__{patterns: patterns, fold: fold}
  end

  @doc """
  Returns whether `term` occurs in `text` as a whole word.

      iex> alias PrismaticCore.Lang.TermMatcher
      iex> TermMatcher.contains_term?("Faktura je nezaplacena", "nezaplacená")
      true
      iex> TermMatcher.contains_term?("nezaplacenami", "nezaplacena")
      false
  """
  @spec contains_term?(String.t(), String.t(), opts()) :: boolean()
  def contains_term?(text, term, opts \\ []) when is_binary(text) and is_binary(term) do
    matched_terms(text, [term], opts) != []
  end

  @doc """
  Returns the distinct lexicon terms present in `text`.

      iex> alias PrismaticCore.Lang.TermMatcher
      iex> TermMatcher.matched_terms("krize a podvod", ~w(krize podvod zisk))
      ["krize", "podvod"]
  """
  @spec matched_terms(String.t(), lexicon(), opts()) :: [String.t()]
  def matched_terms(text, lexicon, opts \\ []) when is_binary(text) do
    matcher = compile(lexicon, opts)
    normalized = normalize(text, fold: matcher.fold)

    for {term, pattern} <- matcher.patterns, Regex.match?(pattern, normalized), do: term
  end

  @doc """
  Counts how many distinct lexicon terms occur in `text`.

  This is the corrected replacement for counting via `String.contains?/2`: it counts
  distinct terms, not occurrences, and it will not match inside a longer word (a stem
  matches only at the start of one).

      iex> alias PrismaticCore.Lang.TermMatcher
      iex> TermMatcher.count_terms("nemuze to byt bez nej", ~w(ne bez))
      1
  """
  @spec count_terms(String.t(), lexicon(), opts()) :: non_neg_integer()
  def count_terms(text, lexicon, opts \\ []) when is_binary(text) do
    text |> matched_terms(lexicon, opts) |> length()
  end

  @doc """
  Reports how much of `documents` the lexicon reaches.

  `ratio` is the share of documents in which at least one term fires. A lexicon built
  for one domain applied to another typically lands under `0.1`, which is the signal to
  report low support instead of a confident score.

      iex> alias PrismaticCore.Lang.TermMatcher
      iex> TermMatcher.coverage(["krize v firme", "ahoj", "cau"], ~w(krize))
      %{documents: 3, matched_documents: 1, ratio: 0.3333333333333333}

      iex> PrismaticCore.Lang.TermMatcher.coverage([], ~w(krize))
      %{documents: 0, matched_documents: 0, ratio: 0.0}
  """
  @spec coverage([String.t()], lexicon(), opts()) :: support()
  def coverage(documents, lexicon, opts \\ []) when is_list(documents) do
    matcher = compile(lexicon, opts)
    total = length(documents)

    matched =
      Enum.count(documents, fn document ->
        matched_terms(document, matcher, opts) != []
      end)

    %{
      documents: total,
      matched_documents: matched,
      ratio: if(total == 0, do: 0.0, else: matched / total)
    }
  end

  # ── internal ──────────────────────────────────────────────────────────────

  @spec fold?(opts()) :: boolean()
  defp fold?(opts), do: Keyword.get(opts, :fold, true)

  @spec word_content?(String.t()) :: boolean()
  defp word_content?(part), do: Regex.match?(~r/[\p{L}\p{N}]/u, part)

  # A trailing `*` marks a stem; the term keeps it so callers can tell what matched.
  @spec parse_term(String.t()) :: {String.t(), [String.t()], :word | :stem}
  defp parse_term(term) do
    {body, mode} =
      if String.ends_with?(term, "*") do
        {String.trim_trailing(term, "*"), :stem}
      else
        {term, :word}
      end

    {term, String.split(body, @whitespace, trim: true), mode}
  end

  @spec pattern_for([String.t(), ...], :word | :stem) :: Regex.t()
  defp pattern_for(parts, mode) do
    body = Enum.map_join(parts, "\\s+", &Regex.escape/1)
    tail = if mode == :word, do: "(?!#{@word_char})", else: ""

    Regex.compile!("(?<!#{@word_char})#{body}#{tail}", "u")
  end
end
