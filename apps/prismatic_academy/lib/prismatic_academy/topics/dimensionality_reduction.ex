defmodule PrismaticAcademy.Topics.DimensionalityReduction do
  @moduledoc """
  Dimensionality Reduction - SVD & PCA for Feature Engineering

  This topic teaches Singular Value Decomposition and Principal Component
  Analysis with mathematical rigor and practical application using
  PrismaticAlgorithms' production-ready implementations.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: PCA on images, SVD for recommendation systems
  - **Glossary**: SVD, PCA, eigenvalues, singular values, variance explained
  - **Related Topics**: Data preprocessing, matrix operations, drift detection
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "dimensionality-reduction",
    title: "Dimensionality Reduction with SVD & PCA",
    description:
      "Master SVD and PCA for dimensionality reduction. Learn to compress data while preserving essential information, select optimal component counts, and reconstruct data with controlled information loss.",
    category: :engineering,
    difficulty: :intermediate,
    estimated_duration: 75,
    lab_type: "notebook",
    interconnections: %{
      labs: [
        "pca-image-compression",
        "svd-recommendation-engine",
        "variance-threshold-experiment",
        "reconstruction-error-lab"
      ],
      glossary: [
        "singular-value-decomposition",
        "principal-component-analysis",
        "eigenvalue",
        "singular-value",
        "explained-variance",
        "scree-plot"
      ],
      related_topics: [
        "data-preprocessing",
        "sensitivity-analysis",
        "distribution-drift-detection"
      ],
      prerequisites: [
        "data-preprocessing"
      ]
    },
    content_sections: [
      "svd_foundations",
      "pca_theory",
      "component_selection",
      "reconstruction_quality",
      "advanced_applications",
      "practical_exercises"
    ],
    learning_objectives: [
      "Understand SVD as a fundamental matrix factorization",
      "Apply PCA for dimensionality reduction with variance tracking",
      "Select optimal number of components using explained variance",
      "Analyze reconstruction error and information loss",
      "Apply reduction techniques to real-world datasets"
    ],
    evidence_types: [
      "svd_decomposition",
      "variance_analysis",
      "component_selection",
      "reconstruction_evaluation"
    ],
    success_criteria: %{
      svd_computed: true,
      pca_applied: true,
      variance_threshold_selected: true,
      reconstruction_quality_measured: true
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      svd_foundations: %{
        title: "Singular Value Decomposition Foundations",
        content: """
        ## The Most Important Matrix Factorization

        SVD decomposes any matrix A into three components:

        ```
        A = U Σ V^T

        Where:
        • A ∈ ℝᵐˣⁿ: original data matrix (m samples, n features)
        • U ∈ ℝᵐˣᵐ: left singular vectors (sample space basis)
        • Σ ∈ ℝᵐˣⁿ: diagonal of singular values σ₁ ≥ σ₂ ≥ ... ≥ 0
        • V ∈ ℝⁿˣⁿ: right singular vectors (feature space basis)
        ```

        ### Geometric Interpretation

        SVD reveals the fundamental geometry of a linear transformation:
        1. **Rotate** input space (V^T)
        2. **Scale** along principal axes (Σ)
        3. **Rotate** to output space (U)

        ### Existence and Uniqueness

        - **Every matrix has an SVD** (existence theorem)
        - Singular values are unique and non-negative
        - Singular vectors unique up to sign changes

        ```elixir
        matrix = Nx.tensor([[3.0, 2.0], [2.0, 3.0], [1.0, 1.0]])
        {:ok, {u, s, vt}} = PrismaticAlgorithms.Core.Matrix.svd(matrix)
        # s contains singular values in descending order
        ```

        ### Why SVD Matters

        | Application | How SVD Helps |
        |-------------|---------------|
        | **Data compression** | Keep top-k singular values |
        | **Noise reduction** | Small singular values ≈ noise |
        | **Rank determination** | Count significant singular values |
        | **Pseudoinverse** | Invert non-square matrices |
        | **Recommendations** | Latent factor models |
        """,
        interactive_components: [
          "svd_decomposition_visualizer"
        ]
      },
      pca_theory: %{
        title: "Principal Component Analysis Theory",
        content: """
        ## PCA: Finding Maximum Variance Directions

        PCA finds orthogonal directions that maximize data variance:

        ```
        maximize  w^T C w
        subject to  ‖w‖ = 1

        Where:
        • C = (1/n) X^T X is the covariance matrix
        • w is the principal direction (eigenvector of C)
        • w^T C w is the variance along direction w
        ```

        ### PCA via SVD (Numerically Superior)

        Instead of computing the covariance matrix (numerically unstable for
        large dimensions), PCA uses SVD directly:

        ```
        X_centered = X - mean(X)
        X_centered = U Σ V^T

        Principal components: columns of V
        Explained variance: σᵢ² / Σⱼ σⱼ²
        Transformed data: X_centered × V_k  (first k columns of V)
        ```

        ### Key Properties

        - Components are **orthogonal** (uncorrelated)
        - First component captures **maximum variance**
        - Each subsequent component captures decreasing variance
        - **Total variance preserved**: sum of all eigenvalues

        ```elixir
        data = Nx.tensor([[1.0, 2.0, 3.0], [4.0, 5.0, 6.0], [7.0, 8.0, 9.0]])
        {:ok, {pca_model, transformed}} = PrismaticAlgorithms.Reduction.PCA.fit(data, 2)
        # transformed has shape {3, 2} - reduced from 3 to 2 dimensions
        ```

        ### PCA vs SVD

        | Aspect | SVD | PCA |
        |--------|-----|-----|
        | **Input** | Any matrix | Data matrix (centered) |
        | **Output** | U, Σ, V^T | Components, variance |
        | **Purpose** | General factorization | Variance maximization |
        | **Centering** | Not required | Required |
        """,
        interactive_components: [
          "pca_variance_explorer",
          "component_projection_tool"
        ]
      },
      component_selection: %{
        title: "Optimal Component Selection",
        content: """
        ## How Many Components to Keep?

        ### Explained Variance Ratio

        ```
        EVR(k) = Σᵢ₌₁ᵏ σᵢ² / Σᵢ₌₁ⁿ σᵢ²

        Common thresholds:
        • 95% variance retained (scientific default)
        • 99% for high-fidelity applications
        • 80% for aggressive compression
        ```

        ### Selection Methods

        **1. Variance Threshold**
        Keep enough components to explain desired variance percentage.

        **2. Kaiser Criterion**
        Keep components with eigenvalues > 1 (more than average).

        **3. Scree Plot**
        Visual inspection for the "elbow" point where eigenvalues level off.

        **4. Cross-Validation**
        Select components that minimize reconstruction error on held-out data.

        ### Practical Guidance

        | Data Size | Recommended Approach |
        |-----------|---------------------|
        | Small (n < 100) | Cross-validation |
        | Medium (100-1000) | Scree plot + 95% threshold |
        | Large (n > 1000) | Variance threshold (95-99%) |

        ### Information Loss Analysis

        ```
        Reconstruction error: ‖X - X_reconstructed‖_F²
        Relative error: ‖X - X_k‖_F² / ‖X‖_F² = Σᵢ₌ₖ₊₁ⁿ σᵢ² / Σᵢ₌₁ⁿ σᵢ²
        ```

        This is the **Eckart-Young-Mirsky theorem**: truncated SVD gives the
        best rank-k approximation in Frobenius norm.
        """,
        interactive_components: [
          "scree_plot_analyzer",
          "variance_threshold_selector"
        ]
      },
      reconstruction_quality: %{
        title: "Reconstruction and Quality Assessment",
        content: """
        ## Measuring Information Preservation

        ### Reconstruction Process

        ```
        Original: X ∈ ℝᵐˣⁿ
        Reduced: Z = X × V_k ∈ ℝᵐˣᵏ  (k < n)
        Reconstructed: X̂ = Z × V_k^T ∈ ℝᵐˣⁿ

        Error: E = X - X̂
        ```

        ### Quality Metrics

        | Metric | Formula | Range | Interpretation |
        |--------|---------|-------|----------------|
        | **Frobenius Error** | ‖X - X̂‖_F | [0, ∞) | Lower = better |
        | **Relative Error** | ‖E‖_F / ‖X‖_F | [0, 1] | Fraction of information lost |
        | **R² Score** | 1 - ‖E‖² / ‖X - X̄‖² | [0, 1] | 1 = perfect reconstruction |

        ### Diminishing Returns

        Adding components provides decreasing benefit. The first few components
        often capture the majority of useful signal, while later components
        capture noise.

        ### Practical Application

        ```elixir
        # Reconstruct and measure quality
        {:ok, {pca_model, reduced}} = PrismaticAlgorithms.Reduction.PCA.fit(data, k)
        {:ok, reconstructed} = PrismaticAlgorithms.Reduction.PCA.inverse_transform(pca_model, reduced)
        {:ok, error} = PrismaticAlgorithms.Core.Matrix.frobenius_norm(Nx.subtract(data, reconstructed))
        ```
        """,
        interactive_components: [
          "reconstruction_quality_dashboard"
        ]
      },
      advanced_applications: %{
        title: "Advanced Applications",
        content: """
        ## Real-World Dimensionality Reduction

        ### Image Compression

        Images as matrices: each row is a pixel, columns are color channels.
        SVD compression keeps top-k singular values, achieving significant
        compression with minimal visual degradation.

        ### Recommendation Systems

        User-item interaction matrix factored via SVD reveals latent factors:
        - User preferences (rows of U)
        - Item characteristics (columns of V)
        - Factor importance (singular values Σ)

        ### Anomaly Detection

        Points far from the principal subspace may be anomalies:
        ```
        Anomaly score = ‖x - x_reconstructed‖₂
        High score → point doesn't fit learned patterns → potential anomaly
        ```

        ### Noise Reduction

        Signal lives in top-k components, noise in the remaining:
        ```
        X_denoised = U_k Σ_k V_k^T
        ```

        ### Feature Engineering

        PCA components as new features:
        - Remove multicollinearity
        - Reduce overfitting risk
        - Speed up downstream models
        """,
        interactive_components: [
          "application_showcase"
        ]
      },
      practical_exercises: %{
        title: "Hands-On Reduction",
        content: """
        ## Applied Learning Exercises

        ### Exercise 1: SVD Decomposition

        Decompose a matrix and verify the reconstruction:
        - Compute full SVD
        - Verify A ≈ UΣV^T within numerical precision
        - Examine singular value distribution

        ### Exercise 2: PCA Component Selection

        Apply PCA to a multi-feature dataset:
        - Plot explained variance ratio (scree plot)
        - Select components using 95% threshold
        - Compare with Kaiser criterion results

        ### Exercise 3: Reconstruction Quality

        Measure information loss at different compression levels:
        - Reconstruct with k = 1, 5, 10, 20 components
        - Plot error vs number of components
        - Identify the optimal compression ratio

        ### Exercise 4: Real-World Application

        Apply dimensionality reduction to a practical problem:
        - Preprocess data (normalization)
        - Apply PCA reduction
        - Train a model on reduced features
        - Compare performance with full features
        """,
        interactive_components: [
          "reduction_workspace",
          "reconstruction_validator"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        id: "svd-decomposition",
        title: "SVD Decomposition and Verification",
        description: "Compute SVD and verify the reconstruction A ≈ UΣV^T",
        type: "interactive",
        estimated_duration: 15,
        success_criteria: %{
          svd_computed: true,
          reconstruction_verified: true,
          singular_values_analyzed: true
        }
      },
      %{
        id: "component-selection",
        title: "PCA Component Selection Challenge",
        description: "Select optimal number of PCA components using multiple criteria",
        type: "interactive",
        estimated_duration: 20,
        success_criteria: %{
          variance_threshold_applied: true,
          kaiser_criterion_checked: true,
          scree_plot_analyzed: true
        }
      },
      %{
        id: "reconstruction-quality",
        title: "Reconstruction Quality Analysis",
        description: "Measure and compare reconstruction error at different compression levels",
        type: "project",
        estimated_duration: 25,
        success_criteria: %{
          error_measured: true,
          optimal_k_identified: true,
          trade_off_documented: true
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      svd_decomposition_visualizer: %{
        type: "alpine_component",
        component: "SVDDecompositionVisualizer",
        props: %{
          show_u_s_vt: true,
          animation: true,
          reconstruction_slider: true
        }
      },
      scree_plot_analyzer: %{
        type: "alpine_component",
        component: "ScreePlotAnalyzer",
        props: %{
          data_presets: ["high_rank", "low_rank", "noisy"],
          threshold_lines: [0.80, 0.95, 0.99],
          interactive_selection: true
        }
      },
      reconstruction_quality_dashboard: %{
        type: "liveview_component",
        component: "ReconstructionQualityDashboard",
        props: %{
          component_range: [1, 50],
          error_metrics: ["frobenius", "relative", "r_squared"],
          live_computation: true
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        id: "reduction_mastery",
        title: "Dimensionality Reduction Mastery",
        type: "rubric",
        criteria: [
          %{
            aspect: "svd_understanding",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{aspect: "pca_application", weight: 0.25, levels: ["novice", "proficient", "expert"]},
          %{
            aspect: "component_selection",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          },
          %{
            aspect: "practical_application",
            weight: 0.25,
            levels: ["novice", "proficient", "expert"]
          }
        ]
      }
    ]
  end
end
