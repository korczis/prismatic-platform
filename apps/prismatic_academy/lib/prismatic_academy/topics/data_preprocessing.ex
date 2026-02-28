defmodule PrismaticAcademy.Topics.DataPreprocessing do
  @moduledoc """
  Data Preprocessing & Normalization - Foundation for Machine Learning Pipelines

  This topic teaches learners the mathematical foundations and practical
  application of data preprocessing techniques essential for machine learning.
  Covers Z-score standardization, robust scaling, min-max normalization,
  one-hot encoding, and positional encoding with hands-on execution using
  PrismaticAlgorithms.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: Normalization experiments on real datasets
  - **Glossary**: Z-score, robust scaling, normalization, standardization
  - **Related Topics**: Dimensionality reduction, probability calibration, drift detection
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "data-preprocessing",
    title: "Data Preprocessing & Normalization",
    description:
      "Master data preprocessing techniques essential for ML pipelines. Learn Z-score standardization, robust scaling, min-max normalization, and encoding methods with mathematical rigor and hands-on practice.",
    category: :engineering,
    difficulty: :beginner,
    estimated_duration: 60,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "normalization-experiment",
        "outlier-robustness-lab",
        "encoding-workshop",
        "pipeline-builder-lab"
      ],
      glossary: [
        "z-score",
        "robust-scaling",
        "min-max-normalization",
        "one-hot-encoding",
        "positional-encoding",
        "feature-scaling"
      ],
      related_topics: [
        "dimensionality-reduction",
        "probability-calibration",
        "distribution-drift-detection"
      ],
      prerequisites: []
    },
    content_sections: [
      "why_preprocessing",
      "normalization_methods",
      "robust_techniques",
      "encoding_strategies",
      "pipeline_construction",
      "practical_exercises"
    ],
    learning_objectives: [
      "Understand why preprocessing is critical for ML model performance",
      "Apply Z-score, robust, and min-max normalization correctly",
      "Choose appropriate normalization for different data distributions",
      "Implement encoding strategies for categorical and sequential data",
      "Build complete preprocessing pipelines with inverse transforms"
    ],
    evidence_types: [
      "normalization_comparison",
      "distribution_analysis",
      "pipeline_construction",
      "encoding_evaluation"
    ],
    success_criteria: %{
      normalizations_applied: 3,
      distributions_analyzed: 2,
      pipeline_constructed: true,
      inverse_transform_verified: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      why_preprocessing: %{
        title: "Why Preprocessing Matters",
        content: """
        ## The Foundation of Machine Learning

        Data preprocessing is the critical first step in any machine learning pipeline.
        Raw data is rarely suitable for direct model consumption due to:

        ### Common Data Issues

        | Issue | Impact | Solution |
        |-------|--------|----------|
        | **Scale differences** | Features with larger ranges dominate | Normalization |
        | **Outliers** | Skew statistics and model training | Robust scaling |
        | **Non-numeric data** | Algorithms require numeric input | Encoding |
        | **Missing patterns** | Incomplete information | Imputation |

        ### Mathematical Foundation

        Most ML algorithms assume features are on comparable scales:

        ```
        Gradient descent convergence: Step size ∝ feature scale
        Distance metrics: d(x,y) = √(Σ(xᵢ - yᵢ)²)  ← dominated by large-scale features
        Regularization: λ‖w‖² ← penalizes differently across scales
        ```

        ### Real-World Impact

        Without preprocessing, a model predicting house prices would let the
        "square footage" feature (range: 500-5000) completely overshadow the
        "number of bedrooms" feature (range: 1-6).

        **PrismaticAlgorithms** provides production-ready preprocessing functions
        with mathematical guarantees and inverse transform support.
        """,
        interactive_components: [
          "scale_comparison_visualizer"
        ]
      },
      normalization_methods: %{
        title: "Normalization Methods",
        content: """
        ## Core Normalization Techniques

        ### Z-Score Standardization

        Transforms data to zero mean and unit variance:

        ```
        z = (x - μ) / σ

        Where:
        • μ = mean of the feature
        • σ = standard deviation
        • Result: mean(z) = 0, std(z) = 1
        ```

        **When to use**: Normally distributed features, algorithms assuming Gaussian input

        ```elixir
        data = Nx.tensor([10.0, 20.0, 30.0, 40.0, 50.0])
        {:ok, {normalized, stats}} = PrismaticAlgorithms.normalize(data, :zscore)
        # normalized ≈ [-1.41, -0.71, 0.0, 0.71, 1.41]
        # stats contains mean and std for inverse transform
        ```

        ### Min-Max Normalization

        Scales data to a fixed range [0, 1]:

        ```
        x_norm = (x - x_min) / (x_max - x_min)

        Properties:
        • Output range: [0, 1]
        • Preserves relationships between values
        • Sensitive to outliers
        ```

        **When to use**: Bounded features, neural network inputs, image data

        ```elixir
        {:ok, {normalized, stats}} = PrismaticAlgorithms.normalize(data, :minmax)
        # normalized ≈ [0.0, 0.25, 0.5, 0.75, 1.0]
        ```

        ### Choosing Between Methods

        | Criterion | Z-Score | Min-Max |
        |-----------|---------|---------|
        | **Outlier sensitivity** | Moderate | High |
        | **Output range** | Unbounded | [0, 1] |
        | **Preserves zero** | Yes | No |
        | **Distribution assumption** | Gaussian-like | Any bounded |
        | **Best for** | Linear models, SVMs | Neural networks, images |
        """,
        interactive_components: [
          "normalization_comparison_tool",
          "distribution_visualizer"
        ]
      },
      robust_techniques: %{
        title: "Robust Scaling Techniques",
        content: """
        ## Handling Outliers with Robust Scaling

        ### The Outlier Problem

        Standard Z-score uses mean and standard deviation, which are sensitive to outliers:

        ```
        Data: [1, 2, 3, 4, 5, 100]
        Mean = 19.17  ← pulled by outlier
        Std  = 38.6   ← inflated by outlier
        ```

        ### Robust Scaling

        Uses median and MAD (Median Absolute Deviation):

        ```
        x_robust = (x - median) / MAD

        Where:
        • median = middle value (resistant to outliers)
        • MAD = median(|xᵢ - median(x)|) × 1.4826
        • 1.4826 scaling factor for consistency with normal distribution
        ```

        **Properties**:
        - Breakdown point: 50% (tolerates up to 50% outliers)
        - Preserves relationships for central data
        - No distributional assumptions

        ```elixir
        data_with_outliers = Nx.tensor([1.0, 2.0, 3.0, 4.0, 5.0, 100.0])
        {:ok, {robust_scaled, stats}} = PrismaticAlgorithms.normalize(data_with_outliers, :robust)
        # Central values properly scaled, outlier flagged
        ```

        ### When to Use Robust Scaling

        - Financial data (extreme market movements)
        - Sensor data (measurement errors)
        - Web metrics (bot traffic spikes)
        - Medical data (rare conditions creating outliers)

        ### Comparison Exercise

        Apply all three methods to the same dataset with outliers and observe
        how each handles the extreme values differently.
        """,
        interactive_components: [
          "outlier_impact_visualizer",
          "robust_vs_standard_comparator"
        ]
      },
      encoding_strategies: %{
        title: "Encoding Strategies",
        content: """
        ## Transforming Non-Numeric Data

        ### One-Hot Encoding

        Converts categorical variables to binary vectors:

        ```
        Category: [Red, Green, Blue]

        One-Hot:
        Red   → [1, 0, 0]
        Green → [0, 1, 0]
        Blue  → [0, 0, 1]
        ```

        **Properties**:
        - No ordinal assumption
        - Dimension expansion: 1 feature → k features
        - Sparse representation for many categories

        ```elixir
        categories = Nx.tensor([0, 1, 2, 0, 1])
        {:ok, encoded} = PrismaticAlgorithms.Preprocessing.Embed.one_hot(categories)
        # => [[1,0,0], [0,1,0], [0,0,1], [1,0,0], [0,1,0]]
        ```

        ### Positional Encoding

        Encodes sequential position information using sinusoidal functions:

        ```
        PE(pos, 2i) = sin(pos / 10000^(2i/d_model))
        PE(pos, 2i+1) = cos(pos / 10000^(2i/d_model))

        Properties:
        • Continuous representation of position
        • Bounded values in [-1, 1]
        • Captures relative positions through dot products
        ```

        Used extensively in Transformer architectures (GPT, BERT).

        ### Encoding Decision Tree

        | Data Type | Method | Reason |
        |-----------|--------|--------|
        | Nominal (no order) | One-hot | No artificial ordering |
        | Ordinal (ordered) | Integer encoding | Preserves order |
        | Sequential (position) | Positional encoding | Captures sequence structure |
        | High cardinality | Target encoding | Reduces dimensions |
        """,
        interactive_components: [
          "encoding_explorer",
          "positional_encoding_visualizer"
        ]
      },
      pipeline_construction: %{
        title: "Building Preprocessing Pipelines",
        content: """
        ## End-to-End Pipeline Design

        ### Pipeline Architecture

        A well-designed preprocessing pipeline ensures:
        1. **Reproducibility**: Same transforms applied to train and test data
        2. **Invertibility**: Can reverse transforms for interpretation
        3. **Composability**: Steps chain together cleanly

        ```elixir
        # Complete preprocessing pipeline
        defmodule MyPipeline do
          def preprocess(data, config) do
            with {:ok, {normalized, norm_stats}} <-
                   PrismaticAlgorithms.normalize(data, config.norm_method),
                 {:ok, {reduced, pca_model}} <-
                   PrismaticAlgorithms.pca_reduce(normalized, config.n_components) do
              {:ok, %{
                data: reduced,
                transforms: %{normalization: norm_stats, pca: pca_model},
                config: config
              }}
            end
          end
        end
        ```

        ### Key Principles

        - **Fit on training data only**: Statistics computed from training set
        - **Transform both splits**: Apply same parameters to test data
        - **Store parameters**: Save transform stats for production inference
        - **Validate outputs**: Check for NaN, Inf, and expected ranges

        ### Common Pipeline Patterns

        | Pattern | Steps | Use Case |
        |---------|-------|----------|
        | **Standard ML** | Normalize → Reduce → Model | Tabular data |
        | **NLP** | Tokenize → Encode → Embed → Model | Text processing |
        | **Image** | Resize → Normalize → Augment → Model | Computer vision |
        | **Time Series** | Window → Normalize → Feature → Model | Sequential data |
        """,
        interactive_components: [
          "pipeline_builder_tool"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Preprocessing",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: Normalization Comparison

        Apply Z-score, min-max, and robust scaling to a dataset with outliers:
        - Compare output distributions visually
        - Measure sensitivity to extreme values
        - Determine which method best preserves data structure

        ### Exercise 2: Encoding Workshop

        Transform a mixed-type dataset:
        - Apply one-hot encoding to categorical features
        - Apply positional encoding to sequential features
        - Verify dimensionality and encoding correctness

        ### Exercise 3: Pipeline Builder

        Construct a complete preprocessing pipeline:
        - Chain normalization, encoding, and reduction steps
        - Verify invertibility by round-tripping through pipeline
        - Test pipeline on unseen data
        - Measure information loss at each step

        ### Success Criteria

        - Applied 3+ normalization methods correctly
        - Analyzed distributions before and after preprocessing
        - Built a reproducible pipeline with inverse transforms
        - Verified pipeline outputs on held-out data
        """,
        interactive_components: [
          "preprocessing_workspace",
          "pipeline_validator"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "normalization-comparison",
        title: "Normalization Method Comparison",
        description:
          "Apply Z-score, min-max, and robust scaling to data with outliers and compare results",
        type: "interactive",
        estimated_duration: 15,
        success_criteria: %{
          methods_applied: 3,
          distributions_analyzed: true,
          best_method_justified: true
        }
      },
      %{
        id: "encoding-workshop",
        title: "Data Encoding Workshop",
        description: "Transform mixed-type data using one-hot and positional encoding techniques",
        type: "interactive",
        estimated_duration: 15,
        success_criteria: %{
          encodings_applied: 2,
          dimensionality_verified: true,
          round_trip_tested: true
        }
      },
      %{
        id: "pipeline-builder",
        title: "Preprocessing Pipeline Construction",
        description:
          "Build a complete preprocessing pipeline with normalization, encoding, and reduction",
        type: "project",
        estimated_duration: 25,
        success_criteria: %{
          pipeline_constructed: true,
          invertibility_verified: true,
          test_data_processed: true
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      scale_comparison_visualizer: %{
        type: "alpine_component",
        component: "ScaleComparisonVisualizer",
        props: %{
          features: ["square_footage", "bedrooms", "price"],
          show_before_after: true,
          highlight_scale_impact: true
        }
      },
      normalization_comparison_tool: %{
        type: "alpine_component",
        component: "NormalizationComparisonTool",
        props: %{
          methods: ["zscore", "minmax", "robust"],
          data_presets: ["normal", "skewed", "outliers"],
          live_computation: true
        }
      },
      pipeline_builder_tool: %{
        type: "multi_step_component",
        component: "PipelineBuilderTool",
        props: %{
          steps: ["normalize", "encode", "reduce", "validate"],
          progress_tracking: true,
          invertibility_check: true
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "preprocessing_fundamentals",
        title: "Preprocessing Fundamentals Assessment",
        type: "rubric",
        criteria: [
          %{
            aspect: "normalization_understanding",
            weight: 0.3,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "method_selection",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "pipeline_design",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "practical_application",
            weight: 0.2,
            levels: ["novice", "proficient", "expert"]
          }
        ]
      }
    ]
  end
end
