# Lexicon matching

How the platform decides that a piece of text contains a term from a word list, why
substring matching gets that wrong, and what to do when you add a lexicon of your own.

## The rule

Match lexicon terms with `PrismaticCore.Lang.TermMatcher`, not with
`String.contains?/2`, `=~` against a plain string, or a hand-rolled equivalent.

```elixir
alias PrismaticCore.Lang.TermMatcher

# wrong: substring match
Enum.count(@markers, &String.contains?(text, &1))

# right: word-boundary match, diacritics folded
TermMatcher.count_terms(text, @markers)
```

Comparing a token against a list is already correct and does not need changing:

```elixir
# fine: exact token comparison
tokens = TermMatcher.tokenize(text)
Enum.count(tokens, &(&1 in @lexicon))
```

Matching fixed phrases that come from our own data (for example a registry's
canonical wording) is not lexicon matching and may stay on `String.contains?/2`.

## Why

`String.contains?/2` is substring matching. A lexicon term fires inside longer words,
and the shorter the term, the more often that happens. Counters built on it do not
fail loudly. They return a plausible number that is wrong.

The Czech media sentiment scorer (#2078) is the worked case:

| Term | Fired inside | Consequence |
|------|--------------|-------------|
| `"ne"` (negation) | nemůže, nejdříve, nekvalitní, nebezpečný, jedné | The negation branch ran on almost every sentence and flipped weak readings: 2 positive and 3 negative terms gave -0.2, reported as +0.2 `slightly_positive` |
| `"bez"` (negation) | bezpečný, nebezpečný | Same flip |
| `"kvalitní"` (positive) | nekvalitní | A negative word also counted as positive and cancelled itself |

## Diacritics

`TermMatcher` folds diacritics on both sides of the comparison, so an accented
lexicon reaches text typed without accents. Czech written online is often
unaccented, and an accented lexicon matched literally reaches almost none of it.

```elixir
TermMatcher.contains_term?("faktura je nezaplacena", "nezaplacená")  # => true
```

Pass `fold: false` when the accents must be significant. Folding has a cost: words
that differ only in accents collide (`získat` and `zisk*`, `silně` and `silné`).

## Inflection: stems

Czech declines nouns and adjectives. A nominative lexicon matched as whole words
misses most of what it is meant to find: `podvod` does not occur in *podezření z
podvodu*, and `krize` does not occur in *v krizi*. Substring matching found some of
these forms by accident (`podvodu`), missed others (`krizi`, `ztráty`), and paid for
it with the false hits above.

A term ending in `*` is a stem. It matches any word that starts with it and still
needs a word boundary on the left:

```elixir
TermMatcher.contains_term?("podezření z podvodu", "podvod*")  # => true
TermMatcher.contains_term?("nekvalitní výrobek", "kvalitn*")   # => false
```

Guidelines, as applied in `PrismaticCore.Lang.Sentiment.Czech`:

1. Use stems for content words (nouns, adjectives, adverbs).
2. Keep short function words (negations, particles) as whole words. `"ne*"` would
   match half the vocabulary. List their declined forms explicitly (`žádný`,
   `žádná`, `žádné`, ...).
3. Before adding a stem, fold it and ask which common words start with it. Where
   the answer is bad (`dobr` reaches `dobrovolný`, `siln` reaches `silnice`, `pád`
   folds to `pad` and reaches `padesát`, `výhodn` reaches `vyhodnocení`, `kriz`
   reaches `křižovatka`), list the forms as whole words instead. When even the
   whole words collide after folding (`závažný` and `závazný` fold to the same
   string), leave the term out.
4. Make sure no stem is a prefix of another entry in the same list, or one word
   counts twice. `Sentiment.Czech`'s test suite checks this for its lexicon.

## Support

A lexicon that fires on 2 % of a corpus is not measuring that corpus. Check before
you trust a score:

```elixir
TermMatcher.coverage(documents, lexicon)
# => %{documents: 3, matched_documents: 1, ratio: 0.3333333333333333}
```

`PrismaticCore.Lang.Sentiment.Czech` reports this per document as `:support`:

* `:none`: no term present, so the score carries no information
* `:low`: the returned `confidence` is below 0.1, so sentiment terms are under
  about 1 % of the words and the score rests on very few words of a long text
* `:ok`: the returned `confidence` is 0.1 or more

`:ok` is a floor, not a strength: one term in a 50-word excerpt is `:ok` with
`confidence` 0.2 (`confidence` is density times 10, capped at 1.0, rounded to two
decimals). `label` and `:support` are derived from the rounded `score` and
`confidence`, so the thresholds hold on the values a caller sees.

Anything that displays or acts on a lexicon score is expected to read it.

## Adding a lexicon

1. Put it where it can be reached and tested. A language resource belongs in
   `PrismaticCore.Lang`, not in a private function of whichever module first needed
   it. The Czech sentiment lexicon lived as a `defp` inside a news crawler, which is
   why its test suite ended up scoring a pasted copy of the function.
2. Expose the term lists, so callers can measure coverage over their own corpus
   (`PrismaticCore.Lang.Sentiment.Czech.lexicon/0`).
3. Name the domain in the moduledoc. A lexicon built for news reads news.
4. Watch the short terms. List the shortest entries and ask what they occur inside.
5. Suffixes are not terms. `"n't"` has no left word boundary and never matches as a
   whole word; spell out the contractions instead.

## Known remaining sites

Only the Czech media connector uses `TermMatcher` so far. These lexicon sites still
match substrings and are not changed by #2078; rewiring them changes their outputs,
including CER `nominee_risk` shell verdicts, so it is tracked as a separate follow-up:

| Site | Example |
|------|---------|
| `prismatic` `prismatic_crisis/psych_profiler.ex` | marker `"now"` fires inside `know` |
| `prismatic` `prismatic_crisis/communication_analyzer.ex` | marker lists |
| `prismatic_cer` `nominee_risk.ex` | legal titles and business activity lexicons |
| `prismatic_dd` `decision/signal_analyzer.ex` | urgency markers |
| `prismatic_3nl` `qeve_bridge.ex` | `"no"` fires inside `know`, `now` |
| `prismatic` `adr/mcp_integration.ex` | keyword counts |
| `prismatic` `agents/validation/lean4_engine/proof_synthesizer.ex` | `"not"` fires inside `nothing` |

This list is not exhaustive: `Enum.count(..., &String.contains?(...))` has many more
hits under the apps' `lib/` trees (`git grep -n 'String.contains?' -- apps | grep /lib/`
measures them). Not every hit is a lexicon lookup.

## See also

* `PrismaticCore.Lang.TermMatcher`: the matcher
* `PrismaticCore.Lang.Sentiment.Czech`: a lexicon with stems and support reporting
* `.claude/rules/osint-evidence.md`: evidence standards for anything derived from
  these scores
