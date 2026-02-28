defmodule PrismaticAcademy.Topics.AdvancedDataAnalysis do
  @moduledoc """
  Advanced Data Analysis & Visualization - Statistical Reasoning with Visual Intelligence

  This topic teaches learners how to extract meaningful insights from complex datasets
  through statistical analysis, pattern recognition, and effective visualization techniques.
  Emphasizes evidence-based reasoning and confidence assessment in data-driven decisions.

  ## Learning Path Integration

  This topic integrates with:
  - **Labs**: Interactive data exploration with Chart.js, statistical modeling experiments
  - **Glossary**: Statistical concepts, visualization principles, data quality metrics
  - **Related Topics**: AI/ML security, distributed systems observability, compliance automation

  ## Interactive Components

  - Real-time data quality dashboard
  - Interactive statistical analysis workbench
  - Visualization pattern library
  - Confidence interval calculator
  """

  use PrismaticAcademy.Topic

  @topic_config %{
    slug: "advanced-data-analysis",
    title: "Advanced Data Analysis & Visualization",
    description:
      "Master statistical analysis and visualization techniques for complex datasets. Learn to extract actionable insights while maintaining appropriate confidence levels and uncertainty quantification.",
    category: :ai,
    difficulty: :intermediate,
    estimated_duration: 60,
    lab_type: "playbook",
    interconnections: %{
      labs: [
        "data-quality-assessment",
        "statistical-modeling-workbench",
        "chart-js-visualization-lab",
        "pattern-recognition-explorer",
        "confidence-interval-calculator",
        "predictive-modeling-sandbox"
      ],
      glossary: [
        "statistical-significance",
        "data-quality-metrics",
        "visualization-principles",
        "confidence-intervals",
        "pattern-recognition",
        "predictive-modeling",
        "data-validation",
        "statistical-inference"
      ],
      related_topics: [
        "ai-ml-security-defense",
        "distributed-systems-observability",
        "compliance-automation-framework"
      ],
      prerequisites: [
        "basic-statistics-fundamentals"
      ]
    },
    content_sections: [
      "data_quality_assessment",
      "statistical_analysis_techniques",
      "visualization_best_practices",
      "pattern_recognition",
      "predictive_modeling_basics",
      "result_interpretation"
    ],
    learning_objectives: [
      "Master systematic data quality assessment techniques",
      "Develop advanced statistical analysis skills",
      "Create effective data visualizations using modern tools",
      "Recognize meaningful patterns in complex datasets",
      "Build reliable predictive models with confidence assessment",
      "Interpret and communicate analytical results effectively"
    ],
    evidence_types: [
      "data_quality_assessment",
      "statistical_analysis",
      "visualization_design",
      "pattern_recognition",
      "predictive_modeling",
      "result_interpretation"
    ],
    success_criteria: %{
      "data_quality_score" => 85.0,
      "statistical_accuracy" => 90.0,
      "visualization_clarity" => 80.0,
      "pattern_recognition_rate" => 75.0,
      "model_confidence" => 85.0,
      "interpretation_quality" => 80.0
    }
  }

  register_topic(@topic_config)

  @impl true
  def get_content do
    %{
      "data_quality_assessment" => %{
        "title" => "Data Quality Assessment Framework",
        "content" => """
        ## The VISUAL Framework: Validate, Inspect, Structure, Understand, Analyze, Link

        Data quality is the foundation of reliable analysis. Poor quality data leads to
        misleading insights and erroneous conclusions. The VISUAL framework provides
        systematic approach to data quality assessment.

        ### Validate: Completeness and Accuracy Assessment

        **Completeness Metrics:**
        - Missing value percentages by column
        - Record completeness scores
        - Temporal coverage gaps
        - Cross-system consistency checks

        **Accuracy Validation:**
        - Range validation (min/max bounds)
        - Format validation (regex patterns)
        - Cross-reference validation
        - Business rule compliance

        ### Inspect: Exploratory Data Analysis

        **Distribution Analysis:**
        - Histogram analysis for numerical data
        - Frequency analysis for categorical data
        - Outlier detection using IQR and Z-scores
        - Skewness and kurtosis assessment

        **Correlation Analysis:**
        - Pearson correlation for linear relationships
        - Spearman correlation for monotonic relationships
        - Mutual information for non-linear dependencies
        - Partial correlation controlling for confounders

        ### Structure: Data Schema and Relationships

        **Schema Validation:**
        - Data type consistency
        - Primary key uniqueness
        - Foreign key integrity
        - Index efficiency analysis

        **Relationship Mapping:**
        - Entity-relationship diagrams
        - Dependency graphs
        - Data lineage tracking
        - Impact analysis pathways
        """,
        "duration_minutes" => 12,
        "key_concepts" => [
          "Data completeness metrics",
          "Accuracy validation techniques",
          "Distribution analysis methods",
          "Correlation assessment",
          "Schema validation",
          "Relationship mapping"
        ]
      },
      "statistical_analysis_techniques" => %{
        "title" => "Advanced Statistical Analysis Methods",
        "content" => """
        ## Beyond Descriptive Statistics: Inferential and Predictive Analysis

        Moving from simple descriptive statistics to advanced inferential and predictive
        techniques requires understanding of probability distributions, hypothesis testing,
        and confidence assessment methodologies.

        ### Hypothesis Testing Framework

        **Test Selection Criteria:**
        - Parametric vs. non-parametric tests
        - Sample size considerations
        - Distribution assumptions
        - Power analysis requirements

        **Common Statistical Tests:**
        - t-tests for mean comparisons
        - Chi-square for categorical associations
        - ANOVA for multiple group comparisons
        - Mann-Whitney U for non-parametric comparisons

        ### Confidence Intervals and Uncertainty Quantification

        **Bootstrap Methods:**
        - Bootstrap sampling procedures
        - Confidence interval estimation
        - Bias correction techniques
        - Jackknife variance estimation

        **Bayesian Approaches:**
        - Prior distribution specification
        - Posterior distribution computation
        - Credible interval interpretation
        - Model comparison via Bayes factors

        ### Regression Analysis Techniques

        **Linear Regression Extensions:**
        - Multiple regression with interaction terms
        - Polynomial regression for non-linear relationships
        - Ridge and Lasso regularization
        - Model diagnostics and validation

        **Logistic Regression for Classification:**
        - Logistic function interpretation
        - Odds ratio calculation
        - Model goodness-of-fit assessment
        - ROC curve analysis
        """,
        "duration_minutes" => 15,
        "key_concepts" => [
          "Hypothesis testing framework",
          "Confidence interval estimation",
          "Bootstrap methods",
          "Bayesian inference",
          "Regression analysis",
          "Model validation"
        ]
      },
      "visualization_best_practices" => %{
        "title" => "Effective Data Visualization Design",
        "content" => """
        ## Principles of Clear Visual Communication

        Effective data visualization transforms complex information into accessible insights.
        Following established design principles ensures visualizations enhance rather than
        obscure understanding of the underlying data patterns.

        ### Chart Type Selection Matrix

        **Comparison Visualizations:**
        - Bar charts for categorical comparisons
        - Box plots for distribution comparisons
        - Slope graphs for change over groups
        - Dot plots for precise value comparison

        **Relationship Visualizations:**
        - Scatter plots for correlation analysis
        - Bubble charts for three-dimensional relationships
        - Heat maps for correlation matrices
        - Network diagrams for complex relationships

        **Time Series Visualizations:**
        - Line charts for temporal trends
        - Area charts for cumulative values
        - Stream graphs for changing compositions
        - Horizon charts for dense time series

        ### Color Theory and Accessibility

        **Color Palette Guidelines:**
        - Sequential palettes for ordered data
        - Diverging palettes for data with meaningful center
        - Categorical palettes for distinct groups
        - Colorblind-safe palette validation

        **Accessibility Standards:**
        - WCAG 2.1 contrast ratio compliance
        - Pattern/texture alternatives to color
        - Screen reader compatibility
        - Keyboard navigation support

        ### Interactive Visualization Features

        **User Interface Components:**
        - Filtering controls for data subsets
        - Zoom and pan for detailed exploration
        - Tooltip information for context
        - Animation for temporal changes

        **Performance Optimization:**
        - Data aggregation for large datasets
        - Progressive rendering techniques
        - Efficient SVG/Canvas usage
        - Client-side vs. server-side processing
        """,
        "duration_minutes" => 18,
        "key_concepts" => [
          "Chart type selection criteria",
          "Color theory principles",
          "Accessibility standards",
          "Interactive design patterns",
          "Performance optimization",
          "User experience design"
        ]
      },
      "pattern_recognition" => %{
        "title" => "Pattern Recognition in Complex Data",
        "content" => """
        ## Systematic Pattern Discovery Methods

        Pattern recognition in data analysis involves identifying meaningful structures,
        trends, and anomalies that may not be immediately apparent through simple
        statistical summaries or basic visualizations.

        ### Clustering Analysis Techniques

        **Distance-Based Clustering:**
        - K-means clustering for spherical clusters
        - Hierarchical clustering for nested structures
        - DBSCAN for density-based clusters
        - Gaussian mixture models for probabilistic assignment

        **Cluster Validation:**
        - Silhouette analysis for cluster quality
        - Elbow method for optimal k selection
        - Gap statistic for cluster number validation
        - Stability analysis across subsamples

        ### Anomaly Detection Methods

        **Statistical Approaches:**
        - Z-score based outlier detection
        - Modified Z-score for robust estimation
        - Isolation Forest for high-dimensional data
        - Local Outlier Factor for density-based detection

        **Machine Learning Approaches:**
        - One-class SVM for novelty detection
        - Autoencoder reconstruction error
        - Ensemble methods for robust detection
        - Time series anomaly detection

        ### Temporal Pattern Analysis

        **Trend Analysis:**
        - Linear and non-linear trend fitting
        - Seasonal decomposition techniques
        - Changepoint detection methods
        - Regime switching models

        **Frequency Domain Analysis:**
        - Fourier transform for periodic patterns
        - Wavelet analysis for time-frequency patterns
        - Spectral density estimation
        - Cross-spectral analysis for relationships
        """,
        "duration_minutes" => 10,
        "key_concepts" => [
          "Clustering validation methods",
          "Anomaly detection techniques",
          "Temporal pattern analysis",
          "Frequency domain methods",
          "Pattern significance testing",
          "Robust pattern identification"
        ]
      },
      "predictive_modeling_basics" => %{
        "title" => "Introduction to Predictive Modeling",
        "content" => """
        ## Building Reliable Predictive Models

        Predictive modeling extends descriptive analysis to forecast future outcomes
        based on historical patterns. Success depends on proper model selection,
        validation procedures, and uncertainty quantification.

        ### Model Selection Framework

        **Algorithm Categories:**
        - Linear models for interpretable predictions
        - Tree-based models for non-linear patterns
        - Ensemble methods for robust performance
        - Neural networks for complex relationships

        **Selection Criteria:**
        - Prediction accuracy requirements
        - Interpretability needs
        - Training data volume
        - Computational resource constraints

        ### Cross-Validation Strategies

        **Validation Approaches:**
        - K-fold cross-validation for standard cases
        - Time series cross-validation for temporal data
        - Stratified cross-validation for imbalanced classes
        - Leave-one-out for small datasets

        **Performance Metrics:**
        - Mean squared error for regression
        - Classification accuracy and F1-score
        - Area under ROC curve
        - Calibration assessment for probabilities

        ### Model Uncertainty and Confidence

        **Prediction Intervals:**
        - Parametric interval estimation
        - Bootstrap prediction intervals
        - Quantile regression for conditional intervals
        - Conformal prediction for distribution-free intervals

        **Model Reliability Assessment:**
        - Learning curves for sample size adequacy
        - Validation curves for hyperparameter sensitivity
        - Residual analysis for assumption validation
        - Feature importance stability analysis
        """,
        "duration_minutes" => 12,
        "key_concepts" => [
          "Model selection criteria",
          "Cross-validation strategies",
          "Performance metrics",
          "Prediction intervals",
          "Model reliability",
          "Uncertainty quantification"
        ]
      },
      "result_interpretation" => %{
        "title" => "Communicating Analytical Results",
        "content" => """
        ## Translating Analysis into Actionable Insights

        The final step in data analysis involves translating technical findings into
        clear, actionable insights that stakeholders can understand and act upon.
        This requires careful attention to uncertainty communication and practical significance.

        ### Statistical Significance vs. Practical Significance

        **P-Value Interpretation:**
        - P-values indicate evidence strength, not effect size
        - Multiple comparisons adjustment requirements
        - Publication bias and p-hacking awareness
        - Confidence intervals provide additional context

        **Effect Size Assessment:**
        - Cohen's d for standardized mean differences
        - Correlation coefficients for relationship strength
        - Odds ratios for categorical outcomes
        - Practical significance thresholds by domain

        ### Uncertainty Communication

        **Confidence Level Reporting:**
        - Clear confidence interval interpretation
        - Margin of error explanations
        - Probability statement accuracy
        - Visual uncertainty representation

        **Limitations and Assumptions:**
        - Model assumption violations
        - Data quality limitations
        - Generalization constraints
        - Causal inference boundaries

        ### Executive Summary Construction

        **Key Message Hierarchy:**
        - Primary findings in executive summary
        - Supporting evidence in methodology section
        - Technical details in appendices
        - Visual summary dashboards

        **Recommendation Framework:**
        - Specific, measurable action items
        - Risk assessment for each recommendation
        - Implementation timeline considerations
        - Success metrics definition
        """,
        "duration_minutes" => 8,
        "key_concepts" => [
          "Statistical vs. practical significance",
          "Effect size interpretation",
          "Uncertainty communication",
          "Limitation acknowledgment",
          "Executive reporting",
          "Actionable recommendations"
        ]
      }
    }
  end

  @impl true
  def get_exercises do
    [
      %{
        "id" => "data_quality_audit",
        "title" => "Comprehensive Data Quality Audit",
        "description" =>
          "Perform systematic data quality assessment on provided dataset using VISUAL framework",
        "type" => "hands_on",
        "estimated_duration" => 15,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Apply VISUAL framework systematically",
          "Calculate data quality metrics",
          "Identify data quality issues",
          "Recommend remediation strategies"
        ],
        "setup" => %{
          "dataset" => "customer_transaction_data.csv",
          "tools" => ["pandas", "numpy", "matplotlib"],
          "environment" => "jupyter_notebook"
        },
        "tasks" => [
          "Calculate completeness percentages for each column",
          "Identify outliers using IQR method",
          "Assess data type consistency",
          "Generate data quality report"
        ],
        "success_criteria" => %{
          "completeness_accuracy" => 95.0,
          "outlier_detection_rate" => 85.0,
          "report_quality" => 80.0
        }
      },
      %{
        "id" => "statistical_hypothesis_testing",
        "title" => "Advanced Hypothesis Testing Workflow",
        "description" =>
          "Design and execute appropriate statistical tests for business questions",
        "type" => "analytical",
        "estimated_duration" => 20,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Select appropriate statistical tests",
          "Interpret p-values correctly",
          "Calculate confidence intervals",
          "Assess practical significance"
        ],
        "setup" => %{
          "scenarios" => [
            "A/B test result analysis",
            "Customer satisfaction comparison",
            "Product performance evaluation"
          ],
          "tools" => ["scipy", "statsmodels", "seaborn"],
          "datasets" => ["ab_test_results.csv", "satisfaction_survey.csv", "product_metrics.csv"]
        },
        "tasks" => [
          "Formulate null and alternative hypotheses",
          "Check test assumptions",
          "Execute appropriate statistical tests",
          "Interpret results with confidence intervals"
        ],
        "success_criteria" => %{
          "test_selection_accuracy" => 90.0,
          "assumption_validation" => 85.0,
          "interpretation_quality" => 80.0
        }
      },
      %{
        "id" => "visualization_design_challenge",
        "title" => "Effective Visualization Design Challenge",
        "description" => "Create compelling visualizations following design best practices",
        "type" => "design",
        "estimated_duration" => 25,
        "difficulty" => :intermediate,
        "learning_objectives" => [
          "Apply visualization design principles",
          "Choose appropriate chart types",
          "Implement accessibility standards",
          "Create interactive features"
        ],
        "setup" => %{
          "datasets" => ["sales_performance.csv", "user_behavior.csv", "financial_metrics.csv"],
          "tools" => ["plotly", "altair", "d3.js"],
          "requirements" => [
            "Color-blind friendly palettes",
            "Interactive filtering",
            "Mobile responsive design"
          ]
        },
        "tasks" => [
          "Create comparison visualizations for sales data",
          "Design time series dashboards for user behavior",
          "Build interactive financial performance dashboard",
          "Implement accessibility compliance"
        ],
        "success_criteria" => %{
          "design_quality" => 85.0,
          "accessibility_compliance" => 95.0,
          "interactivity_functionality" => 80.0
        }
      },
      %{
        "id" => "predictive_model_development",
        "title" => "End-to-End Predictive Model Development",
        "description" => "Build, validate, and interpret a complete predictive model",
        "type" => "modeling",
        "estimated_duration" => 30,
        "difficulty" => :advanced,
        "learning_objectives" => [
          "Implement complete modeling pipeline",
          "Apply proper cross-validation",
          "Quantify model uncertainty",
          "Communicate results effectively"
        ],
        "setup" => %{
          "problem_type" => "customer_churn_prediction",
          "dataset" => "customer_data.csv",
          "tools" => ["scikit-learn", "xgboost", "matplotlib"],
          "evaluation_metrics" => ["accuracy", "precision", "recall", "f1_score", "auc"]
        },
        "tasks" => [
          "Perform feature engineering and selection",
          "Implement cross-validation strategy",
          "Train multiple model types",
          "Generate prediction intervals",
          "Create model interpretation report"
        ],
        "success_criteria" => %{
          "model_performance" => 85.0,
          "validation_methodology" => 90.0,
          "uncertainty_quantification" => 80.0,
          "interpretation_quality" => 85.0
        }
      }
    ]
  end

  @impl true
  def get_interactive_components do
    %{
      "data_quality_dashboard" => %{
        "type" => "live_view_component",
        "component" => "DataQualityDashboard",
        "description" => "Real-time data quality metrics with visual indicators",
        "features" => [
          "Completeness percentage bars",
          "Outlier detection scatter plots",
          "Data type consistency indicators",
          "Quality score trending"
        ],
        "integration" => %{
          "pubsub_topic" => "data_analysis:quality_metrics",
          "update_frequency" => "real_time",
          "persistence" => "session_state"
        }
      },
      "statistical_workbench" => %{
        "type" => "alpine_js_component",
        "component" => "StatisticalWorkbench",
        "description" => "Interactive statistical analysis toolkit",
        "features" => [
          "Hypothesis test selector",
          "P-value calculator",
          "Confidence interval estimator",
          "Effect size calculator"
        ],
        "integration" => %{
          "chart_js" => true,
          "data_binding" => "reactive",
          "export_formats" => ["pdf", "png", "csv"]
        }
      },
      "visualization_builder" => %{
        "type" => "alpine_js_component",
        "component" => "VisualizationBuilder",
        "description" => "Drag-and-drop visualization creator",
        "features" => [
          "Chart type selection palette",
          "Color scheme picker",
          "Accessibility validator",
          "Interactive preview"
        ],
        "integration" => %{
          "plotly_js" => true,
          "accessibility_checker" => true,
          "template_library" => "built_in"
        }
      },
      "pattern_recognition_explorer" => %{
        "type" => "hybrid_component",
        "component" => "PatternRecognitionExplorer",
        "description" => "Interactive pattern discovery interface",
        "features" => [
          "Clustering algorithm selector",
          "Anomaly detection tuning",
          "Pattern visualization",
          "Significance testing"
        ],
        "integration" => %{
          "backend_api" => "/api/v1/academy/pattern_analysis",
          "real_time_updates" => true,
          "result_caching" => "session_scoped"
        }
      }
    }
  end

  @impl true
  def get_assessments do
    [
      %{
        "id" => "visual_framework_mastery",
        "title" => "VISUAL Framework Mastery Assessment",
        "description" => "Comprehensive evaluation of data quality assessment skills",
        "type" => "practical_exam",
        "duration_minutes" => 45,
        "weight" => 25.0,
        "sections" => [
          %{
            "title" => "Data Validation Techniques",
            "questions" => 8,
            "points" => 40,
            "format" => "hands_on_analysis"
          },
          %{
            "title" => "Quality Metrics Calculation",
            "questions" => 6,
            "points" => 30,
            "format" => "formula_application"
          },
          %{
            "title" => "Remediation Strategy Design",
            "questions" => 4,
            "points" => 30,
            "format" => "case_study"
          }
        ],
        "passing_score" => 75.0
      },
      %{
        "id" => "statistical_analysis_competency",
        "title" => "Advanced Statistical Analysis Competency",
        "description" => "Assessment of statistical test selection and interpretation",
        "type" => "scenario_based",
        "duration_minutes" => 40,
        "weight" => 30.0,
        "sections" => [
          %{
            "title" => "Test Selection Rationale",
            "questions" => 6,
            "points" => 35,
            "format" => "multiple_choice_justified"
          },
          %{
            "title" => "Result Interpretation",
            "questions" => 8,
            "points" => 40,
            "format" => "numerical_analysis"
          },
          %{
            "title" => "Confidence Assessment",
            "questions" => 4,
            "points" => 25,
            "format" => "interval_estimation"
          }
        ],
        "passing_score" => 80.0
      },
      %{
        "id" => "visualization_design_portfolio",
        "title" => "Visualization Design Portfolio Review",
        "description" => "Portfolio-based assessment of visualization design skills",
        "type" => "portfolio_submission",
        "duration_minutes" => 60,
        "weight" => 25.0,
        "requirements" => [
          "Three different chart types demonstrated",
          "Accessibility compliance verification",
          "Interactive feature implementation",
          "Design rationale documentation"
        ],
        "rubric" => %{
          "visual_clarity" => 25,
          "technical_execution" => 25,
          "accessibility_compliance" => 25,
          "design_justification" => 25
        },
        "passing_score" => 75.0
      },
      %{
        "id" => "integrated_analysis_project",
        "title" => "Integrated Data Analysis Project",
        "description" => "Capstone project demonstrating end-to-end analysis skills",
        "type" => "capstone_project",
        "duration_minutes" => 90,
        "weight" => 20.0,
        "deliverables" => [
          "Data quality assessment report",
          "Statistical analysis notebook",
          "Interactive visualization dashboard",
          "Executive summary presentation"
        ],
        "evaluation_criteria" => %{
          "methodology_rigor" => 30,
          "technical_accuracy" => 25,
          "visualization_quality" => 20,
          "communication_effectiveness" => 25
        },
        "passing_score" => 80.0
      }
    ]
  end
end
