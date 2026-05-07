# ML AutoCrawler Benchee Benchmarks
#
# Run with:
#   mix run apps/prismatic/bench/ml_bench.exs
#
# Requirements:
#   - {:benchee, "~> 1.0", only: :dev}
#   - {:benchee_html, "~> 1.0", only: :dev}

alias Prismatic.AutoCrawler.ML.CzechNLPService, as: NLP
alias Prismatic.AutoCrawler.ML.GeneticAlgorithm, as: GA

IO.puts("🧬 Starting ML AutoCrawler Benchmarks...\n")

# Start NLP service
{:ok, _pid} = NLP.start_link()

# Test data
test_spec = %{
  genes: [
    %{name: :learning_rate, type: :float, min: 0.001, max: 0.1},
    %{name: :hidden_layers, type: :integer, min: 1, max: 5},
    %{name: :use_dropout, type: :boolean},
    %{name: :batch_size, type: :integer, min: 16, max: 128},
    %{name: :regularization, type: :float, min: 0.0, max: 0.1}
  ],
  encoding: :real
}

czech_text_short = "Společnost ABC s.r.o., IČO: 25596641, Praha"

czech_text_medium = """
Společnost ABC s.r.o., IČO: 25596641, DIČ: CZ25596641
Sídlo: Václavské náměstí 1, 110 00 Praha 1
Kontakt: info@abc.cz, +420 123 456 789
Založeno: 15.03.2010
Jednatel: Jan Novák
Základní kapitál: 200 000 Kč
"""

czech_text_long = String.duplicate(czech_text_medium, 10)

# Pre-create populations for evolution benchmarks
population_20 = GA.initialize_population(20, test_spec)
population_50 = GA.initialize_population(50, test_spec)
population_100 = GA.initialize_population(100, test_spec)

fitness_fn = fn chr -> chr.learning_rate * 10 + chr.hidden_layers end

IO.puts("=== Genetic Algorithm Benchmarks ===\n")

Benchee.run(
  %{
    "GA.initialize_population(20)" => fn -> GA.initialize_population(20, test_spec) end,
    "GA.initialize_population(50)" => fn -> GA.initialize_population(50, test_spec) end,
    "GA.initialize_population(100)" => fn -> GA.initialize_population(100, test_spec) end
  },
  warmup: 1,
  time: 3,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== Evolution Benchmarks ===\n")

Benchee.run(
  %{
    "GA.evolve_generation(20)" => fn ->
      GA.evolve_generation(population_20, fitness_fn, population_size: 20)
    end,
    "GA.evolve_generation(50)" => fn ->
      GA.evolve_generation(population_50, fitness_fn, population_size: 50)
    end,
    "GA.evolve_generation(100)" => fn ->
      GA.evolve_generation(population_100, fitness_fn, population_size: 100)
    end
  },
  warmup: 1,
  time: 3,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== Selection Operator Benchmarks ===\n")

Benchee.run(
  %{
    "tournament_select(size=3)" => fn -> GA.tournament_select(population_50, 3) end,
    "tournament_select(size=5)" => fn -> GA.tournament_select(population_50, 5) end,
    "tournament_select(size=7)" => fn -> GA.tournament_select(population_50, 7) end,
    "roulette_select" => fn -> GA.roulette_select(population_50) end,
    "rank_select" => fn -> GA.rank_select(population_50) end
  },
  warmup: 1,
  time: 2,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== Crossover Operator Benchmarks ===\n")

parent1 = %{a: 1.0, b: 2.0, c: 3.0, d: 4.0, e: 5.0}
parent2 = %{a: 10.0, b: 20.0, c: 30.0, d: 40.0, e: 50.0}

Benchee.run(
  %{
    "single_point_crossover" => fn -> GA.single_point_crossover(parent1, parent2) end,
    "two_point_crossover" => fn -> GA.two_point_crossover(parent1, parent2) end,
    "uniform_crossover" => fn -> GA.uniform_crossover(parent1, parent2) end,
    "blend_crossover(alpha=0.5)" => fn -> GA.blend_crossover(parent1, parent2, 0.5) end
  },
  warmup: 1,
  time: 2,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== Czech NLP Benchmarks ===\n")

Benchee.run(
  %{
    "normalize_text (short)" => fn -> NLP.normalize_text(czech_text_short) end,
    "normalize_text (medium)" => fn -> NLP.normalize_text(czech_text_medium) end,
    "normalize_text (long)" => fn -> NLP.normalize_text(czech_text_long) end
  },
  warmup: 1,
  time: 3,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== Entity Extraction Benchmarks ===\n")

Benchee.run(
  %{
    "extract_entities (short)" => fn -> NLP.extract_entities(czech_text_short) end,
    "extract_entities (medium)" => fn -> NLP.extract_entities(czech_text_medium) end,
    "extract_entities (long)" => fn -> NLP.extract_entities(czech_text_long) end
  },
  warmup: 1,
  time: 3,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== IČO Validation Benchmarks ===\n")

valid_icos = ["25596641", "26168685", "45274649", "00000019"]
invalid_icos = ["12345678", "00000000", "99999999", "invalid"]

Benchee.run(
  %{
    "validate_ico (valid)" => fn ->
      Enum.each(valid_icos, &NLP.validate_ico/1)
    end,
    "validate_ico (invalid)" => fn ->
      Enum.each(invalid_icos, &NLP.validate_ico/1)
    end
  },
  warmup: 1,
  time: 2,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== Quality Assessment Benchmarks ===\n")

Benchee.run(
  %{
    "assess_text_quality (short)" => fn -> NLP.assess_text_quality(czech_text_short) end,
    "assess_text_quality (medium)" => fn -> NLP.assess_text_quality(czech_text_medium) end,
    "assess_text_quality (long)" => fn -> NLP.assess_text_quality(czech_text_long) end
  },
  warmup: 1,
  time: 3,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== Keyword Extraction Benchmarks ===\n")

Benchee.run(
  %{
    "extract_keywords (medium)" => fn -> NLP.extract_keywords(czech_text_medium) end,
    "extract_keywords (long)" => fn -> NLP.extract_keywords(czech_text_long) end
  },
  warmup: 1,
  time: 3,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== Language Detection Benchmarks ===\n")

english_text = "The company was founded in 2020 and is headquartered in London."

Benchee.run(
  %{
    "detect_czech (Czech)" => fn -> NLP.detect_czech(czech_text_medium) end,
    "detect_czech (English)" => fn -> NLP.detect_czech(english_text) end
  },
  warmup: 1,
  time: 2,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n=== Integrated Pipeline Benchmarks ===\n")

Benchee.run(
  %{
    "full_pipeline (normalize + extract + quality)" => fn ->
      {:ok, normalized} = NLP.normalize_text(czech_text_medium)
      {:ok, _entities} = NLP.extract_entities(normalized)
      {:ok, _quality} = NLP.assess_text_quality(normalized)
    end,
    "GA_with_NLP_fitness (10 individuals)" => fn ->
      small_pop = GA.initialize_population(10, test_spec)
      fitness_fn_nlp = fn chr ->
        {:ok, quality} = NLP.assess_text_quality(czech_text_short)
        quality.overall * chr.learning_rate
      end
      GA.evolve_generation(small_pop, fitness_fn_nlp, population_size: 10)
    end
  },
  warmup: 1,
  time: 5,
  formatters: [Benchee.Formatters.Console]
)

IO.puts("\n✅ ML AutoCrawler Benchmarks Complete!")
IO.puts("=" |> String.duplicate(60))
