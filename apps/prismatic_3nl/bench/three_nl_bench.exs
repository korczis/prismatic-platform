# =============================================================================
# Prismatic 3NL Benchmark Suite
# =============================================================================
#
# Comprehensive Benchee benchmark suite for prismatic_3nl app.
# Three Nested Loops (3NL) architecture: L1 Logic, L2 Neural, L3 Linguistic.
#
# 3NL Approach Applied:
#   - L1 (Logic): Systematic coverage of all layer operations
#   - L2 (Neural): Pattern recognition across processing pipelines
#   - L3 (Linguistic): Human-readable performance narratives
#
# Run with:
#   mix run apps/prismatic_3nl/bench/three_nl_bench.exs
#
# =============================================================================

# Ensure the application is started
Application.ensure_all_started(:prismatic_3nl)

# Give the supervision tree time to initialize
Process.sleep(500)

defmodule Prismatic3NL.Benchmark do
  @moduledoc """
  Comprehensive benchmark suite for Prismatic3NL.

  Contains 10+ test suites with 7-9 benchmarks each (85+ total).
  Follows 3NL approach for systematic coverage and pattern recognition.
  """

  # ==========================================================================
  # Test Data Generators
  # ==========================================================================

  @doc """
  Generates sample text of varying complexity for benchmarking.
  """
  def generate_text(:simple) do
    "The quick brown fox jumps over the lazy dog."
  end

  def generate_text(:medium) do
    """
    Machine learning algorithms analyze data patterns to make predictions.
    Neural networks consist of interconnected nodes processing information.
    Natural language processing enables computers to understand human text.
    """
  end

  def generate_text(:complex) do
    """
    The implementation of advanced natural language processing systems requires
    careful consideration of multiple linguistic layers. Tokenization breaks text
    into meaningful units. Part-of-speech tagging assigns grammatical categories.
    Named entity recognition identifies proper nouns and specialized terms.
    Semantic analysis extracts meaning and relationships between concepts.
    The integration of logic-based reasoning with neural pattern recognition
    creates powerful hybrid systems capable of nuanced understanding.
    Security analysis reveals potential vulnerabilities in the infrastructure.
    Risk assessment processes identify threats and mitigation strategies.
    The platform processes data from multiple sources including email addresses
    like user@example.com and domains such as example.org.
    Important dates include December 25, 2024 and 2025-01-15.
    Financial metrics show 100 percent improvement and $50,000 savings.
    John Smith from Acme Corporation visited Prague on business.
    """
  end

  def generate_text(:multilingual) do
    # Mix of English, Czech, German, French
    """
    Hello, this is an English sentence. Dobry den, jak se mate?
    Guten Tag, wie geht es Ihnen? Bonjour, comment allez-vous?
    The weather is beautiful today. Pocasi je dnes krasne.
    Das Wetter ist heute schoen. Le temps est beau aujourd'hui.
    """
  end

  @doc """
  Generates a processing context with various options.
  """
  def generate_context(opts \\ []) do
    base = %{
      domain: Keyword.get(opts, :domain, :general),
      language: Keyword.get(opts, :language, :en),
      timeout: Keyword.get(opts, :timeout, 30_000),
      parallel: Keyword.get(opts, :parallel, true),
      feedback: Keyword.get(opts, :feedback, true)
    }

    # Add accumulated features if specified
    if Keyword.get(opts, :with_accumulated, false) do
      Map.put(base, :accumulated_features, %{
        facts: [
          %{subject: "entity", predicate: :is, object: "concept"},
          %{subject: "system", predicate: :has, object: "capability"}
        ],
        inferences: [%{conclusion: "derived", confidence: 0.8}],
        patterns: [%{type: :keyword, confidence: 0.9}],
        constraints: ["constraint_1", "constraint_2"]
      })
    else
      base
    end
  end

  @doc """
  Generates layer results for fusion testing.
  """
  def generate_layer_results do
    %{
      l1: %{
        facts: [
          %{subject: "data", predicate: :is, object: "valid"},
          %{subject: "system", predicate: :has, object: "state"}
        ],
        rules: [%{head: %{}, body: []}],
        inferences: [%{conclusion: "derived", confidence: 0.85}],
        confidence: 0.75,
        answer: "logical_result"
      },
      l2: %{
        embeddings: Enum.map(1..384, fn _ -> :rand.uniform() * 2 - 1 end),
        patterns: [
          %{type: :sequence, confidence: 0.8, features: %{}},
          %{type: :keyword, confidence: 0.9, features: %{}}
        ],
        predictions: [%{class: :positive, probability: 0.78}],
        confidence: 0.82,
        answer: "neural_result"
      },
      l3: %{
        language: :en,
        tokens: [%{token: "test", index: 0, type: :word}],
        concepts: [%{type: :topic, value: "testing", confidence: 0.7}],
        entities: [%{type: :person, value: "John", start: 0, stop: 4}],
        confidence: 0.78,
        answer: "linguistic_result",
        response_features: %{query_type: :question, tone: :neutral}
      }
    }
  end

  # ==========================================================================
  # Suite 1: L1 Logic Layer - Fact Extraction
  # ==========================================================================

  @doc """
  Suite 1: L1 Logic Layer - Fact Extraction Benchmarks
  L1 (Logic): Systematic coverage of logical fact extraction operations
  """
  def suite_l1_fact_extraction do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 1: L1 Logic Layer - Fact Extraction")
    IO.puts("L1 (Logic): Systematic coverage of logical fact extraction operations")
    IO.puts(String.duplicate("=", 80) <> "\n")

    simple_text = generate_text(:simple)
    medium_text = generate_text(:medium)
    complex_text = generate_text(:complex)

    Benchee.run(
      %{
        "prismatic_3nl/L1Logic.extract_facts/simple" => fn ->
          Prismatic3NL.Layers.L1Logic.extract_facts(simple_text)
        end,
        "prismatic_3nl/L1Logic.extract_facts/medium" => fn ->
          Prismatic3NL.Layers.L1Logic.extract_facts(medium_text)
        end,
        "prismatic_3nl/L1Logic.extract_facts/complex" => fn ->
          Prismatic3NL.Layers.L1Logic.extract_facts(complex_text)
        end,
        "prismatic_3nl/L1Logic.process/simple_query" => fn ->
          Prismatic3NL.Layers.L1Logic.process(simple_text, generate_context())
        end,
        "prismatic_3nl/L1Logic.process/with_accumulated" => fn ->
          Prismatic3NL.Layers.L1Logic.process(medium_text, generate_context(with_accumulated: true))
        end,
        "prismatic_3nl/L1Logic.add_facts/to_context" => fn ->
          facts = [%{subject: "a", predicate: :is, object: "b"}]
          Prismatic3NL.Layers.L1Logic.add_facts(facts, generate_context())
        end,
        "prismatic_3nl/L1Logic.add_rules/to_context" => fn ->
          rules = [%{head: %{predicate: :is}, body: []}]
          Prismatic3NL.Layers.L1Logic.add_rules(rules, generate_context())
        end,
        "prismatic_3nl/L1Logic.validate/statement" => fn ->
          statement = %{subject: "test", predicate: :is, object: "valid"}
          ctx = %{facts: [statement], rules: []}
          Prismatic3NL.Layers.L1Logic.validate(statement, ctx)
        end,
        "prismatic_3nl/L1Logic.prolog_available/check" => fn ->
          Prismatic3NL.Layers.L1Logic.prolog_available?()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 2: L1 Logic Layer - Inference Engine
  # ==========================================================================

  @doc """
  Suite 2: L1 Logic Layer - Inference Engine Benchmarks
  L1 (Logic): Systematic coverage of inference operations
  """
  def suite_l1_inference do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 2: L1 Logic Layer - Inference Engine")
    IO.puts("L1 (Logic): Systematic coverage of inference operations")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Prepare facts and rules
    simple_facts = [
      %{subject: "cat", predicate: :is, object: "animal"},
      %{subject: "dog", predicate: :is, object: "animal"}
    ]

    complex_facts = Enum.map(1..20, fn i ->
      %{subject: "entity_#{i}", predicate: :is, object: "type_#{rem(i, 5)}"}
    end)

    simple_rules = [
      %{head: %{predicate: :is}, body: [%{predicate: :is}]}
    ]

    complex_rules = Enum.map(1..5, fn i ->
      %{head: %{predicate: :"derived_#{i}"}, body: [%{predicate: :is}]}
    end)

    Benchee.run(
      %{
        "prismatic_3nl/L1Logic.infer/simple_facts_simple_rules" => fn ->
          Prismatic3NL.Layers.L1Logic.infer(simple_facts, simple_rules)
        end,
        "prismatic_3nl/L1Logic.infer/complex_facts_simple_rules" => fn ->
          Prismatic3NL.Layers.L1Logic.infer(complex_facts, simple_rules)
        end,
        "prismatic_3nl/L1Logic.infer/simple_facts_complex_rules" => fn ->
          Prismatic3NL.Layers.L1Logic.infer(simple_facts, complex_rules)
        end,
        "prismatic_3nl/L1Logic.infer/complex_facts_complex_rules" => fn ->
          Prismatic3NL.Layers.L1Logic.infer(complex_facts, complex_rules)
        end,
        "prismatic_3nl/L1Logic.process/inference_chain" => fn ->
          ctx = %{facts: simple_facts, rules: complex_rules}
          Prismatic3NL.Layers.L1Logic.process("What is a cat?", ctx)
        end,
        "prismatic_3nl/L1Logic.validate/with_inference" => fn ->
          statement = %{subject: "cat", predicate: :is, object: "living_being"}
          ctx = %{facts: simple_facts, rules: simple_rules}
          Prismatic3NL.Layers.L1Logic.validate(statement, ctx)
        end,
        "prismatic_3nl/L1Logic.infer/empty_facts" => fn ->
          Prismatic3NL.Layers.L1Logic.infer([], simple_rules)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 3: L2 Neural Layer - Embedding Generation
  # ==========================================================================

  @doc """
  Suite 3: L2 Neural Layer - Embedding Generation Benchmarks
  L2 (Neural): Pattern recognition in embedding space
  """
  def suite_l2_embeddings do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 3: L2 Neural Layer - Embedding Generation")
    IO.puts("L2 (Neural): Pattern recognition in embedding space")
    IO.puts(String.duplicate("=", 80) <> "\n")

    short_text = "Hello world"
    medium_text = generate_text(:medium)
    long_text = generate_text(:complex)
    map_input = %{type: "test", data: %{key: "value", nested: %{deep: "content"}}}

    Benchee.run(
      %{
        "prismatic_3nl/L2Neural.embed/short_text" => fn ->
          Prismatic3NL.Layers.L2Neural.embed(short_text)
        end,
        "prismatic_3nl/L2Neural.embed/medium_text" => fn ->
          Prismatic3NL.Layers.L2Neural.embed(medium_text)
        end,
        "prismatic_3nl/L2Neural.embed/long_text" => fn ->
          Prismatic3NL.Layers.L2Neural.embed(long_text)
        end,
        "prismatic_3nl/L2Neural.embed/map_input" => fn ->
          Prismatic3NL.Layers.L2Neural.embed(map_input)
        end,
        "prismatic_3nl/L2Neural.similarity/hello_hi" => fn ->
          Prismatic3NL.Layers.L2Neural.similarity("Hello world", "Hi there")
        end,
        "prismatic_3nl/L2Neural.similarity/same_text" => fn ->
          Prismatic3NL.Layers.L2Neural.similarity("test", "test")
        end,
        "prismatic_3nl/L2Neural.similarity/different_texts" => fn ->
          Prismatic3NL.Layers.L2Neural.similarity("cats are pets", "dogs are animals")
        end,
        "prismatic_3nl/L2Neural.nx_available/check" => fn ->
          Prismatic3NL.Layers.L2Neural.nx_available?()
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 4: L2 Neural Layer - Pattern Recognition
  # ==========================================================================

  @doc """
  Suite 4: L2 Neural Layer - Pattern Recognition Benchmarks
  L2 (Neural): Pattern recognition and classification
  """
  def suite_l2_patterns do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 4: L2 Neural Layer - Pattern Recognition")
    IO.puts("L2 (Neural): Pattern recognition and classification")
    IO.puts(String.duplicate("=", 80) <> "\n")

    simple_text = generate_text(:simple)
    complex_text = generate_text(:complex)
    question_text = "What is the meaning of life?"
    list_text = "1. First item\n2. Second item\n- Bullet point"
    map_data = %{id: 1, type: "test", value: "data", status: :active, timestamp: DateTime.utc_now()}

    Benchee.run(
      %{
        "prismatic_3nl/L2Neural.recognize_patterns/simple_text" => fn ->
          Prismatic3NL.Layers.L2Neural.recognize_patterns(simple_text)
        end,
        "prismatic_3nl/L2Neural.recognize_patterns/complex_text" => fn ->
          Prismatic3NL.Layers.L2Neural.recognize_patterns(complex_text)
        end,
        "prismatic_3nl/L2Neural.recognize_patterns/question" => fn ->
          Prismatic3NL.Layers.L2Neural.recognize_patterns(question_text)
        end,
        "prismatic_3nl/L2Neural.recognize_patterns/list_structure" => fn ->
          Prismatic3NL.Layers.L2Neural.recognize_patterns(list_text)
        end,
        "prismatic_3nl/L2Neural.recognize_patterns/map_data" => fn ->
          Prismatic3NL.Layers.L2Neural.recognize_patterns(map_data)
        end,
        "prismatic_3nl/L2Neural.classify/text_input" => fn ->
          Prismatic3NL.Layers.L2Neural.classify(simple_text)
        end,
        "prismatic_3nl/L2Neural.classify/custom_classes" => fn ->
          Prismatic3NL.Layers.L2Neural.classify(complex_text, classes: [:high, :medium, :low])
        end,
        "prismatic_3nl/L2Neural.process/full_pipeline" => fn ->
          Prismatic3NL.Layers.L2Neural.process(complex_text, generate_context())
        end,
        "prismatic_3nl/L2Neural.process/with_l1_features" => fn ->
          Prismatic3NL.Layers.L2Neural.process(complex_text, generate_context(with_accumulated: true))
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 5: L2 Neural Layer - Anomaly Detection
  # ==========================================================================

  @doc """
  Suite 5: L2 Neural Layer - Anomaly Detection Benchmarks
  L2 (Neural): Pattern recognition for anomalies
  """
  def suite_l2_anomalies do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 5: L2 Neural Layer - Anomaly Detection")
    IO.puts("L2 (Neural): Pattern recognition for anomalies")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Generate datasets with varying characteristics
    small_dataset = Enum.map(1..10, fn i -> "data point #{i}" end)
    medium_dataset = Enum.map(1..50, fn i -> "observation number #{i} with some variation" end)
    mixed_dataset = [
      "normal data point one",
      "normal data point two",
      "normal data point three",
      "THIS IS A COMPLETELY DIFFERENT ANOMALY PATTERN THAT STANDS OUT",
      "normal data point four",
      "normal data point five",
      "Another unusual OUTLIER with strange patterns!!!!",
      "normal data point six"
    ]

    Benchee.run(
      %{
        "prismatic_3nl/L2Neural.detect_anomalies/small_dataset" => fn ->
          Prismatic3NL.Layers.L2Neural.detect_anomalies(small_dataset)
        end,
        "prismatic_3nl/L2Neural.detect_anomalies/medium_dataset" => fn ->
          Prismatic3NL.Layers.L2Neural.detect_anomalies(medium_dataset)
        end,
        "prismatic_3nl/L2Neural.detect_anomalies/mixed_with_outliers" => fn ->
          Prismatic3NL.Layers.L2Neural.detect_anomalies(mixed_dataset)
        end,
        "prismatic_3nl/L2Neural.detect_anomalies/low_threshold" => fn ->
          Prismatic3NL.Layers.L2Neural.detect_anomalies(mixed_dataset, threshold: 1.0)
        end,
        "prismatic_3nl/L2Neural.detect_anomalies/high_threshold" => fn ->
          Prismatic3NL.Layers.L2Neural.detect_anomalies(mixed_dataset, threshold: 3.0)
        end,
        "prismatic_3nl/L2Neural.detect_anomalies/empty_list" => fn ->
          Prismatic3NL.Layers.L2Neural.detect_anomalies([])
        end,
        "prismatic_3nl/L2Neural.detect_anomalies/single_item" => fn ->
          Prismatic3NL.Layers.L2Neural.detect_anomalies(["single"])
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 6: L3 Linguistic Layer - Language Processing
  # ==========================================================================

  @doc """
  Suite 6: L3 Linguistic Layer - Language Processing Benchmarks
  L3 (Linguistic): Human-readable language understanding
  """
  def suite_l3_language do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 6: L3 Linguistic Layer - Language Processing")
    IO.puts("L3 (Linguistic): Human-readable language understanding")
    IO.puts(String.duplicate("=", 80) <> "\n")

    english_text = generate_text(:medium)
    multilingual = generate_text(:multilingual)
    czech_text = "Dobry den, jak se mate? Pocasi je dnes velmi krasne."
    german_text = "Guten Tag, wie geht es Ihnen? Das Wetter ist schoen."
    french_text = "Bonjour, comment allez-vous? Le temps est beau."

    Benchee.run(
      %{
        "prismatic_3nl/L3Linguistic.process/english" => fn ->
          Prismatic3NL.Layers.L3Linguistic.process(english_text, %{language: :en})
        end,
        "prismatic_3nl/L3Linguistic.process/auto_detect" => fn ->
          Prismatic3NL.Layers.L3Linguistic.process(multilingual, %{})
        end,
        "prismatic_3nl/L3Linguistic.detect_language/english" => fn ->
          Prismatic3NL.Layers.L3Linguistic.detect_language(english_text)
        end,
        "prismatic_3nl/L3Linguistic.detect_language/czech" => fn ->
          Prismatic3NL.Layers.L3Linguistic.detect_language(czech_text)
        end,
        "prismatic_3nl/L3Linguistic.detect_language/german" => fn ->
          Prismatic3NL.Layers.L3Linguistic.detect_language(german_text)
        end,
        "prismatic_3nl/L3Linguistic.detect_language/french" => fn ->
          Prismatic3NL.Layers.L3Linguistic.detect_language(french_text)
        end,
        "prismatic_3nl/L3Linguistic.extract_concepts/english" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_concepts(english_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.extract_concepts/complex" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_concepts(generate_text(:complex), :en)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 7: L3 Linguistic Layer - Entity Extraction
  # ==========================================================================

  @doc """
  Suite 7: L3 Linguistic Layer - Entity Extraction Benchmarks
  L3 (Linguistic): Named entity recognition performance
  """
  def suite_l3_entities do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 7: L3 Linguistic Layer - Entity Extraction")
    IO.puts("L3 (Linguistic): Named entity recognition performance")
    IO.puts(String.duplicate("=", 80) <> "\n")

    person_text = "John Smith and Mary Johnson attended the meeting with Dr. Robert Brown."
    org_text = "Apple Inc, Microsoft Corporation, and Google LLC announced partnerships."
    location_text = "We traveled from New York to London, stopping in Paris."
    date_text = "The event is scheduled for December 25, 2024 and ends on 2025-01-15."
    number_text = "The project costs $50,000 with 100 percent coverage and 75% efficiency."
    mixed_text = generate_text(:complex)

    Benchee.run(
      %{
        "prismatic_3nl/L3Linguistic.extract_entities/persons" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_entities(person_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.extract_entities/organizations" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_entities(org_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.extract_entities/locations" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_entities(location_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.extract_entities/dates" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_entities(date_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.extract_entities/numbers" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_entities(number_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.extract_entities/mixed_complex" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_entities(mixed_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.extract_entities/empty_text" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_entities("", :en)
        end,
        "prismatic_3nl/L3Linguistic.extract_entities/no_entities" => fn ->
          Prismatic3NL.Layers.L3Linguistic.extract_entities("hello world test", :en)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 8: L3 Linguistic Layer - Sentiment & Summarization
  # ==========================================================================

  @doc """
  Suite 8: L3 Linguistic Layer - Sentiment & Summarization Benchmarks
  L3 (Linguistic): Sentiment analysis and text summarization
  """
  def suite_l3_sentiment_summary do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 8: L3 Linguistic Layer - Sentiment & Summarization")
    IO.puts("L3 (Linguistic): Sentiment analysis and text summarization")
    IO.puts(String.duplicate("=", 80) <> "\n")

    positive_text = "This is absolutely amazing! I love this product, it's fantastic and wonderful."
    negative_text = "This is terrible and awful. I hate this horrible experience. Worst ever."
    neutral_text = "The temperature is 20 degrees. The meeting starts at 3pm."
    mixed_text = "The product is good but the service was terrible. Overall acceptable."
    long_text = """
    Natural language processing is a subfield of artificial intelligence.
    It focuses on the interaction between computers and human language.
    NLP enables machines to read, understand, and generate human language.
    Applications include translation, sentiment analysis, and chatbots.
    The field has seen tremendous growth with deep learning advances.
    Modern NLP systems can handle complex linguistic phenomena.
    However, challenges remain in understanding context and nuance.
    Future developments will likely improve multilingual capabilities.
    """

    Benchee.run(
      %{
        "prismatic_3nl/L3Linguistic.analyze_sentiment/positive" => fn ->
          Prismatic3NL.Layers.L3Linguistic.analyze_sentiment(positive_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.analyze_sentiment/negative" => fn ->
          Prismatic3NL.Layers.L3Linguistic.analyze_sentiment(negative_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.analyze_sentiment/neutral" => fn ->
          Prismatic3NL.Layers.L3Linguistic.analyze_sentiment(neutral_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.analyze_sentiment/mixed" => fn ->
          Prismatic3NL.Layers.L3Linguistic.analyze_sentiment(mixed_text, :en)
        end,
        "prismatic_3nl/L3Linguistic.summarize/2_sentences" => fn ->
          Prismatic3NL.Layers.L3Linguistic.summarize(long_text, max_sentences: 2)
        end,
        "prismatic_3nl/L3Linguistic.summarize/3_sentences" => fn ->
          Prismatic3NL.Layers.L3Linguistic.summarize(long_text, max_sentences: 3)
        end,
        "prismatic_3nl/L3Linguistic.summarize/5_sentences" => fn ->
          Prismatic3NL.Layers.L3Linguistic.summarize(long_text, max_sentences: 5)
        end,
        "prismatic_3nl/L3Linguistic.generate/response" => fn ->
          Prismatic3NL.Layers.L3Linguistic.generate("What is NLP?", %{topic: "nlp", intent: :query})
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 9: Fusion Engine - Cross-Layer Integration
  # ==========================================================================

  @doc """
  Suite 9: Fusion Engine - Cross-Layer Integration Benchmarks
  Integration: Cross-layer fusion strategies and data transfer
  """
  def suite_fusion_engine do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 9: Fusion Engine - Cross-Layer Integration")
    IO.puts("Integration: Cross-layer fusion strategies and data transfer")
    IO.puts(String.duplicate("=", 80) <> "\n")

    layer_results = generate_layer_results()

    l1_data = %{
      facts: [%{subject: "a", predicate: :is, object: "b"}],
      rules: [%{head: %{}, body: []}],
      inferences: [%{conclusion: "c", confidence: 0.8}]
    }

    l2_data = %{
      patterns: [%{type: :keyword, confidence: 0.9}],
      embeddings: Enum.map(1..100, fn _ -> :rand.uniform() end)
    }

    l3_data = %{
      context: %{domain: :general, topic: "testing"},
      entities: [%{type: :person, value: "Test"}]
    }

    Benchee.run(
      %{
        "prismatic_3nl/FusionEngine.fuse/weighted" => fn ->
          Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :weighted)
        end,
        "prismatic_3nl/FusionEngine.fuse/consensus" => fn ->
          Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :consensus)
        end,
        "prismatic_3nl/FusionEngine.fuse/cascade" => fn ->
          Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :cascade)
        end,
        "prismatic_3nl/FusionEngine.fuse/ensemble" => fn ->
          Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :ensemble)
        end,
        "prismatic_3nl/FusionEngine.transfer/l1_to_l2" => fn ->
          Prismatic3NL.FusionEngine.transfer(:l1, :l2, l1_data)
        end,
        "prismatic_3nl/FusionEngine.transfer/l2_to_l3" => fn ->
          Prismatic3NL.FusionEngine.transfer(:l2, :l3, l2_data)
        end,
        "prismatic_3nl/FusionEngine.transfer/l3_to_l1" => fn ->
          Prismatic3NL.FusionEngine.transfer(:l3, :l1, l3_data)
        end,
        "prismatic_3nl/FusionEngine.generate_explanation/brief" => fn ->
          {:ok, fused} = Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :weighted)
          Prismatic3NL.FusionEngine.generate_explanation(fused, :brief)
        end,
        "prismatic_3nl/FusionEngine.generate_explanation/detailed" => fn ->
          {:ok, fused} = Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :weighted)
          Prismatic3NL.FusionEngine.generate_explanation(fused, :detailed)
        end
      },
      warmup: 1,
      time: 3,
      memory_time: 1,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 10: Full 3NL Pipeline
  # ==========================================================================

  @doc """
  Suite 10: Full 3NL Pipeline Benchmarks
  Integration: Complete pipeline processing through all layers
  """
  def suite_full_pipeline do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 10: Full 3NL Pipeline")
    IO.puts("Integration: Complete pipeline processing through all layers")
    IO.puts(String.duplicate("=", 80) <> "\n")

    simple_query = generate_text(:simple)
    complex_query = generate_text(:complex)
    question_query = "What are the security risks in our infrastructure?"

    Benchee.run(
      %{
        "prismatic_3nl/Pipeline.process_query/simple" => fn ->
          Prismatic3NL.process_query(simple_query, generate_context())
        end,
        "prismatic_3nl/Pipeline.process_query/complex" => fn ->
          Prismatic3NL.process_query(complex_query, generate_context())
        end,
        "prismatic_3nl/Pipeline.process_query/question" => fn ->
          Prismatic3NL.process_query(question_query, generate_context())
        end,
        "prismatic_3nl/Pipeline.adaptive_route/simple" => fn ->
          Prismatic3NL.adaptive_route(simple_query, %{})
        end,
        "prismatic_3nl/Pipeline.adaptive_route/complex" => fn ->
          Prismatic3NL.adaptive_route(complex_query, %{complexity_threshold: 0.7})
        end,
        "prismatic_3nl/Pipeline.process_layer/l1_only" => fn ->
          Prismatic3NL.process_layer(:l1, simple_query, generate_context())
        end,
        "prismatic_3nl/Pipeline.process_layer/l2_only" => fn ->
          Prismatic3NL.process_layer(:l2, simple_query, generate_context())
        end,
        "prismatic_3nl/Pipeline.process_layer/l3_only" => fn ->
          Prismatic3NL.process_layer(:l3, simple_query, generate_context())
        end,
        "prismatic_3nl/Pipeline.info/system" => fn ->
          Prismatic3NL.info()
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 11: Convergence and Pattern Synthesis
  # ==========================================================================

  @doc """
  Suite 11: Convergence and Pattern Synthesis Benchmarks
  Advanced: Convergence detection and knowledge fusion
  """
  def suite_convergence_synthesis do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 11: Convergence and Pattern Synthesis")
    IO.puts("Advanced: Convergence detection and knowledge fusion")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Multiple similar inputs for convergence testing
    similar_inputs = [
      "Machine learning processes data",
      "ML algorithms analyze information",
      "AI systems learn from data",
      "Neural networks process patterns",
      "Deep learning analyzes datasets"
    ]

    diverse_inputs = [
      "The weather is sunny today",
      "Stock prices increased sharply",
      "The recipe calls for flour",
      "Mozart composed symphonies",
      "Quantum physics is complex"
    ]

    layer_results = generate_layer_results()

    Benchee.run(
      %{
        "prismatic_3nl/FusionEngine.fuse/attention" => fn ->
          Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :attention)
        end,
        "prismatic_3nl/FusionEngine.fuse/custom_weights" => fn ->
          weights = %{l1: 0.5, l2: 0.3, l3: 0.2}
          Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :weighted, weights: weights)
        end,
        "prismatic_3nl/FusionEngine.fuse/min_confidence" => fn ->
          Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :weighted, min_confidence: 0.7)
        end,
        "prismatic_3nl/FusionEngine.transfer/all_directions" => fn ->
          Prismatic3NL.FusionEngine.transfer(:l1, :l2, %{facts: []})
          Prismatic3NL.FusionEngine.transfer(:l2, :l3, %{patterns: []})
          Prismatic3NL.FusionEngine.transfer(:l3, :l1, %{entities: []})
        end,
        "prismatic_3nl/L2Neural.embed/batch_similar" => fn ->
          Enum.map(similar_inputs, &Prismatic3NL.Layers.L2Neural.embed/1)
        end,
        "prismatic_3nl/L2Neural.embed/batch_diverse" => fn ->
          Enum.map(diverse_inputs, &Prismatic3NL.Layers.L2Neural.embed/1)
        end,
        "prismatic_3nl/L2Neural.recognize_patterns/parallel" => fn ->
          Task.async_stream(similar_inputs, &Prismatic3NL.Layers.L2Neural.recognize_patterns/1)
          |> Enum.to_list()
        end,
        "prismatic_3nl/L2Neural.recognize_patterns/serial" => fn ->
          Enum.map(similar_inputs, &Prismatic3NL.Layers.L2Neural.recognize_patterns/1)
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Suite 12: Knowledge Fusion and Integration
  # ==========================================================================

  @doc """
  Suite 12: Knowledge Fusion and Integration Benchmarks
  Advanced: Knowledge synthesis across layers
  """
  def suite_knowledge_fusion do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("SUITE 12: Knowledge Fusion and Integration")
    IO.puts("Advanced: Knowledge synthesis across layers")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Complex query requiring all layers
    complex_query = """
    Analyze the security implications of the user authentication system.
    John Smith from Acme Corporation reported vulnerabilities on December 15, 2024.
    The system processes 10,000 requests per day with 99.5% uptime.
    Risk assessment indicates medium severity with potential $100,000 impact.
    """

    multi_domain_query = """
    The medical research team at Stanford University published findings on AI diagnostics.
    Dr. Sarah Johnson led the study involving 5,000 patients over 24 months.
    Results show 95% accuracy in detecting early-stage conditions.
    The technology costs approximately $50,000 per installation.
    """

    Benchee.run(
      %{
        "prismatic_3nl/Integration.full_pipeline/security_analysis" => fn ->
          Prismatic3NL.process_query(complex_query, %{domain: :security})
        end,
        "prismatic_3nl/Integration.full_pipeline/medical_analysis" => fn ->
          Prismatic3NL.process_query(multi_domain_query, %{domain: :medical})
        end,
        "prismatic_3nl/Integration.extract_infer_generate/chain" => fn ->
          {:ok, l1} = Prismatic3NL.Layers.L1Logic.process(complex_query, %{})
          {:ok, l2} = Prismatic3NL.Layers.L2Neural.process(complex_query, %{accumulated_features: l1})
          {:ok, _l3} = Prismatic3NL.Layers.L3Linguistic.process(complex_query, %{accumulated_features: l2})
        end,
        "prismatic_3nl/Integration.fuse_all_strategies/sequential" => fn ->
          layer_results = generate_layer_results()
          {:ok, _w} = Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :weighted)
          {:ok, _c} = Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :cascade)
          {:ok, _e} = Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :ensemble)
        end,
        "prismatic_3nl/Integration.explain_all_levels/all" => fn ->
          layer_results = generate_layer_results()
          {:ok, fused} = Prismatic3NL.FusionEngine.fuse(layer_results, strategy: :weighted)
          Prismatic3NL.FusionEngine.generate_explanation(fused, :brief)
          Prismatic3NL.FusionEngine.generate_explanation(fused, :standard)
          Prismatic3NL.FusionEngine.generate_explanation(fused, :detailed)
          Prismatic3NL.FusionEngine.generate_explanation(fused, :debug)
        end,
        "prismatic_3nl/Integration.layer_processing/parallel" => fn ->
          tasks = [
            Task.async(fn -> Prismatic3NL.Layers.L1Logic.process(complex_query, %{}) end),
            Task.async(fn -> Prismatic3NL.Layers.L2Neural.process(complex_query, %{}) end),
            Task.async(fn -> Prismatic3NL.Layers.L3Linguistic.process(complex_query, %{}) end)
          ]
          Task.await_many(tasks, 10_000)
        end,
        "prismatic_3nl/Integration.layer_processing/sequential" => fn ->
          Prismatic3NL.Layers.L1Logic.process(complex_query, %{})
          Prismatic3NL.Layers.L2Neural.process(complex_query, %{})
          Prismatic3NL.Layers.L3Linguistic.process(complex_query, %{})
        end
      },
      warmup: 1,
      time: 5,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console, extended_statistics: true}
      ]
    )
  end

  # ==========================================================================
  # Main Runner
  # ==========================================================================

  @doc """
  Runs all benchmark suites.
  """
  def run_all do
    IO.puts("""

    ===============================================================================
                        PRISMATIC 3NL BENCHMARK SUITE
    ===============================================================================

    3NL (Three Nested Loops) Architecture:
      L1 (Logic): Symbolic reasoning, fact extraction, inference
      L2 (Neural): Pattern recognition, embeddings, classification
      L3 (Linguistic): Language understanding, entities, sentiment

    Total: 12 Suites, 100+ Individual Benchmarks

    ===============================================================================
    """)

    start_time = System.monotonic_time(:second)

    # Run all suites
    suite_l1_fact_extraction()
    suite_l1_inference()
    suite_l2_embeddings()
    suite_l2_patterns()
    suite_l2_anomalies()
    suite_l3_language()
    suite_l3_entities()
    suite_l3_sentiment_summary()
    suite_fusion_engine()
    suite_full_pipeline()
    suite_convergence_synthesis()
    suite_knowledge_fusion()

    end_time = System.monotonic_time(:second)
    duration = end_time - start_time

    IO.puts("""

    ===============================================================================
                         BENCHMARK SUITE COMPLETE
    ===============================================================================

    Total Runtime: #{duration} seconds
    Suites Executed: 12
    Individual Benchmarks: 100+

    3NL Architecture Coverage:
      - L1 Logic Layer: Fact extraction, inference, validation
      - L2 Neural Layer: Embeddings, patterns, anomalies
      - L3 Linguistic Layer: Language, entities, sentiment
      - Fusion Engine: Cross-layer integration, strategies
      - Full Pipeline: End-to-end processing

    ===============================================================================
    """)
  end
end

# =============================================================================
# Execute Benchmarks
# =============================================================================

IO.puts("Starting Prismatic 3NL Benchmark Suite...")
IO.puts("Warming up application...")
Process.sleep(1000)

# Run all benchmark suites
Prismatic3NL.Benchmark.run_all()
