defmodule PrismaticCore.MonteCarlo.Documentation.TutorialSystem do
  @moduledoc """
  # Monte Carlo Tutorial System

  Progressive tutorial system for learning Monte Carlo methods, from
  basic concepts to advanced simulation techniques.

  ## Overview

  The tutorial system provides a structured learning path with:
  - **Progressive Complexity** - Beginner to advanced content
  - **Interactive Examples** - Runnable code with live results
  - **Exercises** - Hands-on practice problems
  - **Knowledge Checks** - Validation of understanding
  - **Cross-References** - Links to related concepts and documentation

  ## Tutorial Tracks

  ### Track 1: Fundamentals (Beginner)
  1. Introduction to Randomness
  2. Basic Distributions
  3. Sampling Techniques
  4. Simple Simulations

  ### Track 2: Statistical Analysis (Intermediate)
  1. Descriptive Statistics
  2. Confidence Intervals
  3. Hypothesis Testing
  4. Convergence Analysis

  ### Track 3: Advanced Techniques (Advanced)
  1. Variance Reduction
  2. Importance Sampling
  3. MCMC Methods
  4. Risk Metrics (VaR, CVaR)

  ### Track 4: Applied Monte Carlo (Expert)
  1. Financial Modeling
  2. Option Pricing
  3. Portfolio Optimization
  4. Risk Management

  ## Usage

  ```elixir
  alias PrismaticCore.MonteCarlo.Documentation.TutorialSystem

  # List available tutorials
  TutorialSystem.list_tutorials()

  # Get a specific tutorial
  {:ok, tutorial} = TutorialSystem.get_tutorial("intro-to-distributions")

  # Generate tutorial documentation
  {:ok, paths} = TutorialSystem.generate_all()

  # Validate exercise solutions
  TutorialSystem.validate_exercise("normal-sampling-01", user_solution)
  ```
  """

  alias PrismaticCore.MonteCarlo.Documentation.MathNotation

  # ===========================================================================
  # Types
  # ===========================================================================

  @typedoc "Tutorial difficulty level"
  @type level :: :beginner | :intermediate | :advanced | :expert

  @typedoc "Tutorial track"
  @type track :: :fundamentals | :statistical_analysis | :advanced_techniques | :applied

  @typedoc "Tutorial specification"
  @type tutorial_spec :: %{
          id: String.t(),
          title: String.t(),
          track: track(),
          level: level(),
          estimated_time: non_neg_integer(),
          prerequisites: [String.t()],
          objectives: [String.t()],
          sections: [section_spec()],
          exercises: [exercise_spec()],
          knowledge_checks: [knowledge_check()],
          next_tutorials: [String.t()]
        }

  @typedoc "Tutorial section"
  @type section_spec :: %{
          id: String.t(),
          title: String.t(),
          content: String.t(),
          code_examples: [code_example()],
          math_formulas: [String.t()],
          tips: [String.t()] | nil,
          warnings: [String.t()] | nil
        }

  @typedoc "Code example specification"
  @type code_example :: %{
          title: String.t() | nil,
          code: String.t(),
          output: String.t() | nil,
          explanation: String.t() | nil,
          interactive: boolean()
        }

  @typedoc "Exercise specification"
  @type exercise_spec :: %{
          id: String.t(),
          difficulty: :easy | :medium | :hard | :challenge,
          prompt: String.t(),
          starter_code: String.t() | nil,
          hints: [String.t()],
          solution: String.t(),
          validation: (term() -> boolean()) | nil,
          points: non_neg_integer()
        }

  @typedoc "Knowledge check question"
  @type knowledge_check :: %{
          question: String.t(),
          options: [String.t()],
          correct_index: non_neg_integer(),
          explanation: String.t()
        }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Returns all available tutorials organized by track.
  """
  @spec list_tutorials() :: %{track() => [tutorial_spec()]}
  def list_tutorials do
    %{
      fundamentals: [
        intro_to_randomness(),
        basic_distributions(),
        sampling_techniques(),
        simple_simulations()
      ],
      statistical_analysis: [
        descriptive_statistics(),
        confidence_intervals(),
        hypothesis_testing(),
        convergence_analysis()
      ],
      advanced_techniques: [
        variance_reduction(),
        importance_sampling(),
        mcmc_methods(),
        risk_metrics()
      ],
      applied: [
        financial_modeling(),
        option_pricing(),
        portfolio_optimization(),
        risk_management()
      ]
    }
  end

  @doc """
  Returns a list of all tutorial IDs.
  """
  @spec list_tutorial_ids() :: [String.t()]
  def list_tutorial_ids do
    list_tutorials()
    |> Map.values()
    |> List.flatten()
    |> Enum.map(& &1.id)
  end

  @doc """
  Gets a specific tutorial by ID.
  """
  @spec get_tutorial(String.t()) :: {:ok, tutorial_spec()} | {:error, :not_found}
  @doc """
  Gets tutorial given tutorial id.

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.get_tutorial("id_1")
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.get_tutorial("id_2")
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.get_tutorial("id_3")
    {:ok, result}
  """
  def get_tutorial(tutorial_id) do
    all_tutorials =
      list_tutorials()
      |> Map.values()
      |> List.flatten()

    case Enum.find(all_tutorials, &(&1.id == tutorial_id)) do
      nil -> {:error, :not_found}
      tutorial -> {:ok, tutorial}
    end
  end

  @doc """
  Gets the learning path for a given track.
  """
  @spec get_learning_path(track()) :: [tutorial_spec()]
  @doc """
  Gets learning path given track.

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.get_learning_path(arg_1)
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.get_learning_path(arg_2)
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.get_learning_path(arg_3)
    {:ok, result}
  """
  def get_learning_path(track) do
    Map.get(list_tutorials(), track, [])
  end

  @doc """
  Generates documentation for all tutorials.
  """
  @spec generate_all(keyword()) :: {:ok, [String.t()]} | {:error, term()}
  @doc """
  Executes generate all.

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.generate_all(arg_1)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.generate_all(arg_2)
    result

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.generate_all(arg_3)
    result
  """
  def generate_all(opts \\ []) do
    output_dir = Keyword.get(opts, :output_dir, "doc/monte_carlo/tutorials")
    format = Keyword.get(opts, :format, :markdown)

    tutorials = list_tutorials() |> Map.values() |> List.flatten()

    results =
      Enum.map(tutorials, fn tutorial ->
        content = generate_tutorial_content(tutorial, format)
        path = Path.join(output_dir, "#{tutorial.id}.md")
        {path, content}
      end)

    {:ok, Enum.map(results, fn {path, _} -> path end)}
  end

  @doc """
  Validates an exercise solution.
  """
  @spec validate_exercise(String.t(), term()) ::
          {:ok, :correct} | {:ok, :partial, String.t()} | {:error, String.t()}
  def validate_exercise(exercise_id, solution) do
    exercise = find_exercise(exercise_id)

    cond do
      is_nil(exercise) ->
        {:error, "Exercise not found: #{exercise_id}"}

      is_nil(exercise.validation) ->
        # No validation function, compare with solution
        if normalize_code(solution) == normalize_code(exercise.solution) do
          {:ok, :correct}
        else
          {:ok, :partial, "Solution differs from expected"}
        end

      is_function(exercise.validation, 1) ->
        if exercise.validation.(solution) do
          {:ok, :correct}
        else
          {:error, "Solution validation failed"}
        end

      true ->
        {:error, "Invalid validation configuration"}
    end
  end

  @doc """
  Gets hints for an exercise.
  """
  @spec get_exercise_hints(String.t(), non_neg_integer()) :: {:ok, [String.t()]} | {:error, :not_found}
  @doc """
  Gets exercise hints given exercise id.

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.get_exercise_hints("id_1", arg_1)
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.get_exercise_hints("id_2", arg_2)
    {:ok, result}

    iex> PrismaticCore.MonteCarlo.Documentation.TutorialSystem.get_exercise_hints("id_3", arg_3)
    {:ok, result}
  """
  def get_exercise_hints(exercise_id, num_hints \\ 1) do
    case find_exercise(exercise_id) do
      nil -> {:error, :not_found}
      exercise -> {:ok, Enum.take(exercise.hints, num_hints)}
    end
  end

  # ===========================================================================
  # Tutorial Definitions - Track 1: Fundamentals
  # ===========================================================================

  defp intro_to_randomness do
    %{
      id: "intro-to-randomness",
      title: "Introduction to Randomness and Random Variables",
      track: :fundamentals,
      level: :beginner,
      estimated_time: 30,
      prerequisites: [],
      objectives: [
        "Understand what randomness means in computing",
        "Learn about pseudo-random number generators",
        "Understand random variables and their properties",
        "Write your first random sampling code"
      ],
      sections: [
        %{
          id: "what-is-randomness",
          title: "What is Randomness?",
          content: """
          Randomness is fundamental to Monte Carlo simulation. In computing, we use
          **pseudo-random number generators (PRNGs)** that produce sequences of numbers
          that appear random but are actually deterministic.

          Key concepts:
          - **True randomness** vs **pseudo-randomness**
          - **Seeds** for reproducibility
          - **Statistical properties** of random sequences
          """,
          code_examples: [
            %{
              title: "Basic random number generation",
              code: """
              # Generate a random number between 0 and 1
              :rand.uniform()

              # Set a seed for reproducibility
              :rand.seed(:exsplus, {1, 2, 3})
              :rand.uniform()  # Always returns the same value with same seed
              """,
              output: "0.7845...",
              explanation: "Erlang's :rand module provides fast, high-quality random numbers",
              interactive: true
            }
          ],
          math_formulas: [],
          tips: ["Always set a seed when you need reproducible results"],
          warnings: nil
        },
        %{
          id: "random-variables",
          title: "Random Variables",
          content: """
          A **random variable** is a variable whose value depends on random outcomes.
          Random variables can be:
          - **Discrete** - takes specific values (e.g., dice roll: 1-6)
          - **Continuous** - takes any value in a range (e.g., height)

          The **probability distribution** describes how likely each value is.
          """,
          code_examples: [
            %{
              title: "Discrete random variable (coin flip)",
              code: """
              # Simulate a coin flip (Bernoulli distribution)
              if :rand.uniform() < 0.5, do: :heads, else: :tails

              # Simulate 10 flips
              for _ <- 1..10 do
                if :rand.uniform() < 0.5, do: :heads, else: :tails
              end
              """,
              output: "[:heads, :tails, :heads, ...]",
              explanation: "Each flip has 50% chance of heads or tails",
              interactive: true
            }
          ],
          math_formulas: [
            "P(X = x) \\text{ for discrete}",
            "f(x) \\text{ (PDF) for continuous}"
          ],
          tips: nil,
          warnings: nil
        }
      ],
      exercises: [
        %{
          id: "random-01",
          difficulty: :easy,
          prompt: "Write a function that simulates rolling a fair 6-sided die.",
          starter_code: """
          def roll_die do
            # Your code here
          end
          """,
          hints: [
            "Use :rand.uniform/1 with an argument",
            ":rand.uniform(6) returns 1-6"
          ],
          solution: """
          def roll_die do
            :rand.uniform(6)
          end
          """,
          validation: fn result ->
            is_integer(result) and result >= 1 and result <= 6
          end,
          points: 10
        },
        %{
          id: "random-02",
          difficulty: :medium,
          prompt: "Simulate 1000 dice rolls and calculate the average.",
          starter_code: """
          def average_dice_rolls(n) do
            # Roll n times and return average
          end
          """,
          hints: [
            "Use Enum.map to generate samples",
            "Use Enum.sum and divide by count"
          ],
          solution: """
          def average_dice_rolls(n) do
            rolls = for _ <- 1..n, do: :rand.uniform(6)
            Enum.sum(rolls) / n
          end
          """,
          validation: fn result ->
            is_number(result) and result >= 1 and result <= 6
          end,
          points: 20
        }
      ],
      knowledge_checks: [
        %{
          question: "What is the expected value of a fair 6-sided die?",
          options: ["3", "3.5", "4", "6"],
          correct_index: 1,
          explanation: "E[X] = (1+2+3+4+5+6)/6 = 21/6 = 3.5"
        }
      ],
      next_tutorials: ["basic-distributions"]
    }
  end

  defp basic_distributions do
    %{
      id: "basic-distributions",
      title: "Basic Probability Distributions",
      track: :fundamentals,
      level: :beginner,
      estimated_time: 45,
      prerequisites: ["intro-to-randomness"],
      objectives: [
        "Understand uniform, normal, and exponential distributions",
        "Learn to sample from each distribution",
        "Visualize distribution shapes",
        "Choose appropriate distributions for problems"
      ],
      sections: [
        %{
          id: "uniform-distribution",
          title: "Uniform Distribution",
          content: """
          The **uniform distribution** is the simplest continuous distribution.
          Every value in the range [a, b] is equally likely.

          Common uses:
          - Random selection
          - Initial exploration
          - Transforming to other distributions
          """,
          code_examples: [
            %{
              title: "Sampling from uniform distribution",
              code: """
              alias PrismaticCore.MonteCarlo

              # Standard uniform [0, 1]
              MonteCarlo.sample(:uniform)

              # Custom range [10, 20]
              MonteCarlo.sample(:uniform, min: 10, max: 20)

              # Multiple samples
              MonteCarlo.sample_n(:uniform, 1000, min: 0, max: 100)
              """,
              output: "0.7234...",
              explanation: nil,
              interactive: true
            }
          ],
          math_formulas: [
            MathNotation.formula_template(:uniform)
          ],
          tips: ["Uniform is the building block for generating other distributions"],
          warnings: nil
        },
        %{
          id: "normal-distribution",
          title: "Normal (Gaussian) Distribution",
          content: """
          The **normal distribution** is the most important distribution in statistics.
          It's characterized by the famous "bell curve" shape.

          Key properties:
          - Symmetric around the mean
          - 68% of values within 1 standard deviation
          - 95% within 2 standard deviations
          - 99.7% within 3 standard deviations
          """,
          code_examples: [
            %{
              title: "Sampling from normal distribution",
              code: """
              alias PrismaticCore.MonteCarlo

              # Standard normal N(0, 1)
              MonteCarlo.sample(:normal)

              # Custom mean and std dev
              MonteCarlo.sample(:normal, mean: 100, std: 15)  # IQ-like

              # Large sample for statistics
              samples = MonteCarlo.sample_n(:normal, 10_000, mean: 0, std: 1)
              MonteCarlo.compute_statistics(samples)
              """,
              output: "0.2345...",
              explanation: "Uses Box-Muller transform internally",
              interactive: true
            }
          ],
          math_formulas: [
            MathNotation.formula_template(:normal)
          ],
          tips: [
            "Many real-world phenomena follow normal distribution",
            "Central Limit Theorem: averages of any distribution approach normal"
          ],
          warnings: ["Normal extends to infinity - not suitable for strictly positive values"]
        },
        %{
          id: "exponential-distribution",
          title: "Exponential Distribution",
          content: """
          The **exponential distribution** models time between events in a Poisson process.
          It's characterized by a constant hazard rate.

          Common uses:
          - Time between arrivals
          - Equipment failure times
          - Service times
          """,
          code_examples: [
            %{
              title: "Sampling from exponential distribution",
              code: """
              alias PrismaticCore.MonteCarlo

              # Standard exponential (rate = 1)
              MonteCarlo.sample(:exponential)

              # Custom rate (average wait time = 1/lambda)
              MonteCarlo.sample(:exponential, lambda: 0.5)  # avg wait = 2

              # Simulate arrival times
              arrivals = Enum.scan(1..10, 0, fn _, acc ->
                acc + MonteCarlo.sample(:exponential, lambda: 2)
              end)
              """,
              output: "1.234...",
              explanation: "Memoryless property: P(X > s+t | X > s) = P(X > t)",
              interactive: true
            }
          ],
          math_formulas: [
            MathNotation.formula_template(:exponential)
          ],
          tips: ["The exponential distribution is 'memoryless'"],
          warnings: nil
        }
      ],
      exercises: [
        %{
          id: "dist-01",
          difficulty: :easy,
          prompt: "Generate 1000 samples from N(50, 10) and compute mean.",
          starter_code: nil,
          hints: ["Use sample_n with mean: 50, std: 10"],
          solution: """
          samples = MonteCarlo.sample_n(:normal, 1000, mean: 50, std: 10)
          Enum.sum(samples) / 1000
          """,
          validation: fn result ->
            is_number(result) and result >= 40 and result <= 60
          end,
          points: 15
        },
        %{
          id: "dist-02",
          difficulty: :medium,
          prompt: "Verify the 68-95-99.7 rule for the normal distribution.",
          starter_code: nil,
          hints: [
            "Generate many samples from N(0,1)",
            "Count how many fall within 1, 2, 3 standard deviations"
          ],
          solution: """
          samples = MonteCarlo.sample_n(:normal, 100_000, mean: 0, std: 1)
          within_1sd = Enum.count(samples, &(abs(&1) <= 1)) / 100_000
          within_2sd = Enum.count(samples, &(abs(&1) <= 2)) / 100_000
          within_3sd = Enum.count(samples, &(abs(&1) <= 3)) / 100_000
          {within_1sd, within_2sd, within_3sd}
          # Expected: ~{0.68, 0.95, 0.997}
          """,
          validation: nil,
          points: 25
        }
      ],
      knowledge_checks: [
        %{
          question: "Which distribution has the 'memoryless' property?",
          options: ["Normal", "Uniform", "Exponential", "Beta"],
          correct_index: 2,
          explanation: "The exponential distribution is the only continuous memoryless distribution"
        },
        %{
          question: "What percentage of values fall within 2 standard deviations of the mean in a normal distribution?",
          options: ["68%", "95%", "99%", "99.7%"],
          correct_index: 1,
          explanation: "The 68-95-99.7 rule states that approximately 95% of values are within 2 standard deviations"
        }
      ],
      next_tutorials: ["sampling-techniques"]
    }
  end

  defp sampling_techniques do
    %{
      id: "sampling-techniques",
      title: "Sampling Techniques",
      track: :fundamentals,
      level: :beginner,
      estimated_time: 40,
      prerequisites: ["basic-distributions"],
      objectives: [
        "Learn inverse transform sampling",
        "Understand rejection sampling",
        "Implement custom samplers",
        "Choose appropriate sampling methods"
      ],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["simple-simulations"]
    }
  end

  defp simple_simulations do
    %{
      id: "simple-simulations",
      title: "Simple Monte Carlo Simulations",
      track: :fundamentals,
      level: :beginner,
      estimated_time: 50,
      prerequisites: ["sampling-techniques"],
      objectives: [
        "Design and run basic simulations",
        "Estimate pi using Monte Carlo",
        "Simulate random walks",
        "Understand Monte Carlo integration"
      ],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["descriptive-statistics"]
    }
  end

  # ===========================================================================
  # Tutorial Definitions - Track 2: Statistical Analysis
  # ===========================================================================

  defp descriptive_statistics do
    %{
      id: "descriptive-statistics",
      title: "Descriptive Statistics for Simulations",
      track: :statistical_analysis,
      level: :intermediate,
      estimated_time: 45,
      prerequisites: ["simple-simulations"],
      objectives: [
        "Compute mean, variance, and standard deviation",
        "Calculate percentiles and quantiles",
        "Understand skewness and kurtosis",
        "Create histograms and visualizations"
      ],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["confidence-intervals"]
    }
  end

  defp confidence_intervals do
    %{
      id: "confidence-intervals",
      title: "Confidence Intervals and Error Bounds",
      track: :statistical_analysis,
      level: :intermediate,
      estimated_time: 50,
      prerequisites: ["descriptive-statistics"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["hypothesis-testing"]
    }
  end

  defp hypothesis_testing do
    %{
      id: "hypothesis-testing",
      title: "Hypothesis Testing with Monte Carlo",
      track: :statistical_analysis,
      level: :intermediate,
      estimated_time: 60,
      prerequisites: ["confidence-intervals"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["convergence-analysis"]
    }
  end

  defp convergence_analysis do
    %{
      id: "convergence-analysis",
      title: "Convergence Analysis",
      track: :statistical_analysis,
      level: :intermediate,
      estimated_time: 55,
      prerequisites: ["hypothesis-testing"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["variance-reduction"]
    }
  end

  # ===========================================================================
  # Tutorial Definitions - Track 3: Advanced Techniques
  # ===========================================================================

  defp variance_reduction do
    %{
      id: "variance-reduction",
      title: "Variance Reduction Techniques",
      track: :advanced_techniques,
      level: :advanced,
      estimated_time: 70,
      prerequisites: ["convergence-analysis"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["importance-sampling"]
    }
  end

  defp importance_sampling do
    %{
      id: "importance-sampling",
      title: "Importance Sampling",
      track: :advanced_techniques,
      level: :advanced,
      estimated_time: 75,
      prerequisites: ["variance-reduction"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["mcmc-methods"]
    }
  end

  defp mcmc_methods do
    %{
      id: "mcmc-methods",
      title: "Markov Chain Monte Carlo (MCMC)",
      track: :advanced_techniques,
      level: :advanced,
      estimated_time: 90,
      prerequisites: ["importance-sampling"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["risk-metrics"]
    }
  end

  defp risk_metrics do
    %{
      id: "risk-metrics",
      title: "Risk Metrics: VaR and CVaR",
      track: :advanced_techniques,
      level: :advanced,
      estimated_time: 60,
      prerequisites: ["mcmc-methods"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["financial-modeling"]
    }
  end

  # ===========================================================================
  # Tutorial Definitions - Track 4: Applied
  # ===========================================================================

  defp financial_modeling do
    %{
      id: "financial-modeling",
      title: "Financial Modeling with Monte Carlo",
      track: :applied,
      level: :expert,
      estimated_time: 80,
      prerequisites: ["risk-metrics"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["option-pricing"]
    }
  end

  defp option_pricing do
    %{
      id: "option-pricing",
      title: "Option Pricing with Monte Carlo",
      track: :applied,
      level: :expert,
      estimated_time: 90,
      prerequisites: ["financial-modeling"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["portfolio-optimization"]
    }
  end

  defp portfolio_optimization do
    %{
      id: "portfolio-optimization",
      title: "Portfolio Optimization",
      track: :applied,
      level: :expert,
      estimated_time: 85,
      prerequisites: ["option-pricing"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: ["risk-management"]
    }
  end

  defp risk_management do
    %{
      id: "risk-management",
      title: "Enterprise Risk Management",
      track: :applied,
      level: :expert,
      estimated_time: 100,
      prerequisites: ["portfolio-optimization"],
      objectives: [],
      sections: [],
      exercises: [],
      knowledge_checks: [],
      next_tutorials: []
    }
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp find_exercise(exercise_id) do
    list_tutorials()
    |> Map.values()
    |> List.flatten()
    |> Enum.flat_map(& &1.exercises)
    |> Enum.find(&(&1.id == exercise_id))
  end

  defp normalize_code(code) when is_binary(code) do
    code
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp normalize_code(_), do: ""

  defp generate_tutorial_content(tutorial, :markdown) do
    """
    # #{tutorial.title}

    **Track**: #{tutorial.track |> Atom.to_string() |> String.replace("_", " ") |> String.capitalize()}
    **Level**: #{tutorial.level}
    **Estimated Time**: #{tutorial.estimated_time} minutes

    #{if tutorial.prerequisites != [], do: "**Prerequisites**: #{Enum.join(tutorial.prerequisites, ", ")}\n", else: ""}

    ## Learning Objectives

    #{Enum.map_join(tutorial.objectives, "\n", &"- #{&1}")}

    #{generate_sections_markdown(tutorial.sections)}

    #{generate_exercises_markdown(tutorial.exercises)}

    #{generate_knowledge_checks_markdown(tutorial.knowledge_checks)}

    #{if tutorial.next_tutorials != [], do: "## Next Steps\n\nContinue with: #{Enum.join(tutorial.next_tutorials, ", ")}", else: ""}
    """
  end

  defp generate_sections_markdown(sections) do
    Enum.map_join(sections, "\n\n", fn section ->
      """
      ## #{section.title}

      #{section.content}

      #{generate_code_examples_markdown(section.code_examples)}

      #{generate_formulas_markdown(section.math_formulas)}

      #{if section.tips, do: "**Tips**: #{Enum.join(section.tips, "; ")}", else: ""}
      #{if section.warnings, do: "**Warning**: #{Enum.join(section.warnings, "; ")}", else: ""}
      """
    end)
  end

  defp generate_code_examples_markdown(examples) do
    Enum.map_join(examples, "\n\n", fn ex ->
      """
      #{if ex.title, do: "### #{ex.title}", else: ""}

      ```elixir
      #{ex.code}
      ```

      #{if ex.output, do: "Output: `#{ex.output}`", else: ""}
      #{if ex.explanation, do: "_#{ex.explanation}_", else: ""}
      """
    end)
  end

  defp generate_formulas_markdown(formulas) do
    if formulas == [] do
      ""
    else
      Enum.map_join(formulas, "\n", &"$$#{&1}$$")
    end
  end

  defp generate_exercises_markdown(exercises) do
    if exercises == [] do
      ""
    else
      """
      ## Exercises

      #{Enum.map_join(exercises, "\n\n", fn ex ->
        """
        ### Exercise: #{ex.id} (#{ex.difficulty}, #{ex.points} points)

        #{ex.prompt}

        #{if ex.starter_code, do: "```elixir\n#{ex.starter_code}\n```", else: ""}

        <details>
        <summary>Hints</summary>
        #{Enum.map_join(ex.hints, "\n", &"- #{&1}")}
        </details>

        <details>
        <summary>Solution</summary>

        ```elixir
        #{ex.solution}
        ```
        </details>
        """
      end)}
      """
    end
  end

  defp generate_knowledge_checks_markdown(checks) do
    if checks == [] do
      ""
    else
      """
      ## Knowledge Check

      #{Enum.map_join(Enum.with_index(checks), "\n\n", fn {check, i} ->
        """
        **Q#{i + 1}**: #{check.question}

        #{Enum.map_join(Enum.with_index(check.options), "\n", fn {opt, j} ->
          "#{j + 1}. #{opt}"
        end)}

        <details>
        <summary>Answer</summary>
        Correct: #{Enum.at(check.options, check.correct_index)}

        #{check.explanation}
        </details>
        """
      end)}
      """
    end
  end
end
