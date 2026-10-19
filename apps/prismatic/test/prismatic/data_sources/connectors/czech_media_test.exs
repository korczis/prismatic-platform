defmodule Prismatic.DataSources.Connectors.CzechMediaTest do
  @moduledoc """
  Tests for Czech media sentiment analysis, through the connector's own scoring path.

  Every reading here comes from `CzechMedia.add_sentiment_analysis/1`, which is what
  `fetch/2` applies to each scraped article. This suite used to score a copy of the
  scoring function pasted into the test file, so it stayed green whatever the
  connector did (#2078). The lexicon itself is tested in
  `PrismaticCore.Lang.Sentiment.CzechTest`.

  Covers:
  - Positive/negative keyword recognition, including declined forms
  - Diacritic handling (č, ř, ž, ů, etc.)
  - Negation detection on word boundaries
  - Intensifier handling
  - Confidence scoring
  - Telemetry emission
  - Metric aggregation over scored articles
  """

  use ExUnit.Case, async: true

  alias Prismatic.DataSources.Connectors.CzechMedia

  @moduletag :capture_log

  doctest Prismatic.DataSources.Connectors.CzechMedia

  describe "Czech sentiment analysis - positive sentiment" do
    test "detects positive sentiment from Czech keywords" do
      result = test_sentiment("úspěch výborný skvělý perfektní")

      assert result.label in ["positive", "slightly_positive"]
      assert result.score > 0
    end

    test "reads declined forms in a real sentence" do
      # "vynikajícího úspěchu s rekordním ziskem": every term is declined.
      result = test_sentiment("Společnost dosáhla vynikajícího úspěchu s rekordním ziskem.")

      assert result.details.positive_keywords == 3
      assert result.label == "positive"
    end

    test "handles positive keywords with Czech diacritics" do
      # Test with full Czech diacritics
      texts = [
        # Success
        "úspěšný projekt",
        # Excellent results
        "vynikající výsledky",
        # Great growth
        "skvělý růst",
        # Favorable development
        "příznivý vývoj"
      ]

      Enum.each(texts, fn text ->
        result = test_sentiment(text)
        assert result.score > 0, "Expected positive score for: #{text}"
      end)
    end

    test "detects strong positive sentiment with intensifiers" do
      text = "Velmi vynikající a mimořádně úspěšný projekt s obrovským ziskem."

      result = test_sentiment(text)

      # Should have high positive score due to intensifiers
      assert result.score > 0.5
      assert result.label == "positive"
      assert result.details.intensifiers > 0
    end

    test "calculates confidence based on keyword density" do
      # High keyword density
      dense_text = "úspěch úspěch úspěch vynikající perfektní skvělý"
      result_dense = test_sentiment(dense_text)

      # Low keyword density
      sparse_text = "úspěch " <> String.duplicate("neutrální slovo ", 50)
      result_sparse = test_sentiment(sparse_text)

      # Dense text should have higher confidence
      assert result_dense.confidence > result_sparse.confidence
    end
  end

  describe "Czech sentiment analysis - negative sentiment" do
    test "detects negative sentiment from Czech keywords" do
      text = "Společnost čelí vážným problémům a skandálu s poklesem zisku."

      result = test_sentiment(text)

      assert result.label in ["negative", "slightly_negative"]
      assert result.score < 0
    end

    test "handles negative keywords with Czech diacritics" do
      texts = [
        # Quality problem
        "problém s kvalitou",
        # Serious decline
        "závažný pokles",
        # Bad result
        "špatný výsledek",
        # Harmful effect
        "škodlivý účinek"
      ]

      Enum.each(texts, fn text ->
        result = test_sentiment(text)
        assert result.score < 0, "Expected negative score for: #{text}"
      end)
    end

    test "detects strong negative sentiment with intensifiers" do
      text = "Velmi vážný skandál s obrovskými ztrátami a kritickým selháním."

      result = test_sentiment(text)

      # Should have high negative score due to intensifiers
      assert result.score < -0.5
      assert result.label == "negative"
      assert result.details.intensifiers > 0
    end

    test "handles business-specific negative keywords" do
      texts = [
        # Company bankruptcy
        "bankrot společnosti",
        # Market collapse
        "kolaps trhu",
        # Management corruption
        "korupce vedení",
        # Illegal practices
        "nezákonné praktiky"
      ]

      Enum.each(texts, fn text ->
        result = test_sentiment(text)
        assert result.score < -0.3, "Expected strong negative for: #{text}"
      end)
    end
  end

  describe "Czech sentiment analysis - neutral sentiment" do
    test "detects neutral sentiment for non-emotional text" do
      text = "Společnost sídlí v Praze a má 50 zaměstnanců."

      result = test_sentiment(text)

      assert result.label == "neutral"
      assert abs(result.score) < 0.2
    end

    test "balances positive and negative keywords" do
      text = "Projekt má úspěchy i problémy, zisk ale i ztráty."

      result = test_sentiment(text)

      # Mixed sentiment should be neutral
      assert result.label == "neutral" or result.label =~ "slightly"
      assert abs(result.score) < 0.5
    end
  end

  describe "Czech sentiment analysis - negation handling" do
    test "flips weak positive sentiment with negation" do
      # Positive without negation
      positive = test_sentiment("dobrý výsledek")

      # Same with negation
      negative = test_sentiment("není dobrý výsledek")
      negative2 = test_sentiment("ne dobrý výsledek")

      # Negation should reduce or flip score
      assert negative.score < positive.score
      assert negative2.score < positive.score
    end

    test "reduces strong sentiment with negation" do
      # Strong positive
      strong_positive = test_sentiment("vynikající úspěch skvělý")

      # With negation
      with_negation = test_sentiment("není vynikající úspěch skvělý")

      # Negation reduces magnitude but may not fully flip strong sentiment
      assert with_negation.score < strong_positive.score
    end

    test "handles multiple negations" do
      text = "není žádný problém nikdy nezaznamenán"

      result = test_sentiment(text)

      # Multiple negations counted
      assert result.details.negations >= 2
    end

    test "recognizes Czech negation words" do
      negations = [
        # no
        "ne",
        # is not
        "není",
        # are not
        "nejsou",
        # never
        "nikdy",
        # nothing
        "nic",
        # no/none
        "žádný",
        # without
        "bez"
      ]

      Enum.each(negations, fn negation ->
        text = "#{negation} dobrý výsledek"
        result = test_sentiment(text)

        assert result.details.negations > 0,
               "Expected negation detection for: #{negation}"
      end)
    end
  end

  describe "Czech sentiment analysis - intensifier handling" do
    test "amplifies sentiment with intensifiers" do
      # Base sentiment must be below the 1.0 clamp, or amplification cannot show:
      # 2 positive and 1 negative term give 0.333.
      base = test_sentiment("dobrý a skvělý výsledek, ale problém")

      # With intensifier
      intensified = test_sentiment("velmi dobrý a skvělý výsledek, ale problém")
      intensified2 = test_sentiment("extrémně dobrý a skvělý výsledek, ale problém")

      # Intensifiers should increase magnitude
      assert abs(intensified.score) > abs(base.score)
      assert abs(intensified2.score) > abs(base.score)
    end

    test "recognizes Czech intensifiers" do
      intensifiers = [
        # very
        "velmi",
        # greatly
        "velice",
        # extremely
        "extrémně",
        # extraordinarily
        "mimořádně",
        # strongly
        "silně",
        # considerably
        "značně",
        # huge
        "obrovský",
        # massive
        "masivní",
        # dramatic
        "dramatický",
        # fundamental
        "zásadní",
        # critical
        "kritický"
      ]

      Enum.each(intensifiers, fn intensifier ->
        text = "#{intensifier} dobrý výsledek"
        result = test_sentiment(text)

        assert result.details.intensifiers > 0,
               "Expected intensifier detection for: #{intensifier}"
      end)
    end

    test "applies intensifier multiplier correctly" do
      # Single intensifier
      single = test_sentiment("velmi dobrý výsledek")

      # Multiple intensifiers
      multiple = test_sentiment("velmi extrémně mimořádně dobrý výsledek")

      # More intensifiers = higher multiplier
      assert abs(multiple.score) >= abs(single.score)
    end
  end

  describe "Czech sentiment analysis - complex scenarios" do
    test "handles real Czech news headline - positive" do
      headline = "České firmy dosáhly rekordního růstu s vynikajícími výsledky"

      result = test_sentiment(headline)

      assert result.label in ["positive", "slightly_positive"]
      assert result.score > 0
      assert result.confidence > 0
    end

    test "handles real Czech news headline - negative" do
      headline = "Skandál korupce způsobil vážné problémy a ztráty"

      result = test_sentiment(headline)

      assert result.label in ["negative", "slightly_negative"]
      assert result.score < 0
    end

    test "handles mixed sentiment in longer text" do
      text = """
      Společnost XYZ oznámila vynikající výsledky za první čtvrtletí s růstem zisku,
      ale zároveň čelí vážným problémům s poklesem tržního podílu a skandálem vedení.
      """

      result = test_sentiment(text)

      # Should detect both positive and negative
      assert result.details.positive_keywords > 0
      assert result.details.negative_keywords > 0

      # Net sentiment depends on balance
      assert is_float(result.score)

      assert result.label in [
               "positive",
               "negative",
               "neutral",
               "slightly_positive",
               "slightly_negative"
             ]
    end

    test "handles all-caps text" do
      text = "VELMI VYNIKAJÍCÍ ÚSPĚCH"

      result = test_sentiment(text)

      # Lowercase conversion should still detect keywords
      assert result.score > 0
      assert result.details.positive_keywords > 0
    end

    test "handles empty and whitespace-only text" do
      empty_result = test_sentiment("")
      whitespace_result = test_sentiment("   \n\t   ")

      assert empty_result.label == "neutral"
      assert whitespace_result.label == "neutral"
    end
  end

  describe "Czech sentiment analysis - edge cases" do
    test "handles very long text efficiently" do
      # Generate long text with sentiment keywords
      long_text =
        String.duplicate("úspěch vynikající dobrý ", 1000) <>
          String.duplicate("neutrální slovo ", 1000)

      result = test_sentiment(long_text)

      # Should complete without timeout
      assert is_map(result)
      assert is_float(result.score)
    end

    test "handles text with no sentiment keywords" do
      text = "Praha Brno Ostrava Plzeň České Budějovice"

      result = test_sentiment(text)

      assert result.label == "neutral"
      assert result.score == 0.0
      assert result.details.positive_keywords == 0
      assert result.details.negative_keywords == 0
    end

    test "normalizes extreme scores to [-1.0, 1.0]" do
      # Very dense positive text
      extreme_positive = String.duplicate("úspěch vynikající perfektní skvělý ", 100)
      result_pos = test_sentiment(extreme_positive)

      # Very dense negative text
      extreme_negative = String.duplicate("problém skandál katastrofa krize ", 100)
      result_neg = test_sentiment(extreme_negative)

      # Scores should be clamped
      assert result_pos.score <= 1.0
      assert result_pos.score >= -1.0
      assert result_neg.score <= 1.0
      assert result_neg.score >= -1.0
    end

    test "returns consistent structure" do
      result = test_sentiment("test text")

      # Verify all expected fields
      assert is_float(result.score)
      assert is_binary(result.label)
      assert is_float(result.confidence)
      assert is_map(result.details)
      assert is_integer(result.details.positive_keywords)
      assert is_integer(result.details.negative_keywords)
      assert is_integer(result.details.intensifiers)
      assert is_integer(result.details.negations)
    end
  end

  describe "telemetry emission" do
    test "emits telemetry events for sentiment analysis" do
      test_pid = self()
      event = [:prismatic, :czech_media, :sentiment_analysis]
      handler_id = "czech-media-sentiment-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler_id,
          event,
          fn event_name, measurements, metadata, _config ->
            send(test_pid, {:telemetry, event_name, measurements, metadata})
          end,
          nil
        )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      _result = test_sentiment("vynikající úspěch")

      assert_receive {:telemetry, ^event, measurements, metadata}, 1000

      assert is_float(measurements.score)
      assert is_float(measurements.confidence)
      assert metadata.label == "positive"
      assert metadata.support == :ok
      assert metadata.positive_count == 2
      assert metadata.negative_count == 0
    end
  end

  describe "add_sentiment_analysis/1" do
    test "scores title and excerpt together and merges the reading" do
      article = %{title: "Skandál ve firmě", excerpt: "hrozba bankrotu", url: "https://x.cz"}

      scored = CzechMedia.add_sentiment_analysis(article)

      assert scored.url == "https://x.cz"
      assert scored.sentiment.details.negative_keywords == 3
      assert scored.sentiment_score == scored.sentiment.score
      assert scored.sentiment_label == scored.sentiment.label
      assert scored.sentiment_label == "negative"
    end

    test "carries the support reading through to the article" do
      scored = CzechMedia.add_sentiment_analysis(%{title: "Praha Brno", excerpt: ""})

      assert scored.sentiment.support == :none
      assert scored.sentiment_label == "neutral"
    end
  end

  describe "regression #2078: substring matching inverted Czech sentiment" do
    test "a weak negative headline is not flipped positive by 'ne' inside a word" do
      # 2 positive, 3 negative terms: -0.2. Substring matching found the negations "ne"
      # and "bez" inside "nebezpečný" and flipped the reading to +0.2.
      result = test_sentiment("Zisk a růst, ale krize, pokles a nebezpečný dluh")

      assert result.details.negations == 0
      assert result.score < 0
      assert result.label == "slightly_negative"
    end

    test "'kvalitní' is not counted inside 'nekvalitní'" do
      result = test_sentiment("Nekvalitní a nebezpečný výrobek")

      assert result.details.positive_keywords == 0
      assert result.details.negative_keywords == 2
      assert result.details.negations == 0
      assert result.label == "negative"
    end

    test "declined negative forms are read" do
      # "krize" and "ztráta" are not substrings of "krizi" and "ztráty"; the old
      # lexicon missed both and scored this headline neutral.
      result = test_sentiment("Firma se ocitla v krizi, hlásí ztráty")

      assert result.details.negative_keywords == 2
      assert result.label == "negative"
    end
  end

  describe "calculate_metrics/1" do
    test "aggregates labels and scores of scored articles" do
      earlier = ~U[2026-01-01 10:00:00Z]
      later = ~U[2026-02-01 10:00:00Z]

      articles = [
        %{title: "Skandál a korupce", excerpt: "", published_at: earlier},
        %{title: "Rekordní zisk a růst", excerpt: "", published_at: later}
      ]

      results = Enum.map(articles, &CzechMedia.add_sentiment_analysis/1)

      metrics = CzechMedia.calculate_metrics(results)

      assert metrics.total_mentions == 2
      assert metrics.avg_sentiment == 0.0
      assert metrics.positive_ratio == 0.5
      assert metrics.negative_ratio == 0.5
      assert metrics.neutral_ratio == 0.0
      assert metrics.date_range == %{earliest: earlier, latest: later}
    end

    test "reports nothing measured for an empty result list" do
      metrics = CzechMedia.calculate_metrics([])

      assert metrics.total_mentions == 0
      assert metrics.scored_mentions == 0
      assert metrics.avg_sentiment == nil
      assert metrics.neutral_ratio == nil
    end

    test "articles the lexicon did not reach are not averaged in as neutral" do
      # One negative headline and nine with no sentiment term. Averaging the nine
      # 0.0 "neutral" readings in gave avg_sentiment -0.1 and neutral_ratio 0.9.
      at = ~U[2026-01-01 10:00:00Z]
      unreached = for i <- 1..9, do: %{title: "Zpráva číslo #{i}", excerpt: "", published_at: at}
      articles = [%{title: "Skandál ve firmě", excerpt: "", published_at: at} | unreached]

      metrics =
        articles
        |> Enum.map(&CzechMedia.add_sentiment_analysis/1)
        |> CzechMedia.calculate_metrics()

      assert metrics.total_mentions == 10
      assert metrics.scored_mentions == 1
      assert metrics.unscored_mentions == 9
      assert metrics.avg_sentiment == -1.0
      assert metrics.negative_ratio == 1.0
      assert metrics.neutral_ratio == 0.0
      assert metrics.date_range == %{earliest: at, latest: at}
    end

    test "unscored articles do not raise" do
      # fetch/2 skips scoring when "sentiment_analysis" is off; reading
      # :sentiment_score from such an article raised KeyError.
      article = %{title: "Skandál", excerpt: "", published_at: ~U[2026-01-01 10:00:00Z]}

      metrics = CzechMedia.calculate_metrics([article])

      assert metrics.total_mentions == 1
      assert metrics.scored_mentions == 0
      assert metrics.avg_sentiment == nil
    end
  end

  # Scores text through the connector's real path, as fetch/2 does for each article.
  defp test_sentiment(text) do
    CzechMedia.add_sentiment_analysis(%{title: text, excerpt: ""}).sentiment
  end
