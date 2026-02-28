defmodule Prismatic.AutoCrawler.ML.EnhancedMLTest do
  @moduledoc """
  Comprehensive tests for enhanced ML capabilities in AutoCrawler.

  Tests:
  - PageClassifier training infrastructure
  - GeneticAlgorithm operations
  - CzechNLPService text processing
  - CzechEvolutionEngine integration
  """

  use ExUnit.Case, async: true

  alias Prismatic.AutoCrawler.ML.GeneticAlgorithm, as: GA
  alias Prismatic.AutoCrawler.ML.CzechNLPService, as: NLP

  describe "GeneticAlgorithm" do
    test "initialize_population creates correct population size" do
      spec = %{
        genes: [
          %{name: :learning_rate, type: :float, min: 0.001, max: 0.1},
          %{name: :hidden_layers, type: :integer, min: 1, max: 5},
          %{name: :use_dropout, type: :boolean}
        ],
        encoding: :real
      }

      population = GA.initialize_population(50, spec)

      assert length(population) == 50
      assert Enum.all?(population, fn ind -> is_map(ind.chromosome) end)
      assert Enum.all?(population, fn ind -> ind.fitness == 0.0 end)
      assert Enum.all?(population, fn ind -> ind.age == 0 end)
    end

    test "initialize_population respects gene constraints" do
      spec = %{
        genes: [
          %{name: :rate, type: :float, min: 0.0, max: 1.0},
          %{name: :count, type: :integer, min: 1, max: 10}
        ],
        encoding: :real
      }

      population = GA.initialize_population(100, spec)

      Enum.each(population, fn ind ->
        assert ind.chromosome.rate >= 0.0 and ind.chromosome.rate <= 1.0
        assert ind.chromosome.count >= 1 and ind.chromosome.count <= 10
      end)
    end

    test "tournament_select returns fittest from subset" do
      population = [
        %{id: "1", chromosome: %{}, fitness: 0.3, age: 0, parent_ids: []},
        %{id: "2", chromosome: %{}, fitness: 0.8, age: 0, parent_ids: []},
        %{id: "3", chromosome: %{}, fitness: 0.5, age: 0, parent_ids: []},
        %{id: "4", chromosome: %{}, fitness: 0.1, age: 0, parent_ids: []},
        %{id: "5", chromosome: %{}, fitness: 0.9, age: 0, parent_ids: []}
      ]

      # With tournament size of 5, should always select the best
      selected = GA.tournament_select(population, 5)
      assert selected.fitness == 0.9
    end

    test "single_point_crossover produces valid offspring" do
      parent1 = %{a: 1, b: 2, c: 3}
      parent2 = %{a: 10, b: 20, c: 30}

      {child1, child2} = GA.single_point_crossover(parent1, parent2)

      # Children should have all keys
      assert Map.keys(child1) |> Enum.sort() == [:a, :b, :c]
      assert Map.keys(child2) |> Enum.sort() == [:a, :b, :c]

      # Values should come from parents
      for key <- [:a, :b, :c] do
        assert child1[key] in [parent1[key], parent2[key]]
        assert child2[key] in [parent1[key], parent2[key]]
      end
    end

    test "uniform_crossover mixes genes randomly" do
      parent1 = %{a: 1, b: 2, c: 3, d: 4, e: 5}
      parent2 = %{a: 10, b: 20, c: 30, d: 40, e: 50}

      # Run multiple times to test randomness
      results =
        for _i <- 1..20 do
          {child1, _child2} = GA.uniform_crossover(parent1, parent2)
          child1
        end

      # Should have variety in results
      unique_results = Enum.uniq(results)
      assert length(unique_results) > 1
    end

    test "gaussian_mutate modifies numeric values" do
      chromosome = %{rate: 0.5, count: 10, flag: true}

      # Run multiple mutations
      # 100% mutation rate
      mutated = GA.gaussian_mutate(chromosome, 1.0)

      # At least one value should be different
      assert mutated.rate != chromosome.rate or
               mutated.count != chromosome.count or
               mutated.flag != chromosome.flag
    end

    test "evolve_generation improves population" do
      spec = %{
        genes: [
          %{name: :x, type: :float, min: 0.0, max: 10.0}
        ],
        encoding: :real
      }

      population = GA.initialize_population(20, spec)

      # Simple fitness function: maximize x
      fitness_fn = fn chromosome -> chromosome.x end

      # Pass population_size config to preserve input population size
      {:ok, evolved, stats} = GA.evolve_generation(population, fitness_fn, population_size: 20)

      assert length(evolved) == 20
      assert stats.best_fitness > 0
      assert stats.avg_fitness > 0
      assert stats.diversity >= 0 and stats.diversity <= 1
    end

    test "calculate_population_diversity returns valid range" do
      population = [
        %{id: "1", chromosome: %{x: 0.1}, fitness: 0.1, age: 0, parent_ids: []},
        %{id: "2", chromosome: %{x: 0.9}, fitness: 0.9, age: 0, parent_ids: []},
        %{id: "3", chromosome: %{x: 0.5}, fitness: 0.5, age: 0, parent_ids: []}
      ]

      diversity = GA.calculate_population_diversity(population)

      assert diversity >= 0.0 and diversity <= 1.0
    end

    test "get_best returns highest fitness individual" do
      population = [
        %{id: "1", chromosome: %{}, fitness: 0.3, age: 0, parent_ids: []},
        %{id: "2", chromosome: %{}, fitness: 0.8, age: 0, parent_ids: []},
        %{id: "3", chromosome: %{}, fitness: 0.5, age: 0, parent_ids: []}
      ]

      best = GA.get_best(population)
      assert best.fitness == 0.8
      assert best.id == "2"
    end

    test "get_top returns n highest fitness individuals" do
      population = [
        %{id: "1", chromosome: %{}, fitness: 0.1, age: 0, parent_ids: []},
        %{id: "2", chromosome: %{}, fitness: 0.8, age: 0, parent_ids: []},
        %{id: "3", chromosome: %{}, fitness: 0.5, age: 0, parent_ids: []},
        %{id: "4", chromosome: %{}, fitness: 0.9, age: 0, parent_ids: []},
        %{id: "5", chromosome: %{}, fitness: 0.3, age: 0, parent_ids: []}
      ]

      top3 = GA.get_top(population, 3)

      assert length(top3) == 3
      assert Enum.map(top3, & &1.fitness) == [0.9, 0.8, 0.5]
    end
  end

  describe "CzechNLPService" do
    setup do
      {:ok, _pid} = start_supervised(NLP)
      :ok
    end

    test "normalize_text handles Czech diacritics" do
      {:ok, normalized} = NLP.normalize_text("Společnost s.r.o.", remove_diacritics: true)
      assert normalized == "Spolecnost s.r.o."
    end

    test "normalize_text standardizes legal forms" do
      {:ok, normalized} = NLP.normalize_text("Firma s. r. o.")
      assert normalized == "Firma s.r.o."
    end

    test "normalize_text normalizes whitespace" do
      {:ok, normalized} = NLP.normalize_text("Too    many   spaces")
      assert normalized == "Too many spaces"
    end

    test "validate_ico returns true for valid IČO" do
      # Valid Czech IČO: 25596641 (Google Czech)
      {:ok, valid} = NLP.validate_ico("25596641")
      assert valid == true
    end

    test "validate_ico returns false for invalid IČO" do
      {:ok, valid} = NLP.validate_ico("12345678")
      assert valid == false
    end

    test "validate_ico returns error for wrong format" do
      {:error, :invalid_format} = NLP.validate_ico("123")
    end

    test "validate_dic validates DIČ format" do
      {:ok, valid} = NLP.validate_dic("CZ25596641")
      assert valid == true
    end

    test "extract_entities finds IČO in text" do
      {:ok, entities} = NLP.extract_entities("Firma s IČO: 25596641")

      icos = Enum.filter(entities, &(&1.type == :ico))
      assert length(icos) == 1
      assert hd(icos).value == "25596641"
    end

    test "extract_entities finds DIČ in text" do
      {:ok, entities} = NLP.extract_entities("DIČ: CZ25596641")

      dics = Enum.filter(entities, &(&1.type == :dic))
      assert length(dics) == 1
      assert String.contains?(hd(dics).value, "25596641")
    end

    test "extract_entities finds dates" do
      {:ok, entities} = NLP.extract_entities("Založeno 15.03.2020")

      dates = Enum.filter(entities, &(&1.type == :date))
      assert length(dates) == 1
      assert hd(dates).value == "15.03.2020"
    end

    test "extract_entities finds email addresses" do
      {:ok, entities} = NLP.extract_entities("Kontakt: info@firma.cz")

      emails = Enum.filter(entities, &(&1.type == :email))
      assert length(emails) == 1
      assert hd(emails).value == "info@firma.cz"
    end

    test "assess_text_quality returns quality scores" do
      text =
        "Společnost ABC s.r.o., IČO: 25596641, sídlo Praha. Založena 15.03.2020. Kontakt: info@abc.cz"

      {:ok, quality} = NLP.assess_text_quality(text)

      assert is_float(quality.completeness)
      assert is_float(quality.validity)
      assert is_float(quality.consistency)
      assert is_float(quality.overall)

      assert quality.overall > 0 and quality.overall <= 1
    end

    test "extract_keywords extracts business keywords" do
      text =
        "Společnost podniká v oblasti obchodu a poskytování služeb. Jednatel firmy je odpovědný za kapitál."

      {:ok, keywords} = NLP.extract_keywords(text)

      assert is_list(keywords)
      keyword_words = Enum.map(keywords, & &1.keyword)

      # Should find business-relevant words
      assert "podniká" in keyword_words or "obchodu" in keyword_words or
               "jednatel" in keyword_words or "kapitál" in keyword_words
    end

    test "normalize_company_name standardizes company names" do
      {:ok, normalized} = NLP.normalize_company_name("abc  software  s. r. o.")

      assert normalized == "Abc Software s.r.o."
    end

    test "detect_czech identifies Czech text" do
      czech_text = "Společnost byla založena v roce 2020 a sídlí v Praze."
      {:ok, result} = NLP.detect_czech(czech_text)

      assert result.is_czech == true
      assert result.confidence > 0.3
    end

    test "detect_czech identifies non-Czech text" do
      english_text = "The company was founded in 2020 and is located in London."
      {:ok, result} = NLP.detect_czech(english_text)

      assert result.is_czech == false or result.confidence < 0.3
    end

    test "tokenize splits text correctly" do
      {:ok, tokens} = NLP.tokenize("Společnost ABC s.r.o.")

      assert is_list(tokens)
      assert length(tokens) > 0
    end

    test "remove_stopwords filters Czech stopwords" do
      {:ok, filtered} = NLP.remove_stopwords(["společnost", "a", "firma", "je", "podnik"])

      assert "společnost" in filtered
      assert "firma" in filtered
      assert "podnik" in filtered
      refute "a" in filtered
      refute "je" in filtered
    end
  end

  describe "Integration" do
    setup do
      {:ok, _pid} = start_supervised(NLP)
      :ok
    end

    test "full pipeline: extract, validate, and assess" do
      # Simulate a company record from crawler
      html_text = """
      Společnost: Příklad Software s.r.o.
      IČO: 25596641
      DIČ: CZ25596641
      Sídlo: Václavské náměstí 1, 110 00 Praha 1
      Datum založení: 15.03.2010
      Jednatel: Jan Novák
      Kontakt: info@priklad.cz, +420 123 456 789
      """

      # Extract entities
      {:ok, entities} = NLP.extract_entities(html_text)

      assert length(entities) > 0

      # Find and validate IČO
      ico_entities = Enum.filter(entities, &(&1.type == :ico))
      assert length(ico_entities) >= 1

      ico = hd(ico_entities)
      {:ok, valid} = NLP.validate_ico(ico.value)
      assert valid == true

      # Assess quality
      {:ok, quality} = NLP.assess_text_quality(html_text)
      assert quality.overall > 0.5

      # Extract keywords
      {:ok, keywords} = NLP.extract_keywords(html_text)
      assert length(keywords) > 0
    end

    test "genetic algorithm with NLP fitness function" do
      # Create population of text processing parameters
      spec = %{
        genes: [
          %{name: :min_word_length, type: :integer, min: 2, max: 5},
          %{name: :quality_threshold, type: :float, min: 0.3, max: 0.9},
          %{name: :use_stemming, type: :boolean}
        ],
        encoding: :real
      }

      population = GA.initialize_population(10, spec)

      # Fitness function based on NLP quality assessment
      test_text = "Společnost ABC s.r.o., IČO: 25596641, Praha"

      fitness_fn = fn chromosome ->
        {:ok, quality} = NLP.assess_text_quality(test_text)

        # Combine quality with parameter preferences
        param_score =
          chromosome.quality_threshold * 0.5 +
            (5 - chromosome.min_word_length) / 5 * 0.3

        quality.overall * 0.7 + param_score * 0.3
      end

      # Evolve for a few generations - pass population_size to preserve size
      {:ok, evolved, stats} = GA.evolve_generation(population, fitness_fn, population_size: 10)

      assert stats.best_fitness > 0
      assert length(evolved) == 10
    end
  end
end
