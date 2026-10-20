defmodule PrismaticCore.Lang.Sentiment.Czech do
  @moduledoc """
  Lexicon-based sentiment scoring for Czech text.

  The lexicon and the scoring formula were previously private to the Czech media
  connector, reachable only by crawling news sites. They are a language resource,
  not a property of one data source, so they live here.

  ## Domain

  The vocabulary is drawn from Czech business and news reporting: `krize`, `skandál`,
  `bankrot`, `zisk`, `růst`. It reads that register well and reads other registers
  badly. Applied to chat, code review or support tickets it fires on almost nothing,
  and the returned `:support` says so rather than letting a score built from two
  incidental words look like a reading of the document.

  Terms are matched on word boundaries by `PrismaticCore.Lang.TermMatcher`, with
  diacritics folded, so the accented lexicon also reaches text typed without
  diacritics — which is how Czech is usually written online.

  ## Inflection

  Czech declines the words this lexicon is made of, and a nominative-only lexicon
  matched as whole words reads `"podezření z podvodu"` as neutral. So the content
  lists (positive, negative, intensifiers) are mostly **stems** — terms ending in `*`
  that match any word starting with them (`"podvod*"` reaches `podvodu`, `podvodem`,
  `podvodník`). A word boundary is still required on the left, which is what keeps
  `"kvalitn*"` out of `"nekvalitní"` and `"úspěch*"` out of `"neúspěch"`.

  Negations stay **whole words**. They are short, and as stems they would swallow
  ordinary words: `"ne*"` starts half the Czech vocabulary. Declined forms of
  `žádný` are listed explicitly instead.

  Negations are also matched **without folding**. Folded, the pronoun `ně` ("pro
  ně", "na ně", "o ně": for/on/about them) is the negation `ne`, so every such phrase
  would count as a negation and flip a weak reading. The list therefore carries each
  negation twice where the spellings differ, accented and as typed without
  diacritics (`není` and `neni`). Text typed without diacritics stays ambiguous:
  there "pro ne" is read as a negation, because it is spelled like one.

  Where a folded stem would reach a common unrelated word, the entry lists its
  frequent forms as whole words instead:

  * `dobrý` — the stem `dobr` reaches `dobrovolný` (voluntary)
  * `silný` — the stem `siln` reaches `silnice` (road)
  * `pád` — the stem `pád` folds to `pad` and reaches `padesát` (fifty)
  * `výhodný` — the stem `výhodn` folds to `vyhodn` and reaches `vyhodnocení`
    (evaluation) and `vyhodnotit` (to evaluate)
  * `krize` — the stem `kriz` reaches `křižovatka` (crossroads), `kříž` (cross) and
    the surname `Křížek`
  * `problém` — the stem `problém` reaches the neutral `problematika` (subject
    area); `problémov*` and `problematick*` stay stems
  * `cena` — kept as a whole word; it also means *price*, a known false positive
    inherited from the original lexicon

  `závažný` (serious) is not in the lexicon at all: folded, every form of it is
  identical to the matching form of `závazný` (binding), so no spelling of it
  avoids reading *závazná smlouva* (a binding contract) as negative.

  Known collisions that remain:

  * `"zisk*"` reaches `získat` (to obtain)
  * `"růst*"` reaches `rustikální` (rustic)
  * `"škod*"` reaches the brand `Škoda`
  * the intensifier `"silně"` folds to the adjective form `"silné"`
  * `"krizi"` folds to `kříži` and `"krizový"` to `křížový` (both rare)
  * the intensifier `"zásadn*"` reaches `zasadnout` (to sit down at)
  * `"kritick*"` also reads the neutral *kritická infrastruktura*
  * `"kritick*"` is both a negative term and an intensifier, as `kritický` was in both
    of the Czech media connector's original lists: one `kritický` lowers the balance
    and also raises the multiplier

  No stem in a list is a prefix of another entry in the same list, so one word never
  counts twice within a list.

  Forms that differ only in accents are listed once (`problému` also reads
  `problémů`), since folding makes them one entry.

  Each entry counts once however many of its forms occur, but two listed forms of
  one word (`dobrý` and `dobrá`) count as two entries, as `úspěch` and `úspěšný`
  always did.

  ## Scoring

  The score is the balance of distinct positive and negative terms present, scaled
  by intensifiers and adjusted by negations, clamped to `[-1.0, 1.0]`:

      base       = (positive - negative) / max(positive + negative, 1)
      multiplier = 1.0 + 0.2 * intensifiers
      score      = clamp(negation_adjusted(base) * multiplier)

  Negation flips a weak reading (`abs(base) < 0.3`) and damps a strong one by 10 %
  per distinct negation, to no less than half: a strong reading is never zeroed or
  inverted by a long text with many negation words. That
  branch is why word-boundary matching matters here more than anywhere else on the
  platform: under substring matching the negation `"ne"` matched inside `"nemůže"`,
  `"nejdříve"`, `"nebezpečný"` and — once diacritics are folded — `"jedne"`, and
  `"bez"` matched inside `"bezpečný"`, so negation fired on nearly every Czech
  sentence and inverted the sign of weak readings. Substring matching also counted
  the positive `"kvalitní"` inside the negative `"nekvalitní"`.

  ## Support

  `:support` reports whether the lexicon reached the text at all.

  * `:none` — no sentiment term present; `score` is `0.0` and carries no information
  * `:low` — `confidence` below `0.1`: sentiment terms make up less than about 1 % of
    the words; the score rests on very few words of a long text
  * `:ok` — `confidence` of `0.1` or more

  `label` and `support` are read from the `score` and `confidence` that are returned,
  rounded to three and two decimals: a caller that applies the thresholds to the
  returned values gets the same answer. One term in 101 words (0.99 %) therefore
  reports `confidence` 0.1 and `:ok`; one in 106 words reports 0.09 and `:low`.

  `confidence` is the keyword density scaled by 10 and capped at 1.0, so it reaches
  1.0 at 10 % density. Density counts **distinct** lexicon entries, not occurrences,
  as the score does: twenty repetitions of `krize` in 200 words are one entry, 0.5 %,
  `:low`. It measures how much of the lexicon's variety the text carries, so a long
  article drifts toward `:low` however often it repeats one word. `:ok` therefore does not mean the reading is strong: one term
  in a 50-word excerpt is `:ok` with `confidence` 0.2. Read `confidence` as well when
  a decision depends on the score.

  Callers that display or act on a score are expected to check it. A number computed
  from two words in a thousand is not wrong, it is unsupported, and those are
  different failures needing different responses.

      iex> alias PrismaticCore.Lang.Sentiment.Czech
      iex> Czech.score("Firma hlásí rekordní zisk a růst").label
      "positive"

      iex> alias PrismaticCore.Lang.Sentiment.Czech
      iex> Czech.score("Ahoj, mrknu na to a dam vedet").support
      :none
  """

  alias PrismaticCore.Lang.TermMatcher

  @positive ~w(
    úspěch* úspěšn* vynikající* skvěl* výborn* perfektn*
    dobrý dobrá dobré dobrého dobrou dobrým dobrých
    zisk* růst* zvýšen* pozitivn* optimistick* nadějn* přízniv*
    pokrok* vylepšen* zlepšen* kvalitn* efektivn*
    výhodný výhodná výhodné výhodného výhodnému výhodnou výhodným výhodných
    výhodnějš*
    spolehliv* důvěryhodn* inovativn* modern* profesionáln*
    oceněn* cena vítěz* triumf*
    prosper* boom* expanz* rozvoj*
    silný silná silného silnou silným silných
    stabiln*
  )

  @negative ~w(
    problém problému problémem problémy problémům problémech
    problémov* problematick*
    krize krizi krizemi krizích krizím
    krizový krizová krizové krizového krizovou krizovým krizových krizovém
    potíž* skandál* korupc* podvod*
    ztrát* pokles* pád pádu pádem snížen* negativn* pesimistick*
    špatn* nekvalitn* kritick* nebezpeč*
    rizik* hrozb* varován* katastrof*
    selhán* neúspěch* chyb* omyl* porušen*
    škod* toxick* nezákonn* ilegáln*
    bankrot* úpad* krach* kolaps* devastac*
  )

  @intensifiers ~w(
    velmi velice extrémn* mimořádn* silně značn*
    obrovsk* masivn* dramatick* zásadn* kritick*
  )

  # Matched with fold: false (see "Inflection"), so both spellings are listed.
  @negations ~w(
    ne není neni nejsou nikdy nic ani bez
    žádný žádná žádné žádného žádnou žádnému žádným žádných žádní
    zadny zadna zadne zadneho zadnou zadnemu zadnym zadnych zadni
  )

  @typedoc "How much of the text the lexicon actually reached."
  @type support :: :none | :low | :ok

  @typedoc "A sentiment reading with the counts it was derived from."
  @type reading :: %{
          score: float(),
          label: String.t(),
          confidence: float(),
          support: support(),
          details: %{
            positive_keywords: non_neg_integer(),
            negative_keywords: non_neg_integer(),
            intensifiers: non_neg_integer(),
            negations: non_neg_integer()
          }
        }

  @doc """
  Returns the four term lists this module scores with.

  Exposed so callers can measure the lexicon's reach over their own corpus with
  `PrismaticCore.Lang.TermMatcher.coverage/3` before trusting any score from it.
  Entries ending in `*` are stems; pass the lists to `TermMatcher` unchanged, except
  that `negations` is matched with `fold: false`.

      iex> lexicon = PrismaticCore.Lang.Sentiment.Czech.lexicon()
      iex> "bankrot*" in lexicon.negative
      true
      iex> "ne" in lexicon.negations
      true
  """
  @spec lexicon() :: %{
          positive: [String.t()],
          negative: [String.t()],
          intensifiers: [String.t()],
          negations: [String.t()]
        }
  def lexicon do
    %{
      positive: @positive,
      negative: @negative,
      intensifiers: @intensifiers,
      negations: @negations
    }
  end

  @doc """
  Scores `text` and reports how well the lexicon supported that score.

      iex> alias PrismaticCore.Lang.Sentiment.Czech
      iex> reading = Czech.score("Skandál a korupce, obrovský podvod")
      iex> reading.label
      "negative"
      iex> reading.details.intensifiers
      1

  An empty or unrelated text scores neutral with no support:

      iex> alias PrismaticCore.Lang.Sentiment.Czech
      iex> Czech.score("")
      %{score: 0.0, label: "neutral", confidence: 0.0, support: :none,
        details: %{positive_keywords: 0, negative_keywords: 0, intensifiers: 0, negations: 0}}
  """
  @spec score(String.t()) :: reading()
  # DECISION:LOCAL_OK lexicon sentiment measurement of text, not a verdict — #2135 — 2026-10-20
  def score(text) when is_binary(text) do
    matchers = matchers()
    positive = TermMatcher.count_terms(text, matchers.positive)
    negative = TermMatcher.count_terms(text, matchers.negative)
    intensifiers = TermMatcher.count_terms(text, matchers.intensifiers)
    negations = TermMatcher.count_terms(text, matchers.negations)

    base = (positive - negative) / max(positive + negative, 1)
    adjusted = apply_negation(base, negations)
    raw = adjusted * (1.0 + intensifiers * 0.2)
    # Rounded before the label and support are derived from them, so the returned
    # fields agree with the documented thresholds (an unrounded 0.4003 used to report
    # score 0.4 with label "positive", whose rule is score > 0.4).
    score = raw |> max(-1.0) |> min(1.0) |> Float.round(3)

    total_words = length(TermMatcher.tokenize(text))
    density = (positive + negative) / max(total_words, 1)
    confidence = 1.0 |> min(density * 10) |> Float.round(2)

    %{
      score: score,
      label: label_for(score),
      confidence: confidence,
      support: support_for(positive + negative, confidence),
      details: %{
        positive_keywords: positive,
        negative_keywords: negative,
        intensifiers: intensifiers,
        negations: negations
      }
    }
  end

  # ── internal ──────────────────────────────────────────────────────────────

  # The four lexicons compiled once per VM: about 170 regular expressions that a
  # plain list would recompile on every score/1. Compiled regexes cannot live in a
  # module attribute, so they are kept in :persistent_term, written once on first use.
  # The key carries a hash of the lexicon, so a reloaded module with a changed
  # lexicon compiles afresh instead of reading the old matchers.
  # Concurrent first calls may each compile and put; the cost is one extra compile and
  # a persistent_term GC pass, once per VM.
  @lexicon_hash :erlang.phash2({@positive, @negative, @intensifiers, @negations})
  @matchers_key {__MODULE__, :matchers, @lexicon_hash}

  @spec matchers() :: %{
          positive: TermMatcher.t(),
          negative: TermMatcher.t(),
          intensifiers: TermMatcher.t(),
          negations: TermMatcher.t()
        }
  defp matchers do
    case :persistent_term.get(@matchers_key, nil) do
      nil ->
        compiled = %{
          positive: TermMatcher.compile(@positive),
          negative: TermMatcher.compile(@negative),
          intensifiers: TermMatcher.compile(@intensifiers),
          negations: TermMatcher.compile(@negations, fold: false)
        }

        :persistent_term.put(@matchers_key, compiled)
        compiled

      compiled ->
        compiled
    end
  end

  @spec apply_negation(float(), non_neg_integer()) :: float()
  defp apply_negation(base, 0), do: base

  # Nothing to flip: negating 0.0 would yield -0.0, which is not equal under ===.
  defp apply_negation(base, _negations) when base == 0, do: 0.0

  # A negation flips a weak reading outright and only damps a strong one.
  defp apply_negation(base, _negations) when abs(base) < 0.3, do: -base

  defp apply_negation(base, negations), do: base * max(1.0 - negations * 0.1, 0.5)

  @spec label_for(float()) :: String.t()
  defp label_for(score) when score > 0.4, do: "positive"
  defp label_for(score) when score > 0.1, do: "slightly_positive"
  defp label_for(score) when score < -0.4, do: "negative"
  defp label_for(score) when score < -0.1, do: "slightly_negative"
  defp label_for(_score), do: "neutral"

  # confidence = density * 10 rounded to two decimals, so `confidence < 0.1` is a
  # keyword density below 0.95 %.
  @spec support_for(non_neg_integer(), float()) :: support()
  defp support_for(0, _confidence), do: :none
  defp support_for(_hits, confidence) when confidence < 0.1, do: :low
  defp support_for(_hits, _confidence), do: :ok
end
