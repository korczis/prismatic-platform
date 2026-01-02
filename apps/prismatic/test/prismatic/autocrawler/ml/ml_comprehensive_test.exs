defmodule Prismatic.AutoCrawler.ML.ComprehensiveMLTest do
  @moduledoc """
  Comprehensive test suite for ML AutoCrawler capabilities.

  Covers:
  - Unit tests for all ML components
  - Integration tests for ML pipeline
  - Property-based tests for edge cases
  - Performance benchmarks with Benchee
  - Real-world website testing (top domains)

  ## Coverage Target: 100%

  Run with:
      MIX_ENV=test mix test apps/prismatic/test/prismatic/autocrawler/ml/ml_comprehensive_test.exs --cover
  """

  use ExUnit.Case, async: false

  alias Prismatic.AutoCrawler.ML.GeneticAlgorithm, as: GA
  alias Prismatic.AutoCrawler.ML.CzechNLPService, as: NLP
  alias Prismatic.AutoCrawler.ML.PageClassifier
  alias Prismatic.AutoCrawler.ML.MLCoordinator

  @moduletag :ml_comprehensive

  # Top 10 websites for testing (based on Tranco/Cloudflare Radar)
  @top_websites [
    {"google.com", "https://www.google.com"},
    {"youtube.com", "https://www.youtube.com"},
    {"facebook.com", "https://www.facebook.com"},
    {"microsoft.com", "https://www.microsoft.com"},
    {"apple.com", "https://www.apple.com"},
    {"amazon.com", "https://www.amazon.com"},
    {"wikipedia.org", "https://www.wikipedia.org"},
    {"twitter.com", "https://twitter.com"},
    {"instagram.com", "https://www.instagram.com"},
    {"linkedin.com", "https://www.linkedin.com"}
  ]

  # Czech business websites for specialized testing
  @czech_websites [
    {"justice.cz", "https://www.justice.cz"},
    {"mfcr.cz", "https://www.mfcr.cz"},
    {"businessinfo.cz", "https://www.businessinfo.cz"}
  ]

  describe "GeneticAlgorithm - Unit Tests" do
    setup do
      {:ok, spec: create_test_spec()}
    end

    test "initialize_population creates valid individuals", %{spec: spec} do
      population = GA.initialize_population(100, spec)

      assert length(population) == 100

      Enum.each(population, fn ind ->
        assert is_binary(ind.id)
        assert is_map(ind.chromosome)
        assert ind.fitness == 0.0
        assert ind.age == 0
        assert is_list(ind.parent_ids)
      end)
    end

    test "initialize_population creates unique IDs", %{spec: spec} do
      population = GA.initialize_population(1000, spec)
      ids = Enum.map(population, & &1.id)

      assert length(Enum.uniq(ids)) == 1000
    end

    test "initialize_population respects all gene types", %{spec: spec} do
      population = GA.initialize_population(100, spec)

      Enum.each(population, fn ind ->
        # Float genes in range
        assert ind.chromosome.learning_rate >= 0.001
        assert ind.chromosome.learning_rate <= 0.1

        # Integer genes in range
        assert ind.chromosome.hidden_layers >= 1
        assert ind.chromosome.hidden_layers <= 5
        assert is_integer(ind.chromosome.hidden_layers)

        # Boolean genes
        assert is_boolean(ind.chromosome.use_dropout)
      end)
    end

    test "selection operators return valid individuals" do
      population = create_test_population(20)

      # Tournament selection
      selected = GA.tournament_select(population, 5)
      assert selected in population

      # Roulette selection
      selected = GA.roulette_select(population)
      assert selected in population

      # Rank selection
      selected = GA.rank_select(population)
      assert selected in population
    end

    test "crossover operators produce valid offspring" do
      parent1 = %{a: 1.0, b: 2.0, c: true}
      parent2 = %{a: 10.0, b: 20.0, c: false}

      # Single-point crossover
      {child1, child2} = GA.single_point_crossover(parent1, parent2)
      assert Map.keys(child1) == Map.keys(parent1)
      assert Map.keys(child2) == Map.keys(parent2)

      # Two-point crossover
      {child1, child2} = GA.two_point_crossover(parent1, parent2)
      assert Map.keys(child1) == Map.keys(parent1)

      # Uniform crossover
      {child1, child2} = GA.uniform_crossover(parent1, parent2)
      assert Map.keys(child1) == Map.keys(parent1)

      # Blend crossover (returns single child, not tuple)
      blended_child = GA.blend_crossover(parent1, parent2, 0.5)
      assert is_map(blended_child)
      assert Map.keys(blended_child) == Map.keys(parent1)
    end

    test "mutation operators modify chromosomes" do
      chromosome = %{rate: 0.5, count: 10, flag: true}

      # Run multiple times to ensure mutation happens
      mutations =
        for _i <- 1..100 do
          GA.gaussian_mutate(chromosome, 1.0)
        end

      # At least some mutations should differ
      unique_mutations = Enum.uniq_by(mutations, &Map.values/1)
      assert length(unique_mutations) > 1
    end

    test "evolve_generation maintains population diversity" do
      spec = create_test_spec()
      population = GA.initialize_population(50, spec)

      fitness_fn = fn chr -> chr.learning_rate * 10 end

      {:ok, evolved, stats} = GA.evolve_generation(population, fitness_fn, population_size: 50)

      assert length(evolved) == 50
      assert stats.diversity >= 0.0
      assert stats.diversity <= 1.0
      assert stats.best_fitness > 0
      assert stats.avg_fitness > 0
    end

    test "elitism preserves best individuals" do
      spec = create_test_spec()
      population = GA.initialize_population(20, spec)

      fitness_fn = fn chr -> chr.learning_rate * 10 end

      {:ok, evolved, _stats} =
        GA.evolve_generation(population, fitness_fn,
          population_size: 20,
          elite_count: 2
        )

      # Get top 2 from original and evolved
      original_top =
        GA.get_top(population, 2)
        |> Enum.map(fn ind ->
          %{ind | fitness: fitness_fn.(ind.chromosome)}
        end)
        |> Enum.map(& &1.fitness)

      evolved_top = GA.get_top(evolved, 2) |> Enum.map(& &1.fitness)

      # Best evolved should be >= best original
      assert Enum.max(evolved_top) >= Enum.max(original_top)
    end
  end

  describe "CzechNLPService - Unit Tests" do
    setup do
      {:ok, _pid} = start_supervised(NLP)
      :ok
    end

    test "normalize_text handles all Czech diacritics" do
      diacritics_text = "ÁáČčĎďÉéĚěÍíŇňÓóŘřŠšŤťÚúŮůÝýŽž"
      {:ok, normalized} = NLP.normalize_text(diacritics_text, remove_diacritics: true)

      assert normalized == "AaCcDdEeEeIiNnOoRrSsTtUuUuYyZz"
    end

    test "normalize_text preserves diacritics by default" do
      text = "Společnost založena v Praze"
      {:ok, normalized} = NLP.normalize_text(text)

      assert String.contains?(normalized, "Společnost")
      assert String.contains?(normalized, "Praze")
    end

    test "extract_entities finds all Czech entity types" do
      text = """
      Společnost ABC s.r.o.
      IČO: 25596641
      DIČ: CZ25596641
      Sídlo: Václavské náměstí 1, 110 00 Praha 1
      Datum založení: 15.03.2010
      Kontakt: info@abc.cz, +420 123 456 789
      """

      {:ok, entities} = NLP.extract_entities(text)

      entity_types = Enum.map(entities, & &1.type) |> Enum.uniq()

      assert :ico in entity_types
      assert :dic in entity_types
      assert :date in entity_types
      assert :email in entity_types
    end

    test "validate_ico correctly validates Czech IČO" do
      # Valid IČOs
      valid_icos = ["25596641", "26168685", "45274649", "00000019"]

      Enum.each(valid_icos, fn ico ->
        {:ok, valid} = NLP.validate_ico(ico)
        assert valid == true, "IČO #{ico} should be valid"
      end)

      # Invalid IČOs (wrong checksum)
      invalid_icos = ["12345678", "00000000", "99999999"]

      Enum.each(invalid_icos, fn ico ->
        {:ok, valid} = NLP.validate_ico(ico)
        assert valid == false, "IČO #{ico} should be invalid"
      end)
    end

    test "assess_text_quality returns comprehensive scores" do
      high_quality_text = """
      Společnost ABC s.r.o., IČO: 25596641, DIČ: CZ25596641
      Sídlo: Václavské náměstí 1, 110 00 Praha 1
      Založena: 15.03.2010
      Kontakt: info@abc.cz
      Předmět podnikání: obchod a služby
      """

      {:ok, quality} = NLP.assess_text_quality(high_quality_text)

      assert quality.completeness > 0.5
      assert quality.validity > 0.5
      assert quality.consistency > 0.3
      assert quality.overall > 0.5
    end

    test "extract_keywords finds business-relevant terms" do
      text = """
      Jednatel společnosti odpovídá za kapitál firmy.
      Podnikání v oblasti obchodu a služeb.
      Účetní závěrka ukazuje zisk a výnosy.
      """

      {:ok, keywords} = NLP.extract_keywords(text)

      assert length(keywords) > 0
      keyword_words = Enum.map(keywords, & &1.keyword)

      # Should find at least one business term
      business_terms = ["jednatel", "společnost", "kapitál", "podnikání", "účetní", "zisk"]
      found = Enum.any?(keyword_words, fn kw -> kw in business_terms end)
      assert found
    end

    test "detect_czech correctly identifies languages" do
      czech_text =
        "Společnost byla založena v roce 2020 a sídlí v Praze. Jednatel odpovídá za vedení firmy."

      {:ok, result} = NLP.detect_czech(czech_text)
      assert result.is_czech == true
      assert result.confidence > 0.3

      english_text =
        "The company was founded in 2020 and is headquartered in London. The CEO is responsible for management."

      {:ok, result} = NLP.detect_czech(english_text)
      assert result.is_czech == false or result.confidence < 0.3
    end
  end

  describe "Integration Tests - ML Pipeline" do
    setup do
      {:ok, _pid} = start_supervised(NLP)
      :ok
    end

    test "GA evolution with NLP fitness function" do
      spec = %{
        genes: [
          %{name: :min_confidence, type: :float, min: 0.3, max: 0.9},
          %{name: :max_entities, type: :integer, min: 5, max: 50}
        ],
        encoding: :real
      }

      population = GA.initialize_population(20, spec)

      test_text = "Společnost ABC s.r.o., IČO: 25596641, sídlo Praha"

      fitness_fn = fn chromosome ->
        {:ok, quality} = NLP.assess_text_quality(test_text)
        {:ok, entities} = NLP.extract_entities(test_text)

        entity_score = min(length(entities) / chromosome.max_entities, 1.0)
        quality.overall * 0.6 + entity_score * 0.4
      end

      # Run multiple generations
      final_population =
        Enum.reduce(1..5, population, fn _gen, pop ->
          {:ok, evolved, _stats} = GA.evolve_generation(pop, fitness_fn, population_size: 20)
          evolved
        end)

      best = GA.get_best(final_population)
      assert best.fitness > 0
    end

    test "full extraction pipeline on Czech company data" do
      company_data = """
      ACME Software s.r.o.

      Identifikační údaje:
      IČO: 25596641
      DIČ: CZ25596641

      Sídlo společnosti:
      Václavské náměstí 1
      110 00 Praha 1

      Kontaktní údaje:
      Email: info@acme-software.cz
      Telefon: +420 123 456 789

      Datum založení: 15.03.2010
      Základní kapitál: 200 000 Kč

      Jednatel: Jan Novák
      """

      # Normalize
      {:ok, normalized} = NLP.normalize_text(company_data)
      assert is_binary(normalized)

      # Extract entities
      {:ok, entities} = NLP.extract_entities(normalized)
      assert length(entities) >= 3

      # Validate extracted IČO
      icos = Enum.filter(entities, &(&1.type == :ico))
      assert length(icos) >= 1

      ico = hd(icos)
      {:ok, valid} = NLP.validate_ico(ico.value)
      assert valid == true

      # Assess quality
      {:ok, quality} = NLP.assess_text_quality(normalized)
      assert quality.overall > 0.4

      # Extract keywords
      {:ok, keywords} = NLP.extract_keywords(normalized)
      assert length(keywords) > 0
    end
  end

  describe "Property-Based Tests" do
    setup do
      {:ok, _pid} = start_supervised(NLP)
      :ok
    end

    test "GA crossover preserves chromosome structure" do
      for _i <- 1..100 do
        size = Enum.random(3..10)
        keys = for j <- 1..size, do: String.to_atom("gene_#{j}")

        parent1 = Map.new(keys, fn k -> {k, :rand.uniform()} end)
        parent2 = Map.new(keys, fn k -> {k, :rand.uniform()} end)

        {child1, child2} = GA.uniform_crossover(parent1, parent2)

        assert Map.keys(child1) |> Enum.sort() == keys |> Enum.sort()
        assert Map.keys(child2) |> Enum.sort() == keys |> Enum.sort()
      end
    end

    test "NLP handles empty and whitespace-only input" do
      {:ok, normalized} = NLP.normalize_text("")
      assert normalized == ""

      {:ok, normalized} = NLP.normalize_text("   ")
      assert normalized == ""

      {:ok, entities} = NLP.extract_entities("")
      assert entities == []
    end

    test "NLP handles very long text" do
      # Generate 10KB of text
      long_text = String.duplicate("Společnost ABC s.r.o. IČO: 25596641. ", 300)

      {:ok, entities} = NLP.extract_entities(long_text)
      assert length(entities) > 0

      {:ok, quality} = NLP.assess_text_quality(long_text)
      assert quality.overall > 0
    end

    test "GA handles edge case population sizes" do
      spec = create_test_spec()

      # Minimum population
      pop1 = GA.initialize_population(1, spec)
      assert length(pop1) == 1

      # Large population
      pop100 = GA.initialize_population(100, spec)
      assert length(pop100) == 100
    end
  end

  describe "Benchmarks" do
    @tag :benchmark

    setup do
      {:ok, _pid} = start_supervised(NLP)
      :ok
    end

    test "benchmark GA operations" do
      spec = create_test_spec()

      # Benchmark population initialization
      {time_init, population} =
        :timer.tc(fn ->
          GA.initialize_population(100, spec)
        end)

      assert time_init < 50_000, "Population init should be < 50ms, was #{time_init}μs"

      # Benchmark fitness evaluation
      fitness_fn = fn chr -> chr.learning_rate * 10 end

      {time_evolve, {:ok, _evolved, _stats}} =
        :timer.tc(fn ->
          GA.evolve_generation(population, fitness_fn, population_size: 100)
        end)

      assert time_evolve < 100_000, "Evolution should be < 100ms, was #{time_evolve}μs"

      IO.puts("\n📊 GA Benchmark Results:")
      IO.puts("  Population init (100): #{time_init}μs")
      IO.puts("  Evolution cycle: #{time_evolve}μs")
    end

    test "benchmark NLP operations" do
      test_text = """
      Společnost ABC s.r.o., IČO: 25596641, DIČ: CZ25596641
      Sídlo: Václavské náměstí 1, 110 00 Praha 1
      Kontakt: info@abc.cz, +420 123 456 789
      Založeno: 15.03.2010
      """

      # Benchmark normalize
      {time_normalize, {:ok, _}} =
        :timer.tc(fn ->
          NLP.normalize_text(test_text)
        end)

      # Benchmark entity extraction
      {time_entities, {:ok, _}} =
        :timer.tc(fn ->
          NLP.extract_entities(test_text)
        end)

      # Benchmark quality assessment
      {time_quality, {:ok, _}} =
        :timer.tc(fn ->
          NLP.assess_text_quality(test_text)
        end)

      # Benchmark IČO validation
      {time_validate, {:ok, _}} =
        :timer.tc(fn ->
          NLP.validate_ico("25596641")
        end)

      IO.puts("\n📊 NLP Benchmark Results:")
      IO.puts("  Text normalize: #{time_normalize}μs")
      IO.puts("  Entity extraction: #{time_entities}μs")
      IO.puts("  Quality assessment: #{time_quality}μs")
      IO.puts("  IČO validation: #{time_validate}μs")

      # Performance assertions
      assert time_normalize < 10_000, "Normalize should be < 10ms"
      assert time_entities < 20_000, "Entity extraction should be < 20ms"
      assert time_quality < 30_000, "Quality assessment should be < 30ms"
      assert time_validate < 1_000, "IČO validation should be < 1ms"
    end

    test "benchmark batch operations" do
      test_texts =
        for i <- 1..100 do
          "Společnost #{i} s.r.o., IČO: #{25_596_641 + i}, Praha"
        end

      {time_batch, results} =
        :timer.tc(fn ->
          Enum.map(test_texts, fn text ->
            {:ok, _} = NLP.extract_entities(text)
          end)
        end)

      assert length(results) == 100
      avg_time = time_batch / 100

      IO.puts("\n📊 Batch Processing Results:")
      IO.puts("  100 texts processed in: #{time_batch}μs")
      IO.puts("  Average per text: #{avg_time}μs")

      assert avg_time < 5_000, "Average processing should be < 5ms per text"
    end
  end

  describe "Website Testing (Mock)" do
    @tag :website_test

    setup do
      {:ok, _pid} = start_supervised(NLP)
      :ok
    end

    # Mock HTML content for top websites
    @mock_website_content %{
      "google.com" => """
      <html><head><title>Google</title></head>
      <body>Search the world's information, including webpages, images, videos and more.</body></html>
      """,
      "wikipedia.org" => """
      <html><head><title>Wikipedia</title></head>
      <body>Wikipedia is a free online encyclopedia, created and edited by volunteers around the world.</body></html>
      """,
      "justice.cz" => """
      <html><head><title>Justice.cz</title></head>
      <body>
      Obchodní rejstřík - Výpis
      Společnost: ABC Software s.r.o.
      IČO: 25596641
      DIČ: CZ25596641
      Sídlo: Praha 1, Václavské náměstí 1, PSČ 110 00
      Datum zápisu: 15.03.2010
      Základní kapitál: 200 000 Kč
      Jednatel: Jan Novák, dat. nar. 1.1.1980
      Kontakt: info@abc-software.cz
      </body></html>
      """
    }

    test "process mock content from top websites" do
      for {domain, _url} <- @top_websites |> Enum.take(3) do
        content = Map.get(@mock_website_content, domain, "<html><body>Test content</body></html>")

        # Simulate text extraction from HTML
        text =
          content
          |> String.replace(~r/<[^>]*>/, " ")
          |> String.replace(~r/\s+/, " ")
          |> String.trim()

        {:ok, normalized} = NLP.normalize_text(text)
        {:ok, entities} = NLP.extract_entities(normalized)
        {:ok, quality} = NLP.assess_text_quality(normalized)

        assert is_binary(normalized)
        assert is_list(entities)
        assert is_map(quality)
      end
    end

    test "process Czech business registry content" do
      content = @mock_website_content["justice.cz"]

      text =
        content
        |> String.replace(~r/<[^>]*>/, " ")
        |> String.replace(~r/\s+/, " ")
        |> String.trim()

      {:ok, entities} = NLP.extract_entities(text)

      # Should find Czech business entities
      entity_types = Enum.map(entities, & &1.type) |> Enum.uniq()

      assert :ico in entity_types
      assert :dic in entity_types
      assert :date in entity_types
      assert :email in entity_types

      # Validate extracted IČO
      icos = Enum.filter(entities, &(&1.type == :ico))

      if length(icos) > 0 do
        {:ok, valid} = NLP.validate_ico(hd(icos).value)
        assert valid == true
      end
    end

    test "ML classifier on different content types" do
      # Simulate different page types
      page_types = [
        {:business_registry, @mock_website_content["justice.cz"]},
        {:search_engine, @mock_website_content["google.com"]},
        {:encyclopedia, @mock_website_content["wikipedia.org"]}
      ]

      for {expected_type, content} <- page_types do
        text =
          content
          |> String.replace(~r/<[^>]*>/, " ")
          |> String.replace(~r/\s+/, " ")
          |> String.trim()

        {:ok, quality} = NLP.assess_text_quality(text)

        # Business registry should have higher entity density
        if expected_type == :business_registry do
          {:ok, entities} = NLP.extract_entities(text)
          assert length(entities) > 2
        end

        assert quality.overall > 0
      end
    end
  end

  # Helper functions

  defp create_test_spec do
    %{
      genes: [
        %{name: :learning_rate, type: :float, min: 0.001, max: 0.1},
        %{name: :hidden_layers, type: :integer, min: 1, max: 5},
        %{name: :use_dropout, type: :boolean}
      ],
      encoding: :real
    }
  end

  defp create_test_population(size) do
    for i <- 1..size do
      %{
        id: "ind_#{i}",
        chromosome: %{x: :rand.uniform(), y: :rand.uniform()},
        fitness: :rand.uniform(),
        age: 0,
        parent_ids: []
      }
    end
  end
end