end

defmodule Prismatic.DataSources.Connectors.CzechMediaFetchTest.RejectingParser do
  @moduledoc false
  # An HTML parser that rejects every document, as Floki's html5ever and fast_html
  # parsers do for input they cannot read. The default Mochiweb parser never returns
  # an error, so this is the only offline way into the connector's regex fallback.
  @behaviour Floki.HTMLParser

  @impl true
  def parse_document(_html, _args), do: {:error, "rejected by test parser"}

  @impl true
  def parse_fragment(_html, _args), do: {:error, "rejected by test parser"}

  @impl true
  def parse_document_with_attributes_as_maps(_html, _args),
    do: {:error, "rejected by test parser"}

  @impl true
  def parse_fragment_with_attributes_as_maps(_html, _args),
    do: {:error, "rejected by test parser"}
end

defmodule Prismatic.DataSources.Connectors.CzechMediaFetchTest.TupleRejectingParser do
  @moduledoc false
  # Rejects every document with a non-string reason, which the Floki spec does not
  # promise against for third-party parsers.
  @behaviour Floki.HTMLParser

  @impl true
  def parse_document(_html, _args), do: {:error, {:bad_input, 1}}

  @impl true
  def parse_fragment(_html, _args), do: {:error, {:bad_input, 1}}

  @impl true
  def parse_document_with_attributes_as_maps(_html, _args), do: {:error, {:bad_input, 1}}

  @impl true
  def parse_fragment_with_attributes_as_maps(_html, _args), do: {:error, {:bad_input, 1}}
