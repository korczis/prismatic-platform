defmodule PrismaticOsintSources.Sanctions.NameMatch do
  @moduledoc """
  Shared name-matching rules for the sanctions screening adapters
  (OFAC SDN, UN, EU).

  ## Why this module exists

  The three sanctions adapters each carried their own copy of the same fuzzy
  matcher, and the same three defects with it. Measured 2026-08-01:

      UNSanctions.search("GMR GAS")
      #=> Somali individuals, similarity 0.78

      OfacSdn.search("GMR GAS s.r.o.")
      #=> 9 matches

  "GMR GAS" is a Czech gas-regulator manufacturer. Nothing about it is
  sanctioned by anyone. The matches came from:

  1. **A Jaro threshold of 0.70.** `String.jaro_distance/2` is generous on
     short strings over a shared alphabet - it is a typo metric, not an
     identity metric. At 0.70 a three-word Czech company name reaches the same
     score as a genuine transliteration variant.

  2. **An unconditional +0.1 containment boost.** Any substring relation added
     a tenth of a point, so the UN alias `"Gure GAP"` scored against
     `"gmr gas"` on top of an already-loose Jaro.

  3. **No entity-type discrimination.** A query carrying a legal-form suffix
     is unambiguously a company, and was still matched against the names of
     sanctioned natural persons.

  In a screening pipeline a false positive against a sanctions list is the
  most damaging output the system can produce: it accuses a named party of
  something with legal consequences. The defaults here are therefore
  deliberately conservative, and callers must opt into looseness rather than
  out of it.

  ## How the three defects are fixed, and where

  Defect 3 is fixed by `compatible?/2`, which **all three** adapters now
  consult: a query carrying a legal-form suffix no longer matches sanctioned
  natural persons, which is the "GMR GAS s.r.o." against Somali individuals
  case. EU was migrated off its own private matcher to get this.

  Defects 1 and 2 are fixed here — `@default_threshold` is 0.90 and
  `containment_bonus/2` is bounded and proportionate.

  The 0.90 bar reaches the adapters as a **grade, not a cutoff**. Each result
  carries `:match_verdict` from `classify/1`, while the collection floor stays
  at 0.70. Raising the floor to 0.90 instead would drop partial names that 0.70
  catches ("Ivan Sidorov" against a fuller record), trading false positives for
  silent misses — the worse failure in screening. Grading keeps both: the
  company-versus-company false positive is no longer auto-reportable, and the
  partial name still surfaces for a person to judge.

  Callers must therefore read `:match_verdict`, not `:similarity_score` alone.
  Note that an adapter's own `confidence` bands answer a different question
  (how strong is this hit) than the verdict does (may it be reported without a
  human), and the two can disagree by design.

  ## What this module does NOT fix

  It scores names. It cannot tell you that two different people share one, nor
  that a sanctioned party is trading under a name not on any list.

  ## What "no match" means

  A clean screening result and a failure to screen are different outcomes.
  This module only ever answers the first question; adapters must not turn a
  fetch or parse failure into an empty match list.
  """

  # 0.90 is the auto-report bar and it is deliberately strict: above it, a hit is
  # reported as a match without a human in the loop.
  #
  # It does NOT tolerate transliteration variance, and the comment that used to
  # claim it did was wrong on its own example: String.jaro_distance/2 scores
  # "mohammed" against "muhammad" at 0.8333. Every such pair sat below both bars
  # and was silently discarded — in a screening system, exactly the miss that
  # matters.
  @default_threshold 0.90

  # The human-review band. Set below the transliteration example above, so
  # "Mohammed"/"Muhammad" and its kin surface for a person to judge instead of
  # disappearing. Never auto-reported as a match.
  @review_threshold 0.82

  @typedoc """
  Grade a caller must act on, produced by `classify/1`.

  `:match` is auto-reportable. `:review` requires a human decision and must be
  surfaced, never reported as a match and never dropped. `:no_match` is below
  the review band and is only ever seen by callers that collect below it.
  """
  @type verdict :: :match | :review | :no_match

  # Shorter normalized queries carry too little signal to fuzzy match at all.
  @min_query_length 4

  # A containment relation only counts when the contained side is a
  # substantial part of the other, not an incidental short run of letters.
  @containment_min_ratio 0.6
  @containment_min_length 8
  @containment_boost 0.05

  @legal_form_patterns [
    ~r/\bs\.?\s?r\.?\s?o\.?\b/iu,
    ~r/\ba\.?\s?s\.?\b/iu,
    ~r/\bspol\.?\s+s\s+r\.?\s?o\.?\b/iu,
    ~r/\bz\.?\s?s\.?\b/iu,
    ~r/\bo\.?\s?p\.?\s?s\.?\b/iu,
    ~r/\bk\.?\s?s\.?\b/iu,
    ~r/\bv\.?\s?o\.?\s?s\.?\b/iu,
    ~r/\b(llc|ltd|limited|inc|incorporated|corp|corporation|plc|gmbh|ag|sa|sas|sarl|bv|nv|oy|ab|as|aps|spa|srl|sp\s?z\s?o\s?o|pte|pty|kft|zrt|ooo|oao|pao|zao)\b/iu,
    ~r/\b(holding|holdings|group|trust|foundation|nadace|fond|banka|bank)\b/iu
  ]

  @doc """
  Default minimum score for something to be reported as a match.
  """
  @spec default_threshold() :: float()
  def default_threshold, do: @default_threshold

  @doc """
  Score band below `default_threshold/0` that is worth human review.
  """
  @spec review_threshold() :: float()
  def review_threshold, do: @review_threshold

  @doc """
  Whether a query string names a legal person rather than a natural one.

  Decided from legal-form markers only. A company whose name carries no such
  marker is reported as `:unknown`, and `compatible?/2` then allows both - the
  point is to suppress provably wrong matches, not to guess.

      iex> NameMatch.subject_kind("GMR GAS s.r.o.")
      :legal_person

      iex> NameMatch.subject_kind("Bashir Mohamed Mahamoud")
      :unknown
  """
  @spec subject_kind(String.t()) :: :legal_person | :unknown
  def subject_kind(name) when is_binary(name) do
    if Enum.any?(@legal_form_patterns, &Regex.match?(&1, name)) do
      :legal_person
    else
      :unknown
    end
  end

  def subject_kind(_), do: :unknown

  @doc """
  Whether an entry of `entry_type` can possibly be the subject described by
  `query`.

  A query that is explicitly a legal person never matches a sanctioned
  natural person. Everything else stays permitted.
  """
  @spec compatible?(String.t(), atom()) :: boolean()
  def compatible?(query, entry_type) do
    case {subject_kind(query), entry_type} do
      {:legal_person, :individual} -> false
      _ -> true
    end
  end

  @doc """
  Similarity of two already-normalized names, in `0.0..1.0`.

  Jaro distance, plus a small bounded bonus when one name genuinely contains
  the other. Returns `0.0` for anything too short to be meaningful.
  """
  @spec score(String.t(), String.t()) :: float()
  def score(query, candidate) when is_binary(query) and is_binary(candidate) do
    cond do
      not (String.valid?(query) and String.valid?(candidate)) ->
        0.0

      String.length(query) < @min_query_length or String.length(candidate) < @min_query_length ->
        0.0

      true ->
        jaro = String.jaro_distance(query, candidate)
        min(jaro + containment_bonus(query, candidate), 1.0)
    end
  end

  def score(_, _), do: 0.0

  @doc """
  Classify a score against the two bars.

  `:match` is auto-reportable. `:review` is the band a person must judge — it is
  NOT a match and must never be reported as one, but it must not be dropped
  either: transliteration variants live here.

  Exists because the review band was previously a documented constant that no
  caller consulted, which made it a comment rather than a behaviour, and left
  every near-miss indistinguishable from an unrelated name.

  ## Examples

      iex> alias PrismaticOsintSources.Sanctions.NameMatch
      iex> NameMatch.classify(0.95)
      :match
      iex> NameMatch.classify(NameMatch.score("mohammed", "muhammad"))
      :review
      iex> NameMatch.classify(0.20)
      :no_match
  """
  @spec classify(float()) :: verdict()
  def classify(score) when is_float(score) do
    cond do
      score >= @default_threshold -> :match
      score >= @review_threshold -> :review
      true -> :no_match
    end
  end

  defp containment_bonus(a, b) do
    {shorter, longer} = if String.length(a) <= String.length(b), do: {a, b}, else: {b, a}

    contained? = String.contains?(longer, shorter)
    long_enough? = String.length(shorter) >= @containment_min_length
    proportionate? = String.length(shorter) / String.length(longer) >= @containment_min_ratio

    if contained? and long_enough? and proportionate?, do: @containment_boost, else: 0.0
  end

  @doc """
  Normalize a name for comparison: casefold, strip punctuation, collapse
  whitespace, fold common diacritics and Cyrillic look-alikes.
  """
  @spec normalize(String.t()) :: String.t()
  def normalize(name) when is_binary(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^\p{L}\p{N}\s]/u, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> transliterate()
  end

  def normalize(_), do: ""

  defp transliterate(name) do
    name
    |> String.replace(~r/[aàáâãäåа]/iu, "a")
    |> String.replace(~r/[eèéêëе]/iu, "e")
    |> String.replace(~r/[iìíîïи]/iu, "i")
    |> String.replace(~r/[oòóôõöо]/iu, "o")
    |> String.replace(~r/[uùúûüу]/iu, "u")
    |> String.replace(~r/[yýÿы]/iu, "y")
    |> String.replace(~r/[cçц]/iu, "c")
    |> String.replace(~r/[nñн]/iu, "n")
    |> String.replace(~r/[sšс]/iu, "s")
    |> String.replace(~r/[zžз]/iu, "z")
    |> String.replace(~r/[bб]/iu, "b")
    |> String.replace(~r/[dд]/iu, "d")
    |> String.replace(~r/[gг]/iu, "g")
    |> String.replace(~r/[kк]/iu, "k")
    |> String.replace(~r/[lл]/iu, "l")
    |> String.replace(~r/[mм]/iu, "m")
    |> String.replace(~r/[pп]/iu, "p")
    |> String.replace(~r/[rр]/iu, "r")
    |> String.replace(~r/[tт]/iu, "t")
    |> String.replace(~r/[vв]/iu, "v")
  end
end