end

defmodule Prismatic.DataSources.Connectors.CzechMediaFetchTest do
  @moduledoc """
  `CzechMedia.fetch/2` against `Req.Test` stubs: no socket is opened.

  A source that could not be read used to come back as `[]`, so a fetch in which
  every source was rate-limited returned `{:ok, %{total_mentions: 0}}` with all of
  them listed in `:sources_searched`, which reads as "no adverse media".

  Not async: the stub, the per-source timeout and (in the parse-failure tests) the
  Floki parser are installed through the application environment.
  """

  use ExUnit.Case, async: false

  alias Prismatic.DataSources.Connectors.CzechMedia
  alias Prismatic.DataSources.Connectors.CzechMediaFetchTest.RejectingParser

  @moduletag :capture_log

  @target %{"company_name" => "Firma X"}

  @results_page """
  <html><body><div id="search"><div id="rso">
    <div class="g">
      <a href="/url?q=https://www.idnes.cz/zpravy/a1&amp;sa=U"><h3>Skandál ve firmě X</h3></a>
      <span class="LEwnzc">15. května 2024</span>
      <div class="VwiC3b">Podezření z podvodu</div>
    </div>
    <div class="g">
      <a href="/url?q=https://www.idnes.cz/zpravy/a2&amp;sa=U"><h3>Firma X otevřela pobočku</h3></a>
      <span class="LEwnzc">31. dubna 2024</span>
      <div class="VwiC3b">Praha</div>
    </div>
  </div></div></body></html>
  """

  @no_results_page """
  <html><body><div id="search"><div id="topstuff">
    <p>Zadaným výrazům neodpovídají žádné dokumenty.</p>
  </div></div></body></html>
  """

  @consent_page """
  <html><body><form action="https://consent.google.com/save">
    <button>Přijmout vše</button>
  </form></body></html>
  """

  @non_ascii_digit_page """
  <html><body><div id="search"><div id="rso">
    <div class="g">
      <a href="/url?q=https://www.idnes.cz/zpravy/f1&amp;sa=U"><h3>Firma X a soud</h3></a>
      <span class="LEwnzc">１５. května ２０２４</span>
      <div class="VwiC3b">Fullwidth digits</div>
    </div>
    <div class="g">
      <a href="/url?q=https://www.idnes.cz/zpravy/f2&amp;sa=U"><h3>Firma X a úřad</h3></a>
      <span class="LEwnzc">١٥. května ٢٠٢٤</span>
      <div class="VwiC3b">Arabic-Indic digits</div>
    </div>
    <div class="g">
      <a href="/url?q=https://www.idnes.cz/zpravy/f3&amp;sa=U"><h3>Firma X a banka</h3></a>
      <span class="LEwnzc">před ３ dny</span>
      <div class="VwiC3b">Fullwidth relative date</div>
    </div>
    <div class="g">
      <a href="/url?q=https://www.idnes.cz/zpravy/f4&amp;sa=U"><h3>Firma X a archiv</h3></a>
      <span class="LEwnzc">před 99999999999 dny</span>
      <div class="VwiC3b">A relative date out of the calendar's range</div>
    </div>
  </div></div></body></html>
  """

  setup do
    # The connector's source tasks run under this supervisor, not linked to the test.
    supervisor = start_supervised!(Task.Supervisor)
    put_env(:prismatic, :czech_media_task_supervisor, supervisor)
    put_env(:prismatic, :czech_media_req_options, plug: {Req.Test, CzechMedia}, retry: false)
    # Short enough that the timeout test does not wait 35 s, long enough for a stub.
    put_env(:prismatic, :czech_media_source_timeout_ms, 1_000)
    :ok
  end

  # Sets an application environment key for one test and restores it afterwards.
  defp put_env(app, key, value) do
    previous = Application.fetch_env(app, key)
    Application.put_env(app, key, value)

    on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(app, key, value)
        :error -> Application.delete_env(app, key)
      end
    end)
  end

  # Routes each Google query by the site: it names.
  defp stub(responses) do
    Req.Test.stub(CzechMedia, fn conn ->
      query = URI.decode_query(conn.query_string)["q"]
      [_, host] = Regex.run(~r/site:(\S+)/, query)

      case Map.fetch!(responses, host) do
        {:html, body} -> Req.Test.html(conn, body)
        {:transport_error, reason} -> Req.Test.transport_error(conn, reason)
        :never_answer -> Process.sleep(:infinity)
        {:raise, message} -> raise ArgumentError, message
        status when is_integer(status) -> Plug.Conn.send_resp(conn, status, "")
      end
    end)
  end

  test "every source rate-limited is an error, not zero mentions" do
    stub(%{"www.idnes.cz" => 429, "www.novinky.cz" => 429})

    assert {:error, {:all_sources_failed, failures}} =
             CzechMedia.fetch(@target, %{"sources" => ["idnes", "novinky"]})

    assert Enum.sort_by(failures, & &1.source) == [
             %{source: "idnes", reason: :http_error, status: 429},
             %{source: "novinky", reason: :http_error, status: 429}
           ]
  end

  test "a consent interstitial is a failed source, not an empty one" do
    stub(%{"www.idnes.cz" => {:html, @consent_page}})

    assert {:error, {:all_sources_failed, [failure]}} =
             CzechMedia.fetch(@target, %{"sources" => ["idnes"]})

    assert failure == %{source: "idnes", reason: :unrecognized_results_page}
  end

  test "a results page with no matches is a clean zero" do
    stub(%{"www.idnes.cz" => {:html, @no_results_page}})

    assert {:ok, result} = CzechMedia.fetch(@target, %{"sources" => ["idnes"]})

    assert result.total_mentions == 0
    assert result.sources_searched == ["idnes"]
    assert result.sources_failed == []
    assert result.sources_degraded == []
    assert result.complete
  end

  test "a partial fetch names the sources it could not read" do
    stub(%{"www.idnes.cz" => {:html, @results_page}, "www.novinky.cz" => 503})

    assert {:ok, result} =
             CzechMedia.fetch(@target, %{
               "sources" => ["idnes", "novinky", "nonexistent"],
               "sentiment_analysis" => true
             })

    assert result.sources_searched == ["idnes"]

    assert Enum.sort_by(result.sources_failed, & &1.source) == [
             %{source: "nonexistent", reason: :unknown_source},
             %{source: "novinky", reason: :http_error, status: 503}
           ]

    refute result.complete
    assert result.total_mentions == 2
    assert result.metrics.scored_mentions == 1
    assert result.metrics.unscored_mentions == 1
    assert result.metrics.avg_sentiment == -1.0
  end

  test "an article whose date cannot be read is undated, not dated today" do
    # "31. dubna" (April has 30 days) raised MatchError, a bare rescue turned it into
    # nil and the article was stamped with the current time. "15. května" never
    # parsed: \w without the u flag does not match "ě".
    stub(%{"www.idnes.cz" => {:html, @results_page}})

    assert {:ok, result} =
             CzechMedia.fetch(@target, %{"sources" => ["idnes"], "sentiment_analysis" => true})

    dates = Map.new(result.results, &{&1.url, &1.published_at})
    assert dates["https://www.idnes.cz/zpravy/a1"] == ~U[2024-05-15 12:00:00Z]
    assert dates["https://www.idnes.cz/zpravy/a2"] == nil

    assert result.metrics.date_range == %{
             earliest: ~U[2024-05-15 12:00:00Z],
             latest: ~U[2024-05-15 12:00:00Z]
           }
  end

  test "a date in non-ASCII digits leaves the article undated instead of raising" do
    # With the u flag \d matched "１５" and "١٥", and String.to_integer/1 raised
    # ArgumentError inside the source's task. "před 99999999999 dny" took
    # DateTime.add/3 out of range.
    stub(%{"www.idnes.cz" => {:html, @non_ascii_digit_page}})

    assert {:ok, result} = CzechMedia.fetch(@target, %{"sources" => ["idnes"]})

    assert result.sources_searched == ["idnes"]
    assert result.sources_failed == []
    assert result.total_mentions == 4
    assert Enum.all?(result.results, &is_nil(&1.published_at))
    assert result.metrics.date_range == nil
  end

  test "a source whose search raises fails alone and the fetch survives" do
    stub(%{
      "www.idnes.cz" => {:html, @results_page},
      "www.novinky.cz" => {:raise, "extractor blew up"}
    })

    assert {:ok, result} = CzechMedia.fetch(@target, %{"sources" => ["idnes", "novinky"]})

    assert result.sources_searched == ["idnes"]
    assert result.total_mentions == 2

    assert result.sources_failed == [
             %{
               source: "novinky",
               reason: :task_exit,
               detail: "** (ArgumentError) extractor blew up"
             }
           ]

    refute result.complete
    assert {:ok, _json} = Jason.encode(result)
  end

  test "by default the source tasks run under the application's Prismatic.TaskSupervisor" do
    # Started unconditionally by Prismatic.Supervisors.RuntimeSupervisor; without the
    # override the connector must find it rather than report it unavailable.
    previous = Application.fetch_env(:prismatic, :czech_media_task_supervisor)
    Application.delete_env(:prismatic, :czech_media_task_supervisor)

    on_exit(fn ->
      with {:ok, value} <- previous,
           do: Application.put_env(:prismatic, :czech_media_task_supervisor, value)
    end)

    assert is_pid(Process.whereis(Prismatic.TaskSupervisor))
    stub(%{"www.idnes.cz" => {:html, @no_results_page}})

    assert {:ok, %{sources_searched: ["idnes"]}} =
             CzechMedia.fetch(@target, %{"sources" => ["idnes"]})
  end

  test "without a running task supervisor the fetch is an error, not a crash" do
    put_env(:prismatic, :czech_media_task_supervisor, __MODULE__.NoSuchSupervisor)
    stub(%{"www.idnes.cz" => {:html, @results_page}})

    assert {:error, {:task_supervisor_unavailable, __MODULE__.NoSuchSupervisor}} =
             CzechMedia.fetch(@target, %{"sources" => ["idnes"]})
  end

  test "without sentiment analysis the fetch does not raise" do
    stub(%{"www.idnes.cz" => {:html, @results_page}})

    assert {:ok, result} = CzechMedia.fetch(@target, %{"sources" => ["idnes"]})

    assert result.total_mentions == 2
    assert result.metrics.scored_mentions == 0
    assert result.metrics.avg_sentiment == nil
  end

  test "an empty source list is an error" do
    assert {:error, :no_sources} = CzechMedia.fetch(@target, %{"sources" => []})
  end

  test "a source that never answers is killed and fails with :timeout" do
    stub(%{"www.idnes.cz" => :never_answer, "www.novinky.cz" => {:html, @no_results_page}})

    {elapsed_us, outcome} =
      :timer.tc(fn -> CzechMedia.fetch(@target, %{"sources" => ["idnes", "novinky"]}) end)

    assert {:ok, result} = outcome
    assert result.sources_searched == ["novinky"]
    assert result.sources_failed == [%{source: "idnes", reason: :timeout}]
    refute result.complete
    # Bounded by the 1 s per-source timeout, not by the stub.
    assert elapsed_us < 5_000_000
  end

  test "a transport error fails the source with the error's message" do
    stub(%{
      "www.idnes.cz" => {:transport_error, :econnrefused},
      "www.novinky.cz" => {:transport_error, :timeout}
    })

    assert {:error, {:all_sources_failed, failures}} =
             CzechMedia.fetch(@target, %{"sources" => ["idnes", "novinky"]})

    assert Enum.sort_by(failures, & &1.source) == [
             %{source: "idnes", reason: :request_failed, detail: "connection refused"},
             %{source: "novinky", reason: :request_failed, detail: "timeout"}
           ]
  end

  test "a partial result with every kind of failure encodes to JSON" do
    # DataCollector persists the result into a jsonb column. Tuples and exception
    # structs in :sources_failed made Jason raise there for any partial fetch.
    stub(%{
      "www.idnes.cz" => {:html, @results_page},
      "www.novinky.cz" => 503,
      "www.aktualne.cz" => {:transport_error, :econnrefused},
      "www.ihned.cz" => :never_answer
    })

    assert {:ok, result} =
             CzechMedia.fetch(@target, %{
               "sources" => ["idnes", "novinky", "aktualne", "ihned", "nonexistent"],
               "sentiment_analysis" => true
             })

    assert length(result.sources_failed) == 4
    assert {:ok, json} = Jason.encode(result)

    assert json |> Jason.decode!() |> Map.fetch!("sources_failed") |> Enum.sort_by(& &1["source"]) ==
             [
               %{
                 "source" => "aktualne",
                 "reason" => "request_failed",
                 "detail" => "connection refused"
               },
               %{"source" => "ihned", "reason" => "timeout"},
               %{"source" => "nonexistent", "reason" => "unknown_source"},
               %{"source" => "novinky", "reason" => "http_error", "status" => 503}
             ]
  end

  test "a parser error that is not a string is still a JSON-safe failure" do
    put_env(:floki, :html_parser, __MODULE__.TupleRejectingParser)
    stub(%{"www.idnes.cz" => {:html, @consent_page}})

    assert {:error, {:all_sources_failed, [failure]}} =
             CzechMedia.fetch(@target, %{"sources" => ["idnes"]})

    assert failure == %{source: "idnes", reason: :parse_failed, detail: "{:bad_input, 1}"}
    assert {:ok, _json} = Jason.encode(failure)
  end

  describe "a page the HTML parser rejects" do
    setup do
      put_env(:floki, :html_parser, RejectingParser)
      :ok
    end

    test "is read by the regex fallback but reported as degraded, not clean" do
      stub(%{"www.idnes.cz" => {:html, @results_page}, "www.novinky.cz" => 503})

      assert {:ok, result} = CzechMedia.fetch(@target, %{"sources" => ["idnes", "novinky"]})

      assert result.total_mentions == 2
      assert Enum.all?(result.results, &(&1.excerpt == "Extracted via regex fallback"))
      assert result.sources_searched == ["idnes"]

      assert result.sources_degraded == [
               %{source: "idnes", reason: :parse_failed, detail: "rejected by test parser"}
             ]

      refute result.complete
      assert {:ok, _json} = Jason.encode(result)
    end

    test "with nothing the fallback can extract is a failed source, not zero mentions" do
      stub(%{"www.idnes.cz" => {:html, @consent_page}})

      assert {:error, {:all_sources_failed, [failure]}} =
               CzechMedia.fetch(@target, %{"sources" => ["idnes"]})

      assert failure == %{
               source: "idnes",
               reason: :parse_failed,
               detail: "rejected by test parser"
             }
    end
  end
end
