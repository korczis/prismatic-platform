defmodule PrismaticBifurcation.Types do
  @moduledoc """
  Bifurcation type definitions and classification system.

  This module provides explicit support for different types of bifurcations
  with clear mathematical definitions, detection criteria, and extensible
  architecture for adding new bifurcation types.

  ## Supported Bifurcation Types

  ### Codimension-1 Bifurcations
  - **Saddle-Node**: Collision of stable and unstable fixed points
  - **Pitchfork**: Symmetry-breaking bifurcation (super/subcritical)
  - **Hopf**: Birth of limit cycles from fixed points

  ### Codimension-2 Bifurcations
  - **Bogdanov-Takens**: Codimension-2 with zero eigenvalue
  - **Cusp**: Higher-order saddle-node
  - **Double Hopf**: Two pairs of eigenvalues cross imaginary axis

  ### Crisis Bifurcations
  - **Boundary Crisis**: Attractor collides with basin boundary
  - **Interior Crisis**: Sudden expansion of chaotic attractor

  ## Usage

      # Check if a bifurcation type is supported
      PrismaticBifurcation.Types.supported?(:hopf)  # => true

      # Get mathematical properties
      properties = PrismaticBifurcation.Types.properties(:saddle_node)

      # Classify a detection result
      type = PrismaticBifurcation.Types.classify(eigenvalues, parameters)

  """

  @typedoc "Complex number representation"
  @type complex :: Complex.t() | {float(), float()} | float()

  @typedoc "Bifurcation classification"
  @type bifurcation_type ::
    :saddle_node | :pitchfork | :hopf | :period_doubling |
    :bogdanov_takens | :cusp | :double_hopf |
    :boundary_crisis | :interior_crisis |
    :none | :unknown

  @typedoc "Mathematical properties of a bifurcation"
  @type properties :: %{
    codimension: pos_integer(),
    normal_form: String.t(),
    characteristic_eigenvalues: [String.t()],
    symmetry_requirements: [String.t()],
    typical_scenarios: [String.t()],
    detection_criteria: [String.t()],
    references: [String.t()]
  }

  @typedoc "Classification context"
  @type classification_context :: %{
    eigenvalues: [complex()],
    parameters: map(),
    trajectory_data: list() | nil,
    system_dimension: pos_integer(),
    metadata: map()
  }

  # Complete bifurcation type registry with mathematical properties
  @bifurcation_registry %{
    saddle_node: %{
      codimension: 1,
      normal_form: "ẋ = μ + x²",
      characteristic_eigenvalues: ["λ = 0 (simple)"],
      symmetry_requirements: ["None"],
      typical_scenarios: [
        "Fixed point creation/annihilation",
        "Hysteresis onset",
        "System threshold behavior"
      ],
      detection_criteria: [
        "Single zero eigenvalue",
        "Non-degenerate equilibrium",
        "Parameter crossing critical value"
      ],
      references: [
        "Kuznetsov (2004) - Elements of Applied Bifurcation Theory",
        "Strogatz (2014) - Nonlinear Dynamics and Chaos"
      ]
    },

    pitchfork: %{
      codimension: 1,
      normal_form: "ẋ = μx ± x³",
      characteristic_eigenvalues: ["λ = 0 (simple)"],
      symmetry_requirements: ["Z₂ symmetry: f(-x) = -f(x)"],
      typical_scenarios: [
        "Spontaneous symmetry breaking",
        "Supercritical: stable branches emerge",
        "Subcritical: unstable branches emerge"
      ],
      detection_criteria: [
        "Single zero eigenvalue",
        "Z₂ symmetry preservation",
        "Cubic nonlinearity dominance"
      ],
      references: [
        "Guckenheimer & Holmes (1983) - Nonlinear Oscillations",
        "Wiggins (1990) - Introduction to Applied Nonlinear Dynamical Systems"
      ]
    },

    hopf: %{
      codimension: 1,
      normal_form: "ż = (μ + iω)z + |z|²z (complex form)",
      characteristic_eigenvalues: ["λ = ±iω (pure imaginary pair)"],
      symmetry_requirements: ["None (generic case)"],
      typical_scenarios: [
        "Onset of oscillations",
        "Supercritical: stable limit cycles",
        "Subcritical: unstable limit cycles"
      ],
      detection_criteria: [
        "Pair of purely imaginary eigenvalues",
        "Non-zero imaginary part",
        "Real parts crossing zero transversely"
      ],
      references: [
        "Marsden & McCracken (1976) - The Hopf Bifurcation and Its Applications",
        "Hassard et al. (1981) - Theory and Applications of Hopf Bifurcation"
      ]
    },

    period_doubling: %{
      codimension: 1,
      normal_form: "xₙ₊₁ = f(μ, xₙ) (discrete map)",
      characteristic_eigenvalues: ["λ = -1"],
      symmetry_requirements: ["None"],
      typical_scenarios: [
        "Route to chaos",
        "Period-2 limit cycles from period-1",
        "Feigenbaum cascade"
      ],
      detection_criteria: [
        "Eigenvalue crosses -1",
        "Period doubling in Poincaré map",
        "Subharmonic resonance"
      ],
      references: [
        "Feigenbaum (1978) - Quantitative universality",
        "May (1976) - Simple mathematical models"
      ]
    },

    bogdanov_takens: %{
      codimension: 2,
      normal_form: "ẋ = y, ẏ = μ₁ + μ₂x + x² ± xy",
      characteristic_eigenvalues: ["λ₁ = λ₂ = 0 (double zero)"],
      symmetry_requirements: ["None"],
      typical_scenarios: [
        "Codimension-2 organizing center",
        "Multiple bifurcation curves intersection",
        "Homoclinic bifurcation nearby"
      ],
      detection_criteria: [
        "Two zero eigenvalues",
        "Jordan block structure",
        "Generic unfolding conditions"
      ],
      references: [
        "Bogdanov (1975) - Versal deformations",
        "Takens (1974) - Singularities of vector fields"
      ]
    },

    cusp: %{
      codimension: 2,
      normal_form: "ẋ = μ₁ + μ₂x + x³",
      characteristic_eigenvalues: ["λ = 0 (higher-order degeneracy)"],
      symmetry_requirements: ["None"],
      typical_scenarios: [
        "Higher-order saddle-node",
        "Catastrophe theory applications",
        "Multi-stability transitions"
      ],
      detection_criteria: [
        "Zero eigenvalue with degeneracy",
        "Cubic normal form dominance",
        "Two-parameter unfolding"
      ],
      references: [
        "Thom (1975) - Structural Stability and Morphogenesis",
        "Arnold (1984) - Catastrophe Theory"
      ]
    },

    double_hopf: %{
      codimension: 2,
      normal_form: "ż₁ = (μ₁ + iω₁)z₁ + ..., ż₂ = (μ₂ + iω₂)z₂ + ...",
      characteristic_eigenvalues: ["λ₁ = ±iω₁, λ₂ = ±iω₂"],
      symmetry_requirements: ["None (generic case)"],
      typical_scenarios: [
        "Two frequencies competition",
        "Quasiperiodic motion",
        "Mode-locking phenomena"
      ],
      detection_criteria: [
        "Two pairs of imaginary eigenvalues",
        "Non-resonance conditions",
        "Simultaneous criticality"
      ],
      references: [
        "Guckenheimer & Holmes (1983) - Section 7.3",
        "Kuznetsov (2004) - Chapter 8"
      ]
    },

    boundary_crisis: %{
      codimension: 1,
      normal_form: "Crisis condition: attractor touches basin boundary",
      characteristic_eigenvalues: ["Varies (attractor-dependent)"],
      symmetry_requirements: ["Depends on system"],
      typical_scenarios: [
        "Sudden attractor destruction",
        "Chaotic transients",
        "Basin boundary collision"
      ],
      detection_criteria: [
        "Attractor size divergence",
        "Escape time distribution",
        "Basin boundary approach"
      ],
      references: [
        "Grebogi et al. (1983) - Crises in chaotic systems",
        "Ott (2002) - Chaos in Dynamical Systems"
      ]
    },

    interior_crisis: %{
      codimension: 1,
      normal_form: "Crisis condition: attractor expansion",
      characteristic_eigenvalues: ["Varies (attractor-dependent)"],
      symmetry_requirements: ["Depends on system"],
      typical_scenarios: [
        "Sudden attractor expansion",
        "Chaotic regime change",
        "Internal structure reorganization"
      ],
      detection_criteria: [
        "Attractor size jump",
        "Correlation dimension change",
        "Internal invariant set collision"
      ],
      references: [
        "Grebogi et al. (1987) - Multi-dimensioned intertwined basin boundaries",
        "Kraut & Feudel (2002) - Multistability and crisis"
      ]
    }
  }

  @doc """
  Check if a bifurcation type is supported.

  ## Examples

      PrismaticBifurcation.Types.supported?(:hopf)        # => true
      PrismaticBifurcation.Types.supported?(:unknown)     # => false
      PrismaticBifurcation.Types.supported?(:custom_type) # => false

  """
  @spec supported?(bifurcation_type()) :: boolean()
  def supported?(type) when is_atom(type) do
    Map.has_key?(@bifurcation_registry, type) or type in [:none, :unknown]
  end

  @doc """
  Get mathematical properties of a bifurcation type.

  Returns detailed mathematical information including normal forms,
  detection criteria, and references.

  ## Examples

      iex> {:ok, props} = PrismaticBifurcation.Types.properties(:saddle_node)
      iex> props.normal_form
      "dx/dt = μ - x²"

  """
  @spec properties(bifurcation_type()) :: {:ok, properties()} | {:error, term()}
  def properties(type) when is_atom(type) do
    case Map.fetch(@bifurcation_registry, type) do
      {:ok, props} -> {:ok, props}
      :error -> {:error, {:unsupported_bifurcation_type, type}}
    end
  end

  @doc """
  List all supported bifurcation types.

  ## Examples

      types = PrismaticBifurcation.Types.all_types()
      # => [:saddle_node, :pitchfork, :hopf, ...]

  """
  @spec all_types() :: [bifurcation_type()]
  def all_types do
    Map.keys(@bifurcation_registry) ++ [:none, :unknown]
  end

  @doc """
  Get all bifurcation types by codimension.

  ## Examples

      codim1 = PrismaticBifurcation.Types.by_codimension(1)
      # => [:saddle_node, :pitchfork, :hopf, :period_doubling, ...]

  """
  @spec by_codimension(pos_integer()) :: [bifurcation_type()]
  @doc """
  Executes by codimension.

iex> PrismaticBifurcation.Types.by_codimension(arg_1)
    result

iex> PrismaticBifurcation.Types.by_codimension(arg_2)
    result

iex> PrismaticBifurcation.Types.by_codimension(arg_3)
    result
  """
  def by_codimension(codim) when is_integer(codim) and codim > 0 do
    @bifurcation_registry
    |> Enum.filter(fn {_type, props} -> props.codimension == codim end)
    |> Enum.map(fn {type, _props} -> type end)
  end

  @doc """
  Classify bifurcation type from analysis context.

  Uses eigenvalue analysis, parameter structure, and system properties
  to suggest the most likely bifurcation type.

  ## Examples

      context = %{
        eigenvalues: [Complex.new(0.0, 1.2), Complex.new(0.0, -1.2)],
        parameters: %{mu: 0.01},
        system_dimension: 2
      }

      case PrismaticBifurcation.Types.classify(context) do
        {:ok, :hopf, confidence} -> handle_hopf_bifurcation()
        {:ok, :none, _} -> continue_monitoring()
        {:error, reason} -> handle_classification_error(reason)
      end

  """
  @spec classify(classification_context()) :: {:ok, bifurcation_type(), float()} | {:error, term()}
  @doc """
  Executes classify.

iex> PrismaticBifurcation.Types.classify(match_1)
    result

iex> PrismaticBifurcation.Types.classify(match_2)
    result

iex> PrismaticBifurcation.Types.classify(match_3)
    result
  """
  def classify(%{eigenvalues: eigenvals} = context) when is_list(eigenvals) do
    try do
      # Analyze eigenvalue patterns
      eigenvalue_classification = classify_by_eigenvalues(eigenvals)

      # Consider system dimension
      dimension_factor = dimension_factor(context)

      # Combine evidence
      {type, confidence} = combine_evidence(eigenvalue_classification, dimension_factor, context)

      {:ok, type, confidence}
    rescue
      error -> {:error, {:classification_failed, error}}
    end
  end

  def classify(_context), do: {:error, :invalid_classification_context}

  @doc """
  Validate bifurcation detection result.

  Checks if a detection result is consistent with the mathematical
  properties of the claimed bifurcation type.

  ## Examples

      case PrismaticBifurcation.Types.validate_detection(:hopf, detection_data) do
        {:valid, confidence} -> accept_detection()
        {:invalid, reasons} -> reject_detection(reasons)
      end

  """
  @spec validate_detection(bifurcation_type(), map()) :: {:valid, float()} | {:invalid, [atom()]}
  @doc """
  Validates detection given type and given detection data.

iex> PrismaticBifurcation.Types.validate_detection(arg_1, arg_1)
    {:ok, validated}

iex> PrismaticBifurcation.Types.validate_detection(arg_2, arg_2)
    {:ok, validated}

iex> PrismaticBifurcation.Types.validate_detection(arg_3, arg_3)
    {:ok, validated}
  """
  def validate_detection(type, detection_data) when is_atom(type) and is_map(detection_data) do
    case properties(type) do
      {:ok, props} ->
        validation_checks = [
          validate_eigenvalue_consistency(type, detection_data),
          validate_codimension_consistency(props, detection_data),
          validate_detection_criteria(props, detection_data)
        ]

        failed_checks = Enum.filter(validation_checks, fn {result, _} -> result == :fail end)

        case failed_checks do
          [] ->
            confidence = compute_validation_confidence(validation_checks)
            {:valid, confidence}

          failures ->
            reasons = Enum.map(failures, fn {_, reason} -> reason end)
            {:invalid, reasons}
        end

      {:error, _} ->
        {:invalid, [:unsupported_bifurcation_type]}
    end
  end

  @doc """
  Get normal form equation for a bifurcation type.

  Returns the standard mathematical normal form used in bifurcation theory.

  ## Examples

      {:ok, normal_form} = PrismaticBifurcation.Types.normal_form(:hopf)
      # => {:ok, "ż = (μ + iω)z + |z|²z (complex form)"}

  """
  @spec normal_form(bifurcation_type()) :: {:ok, String.t()} | {:error, term()}
  def normal_form(type) do
    case properties(type) do
      {:ok, props} -> {:ok, props.normal_form}
      error -> error
    end
  end

  @doc """
  Get detection criteria for a bifurcation type.

  Returns the mathematical and computational criteria used to detect
  this bifurcation type.

  ## Examples

      {:ok, criteria} = PrismaticBifurcation.Types.detection_criteria(:saddle_node)

  """
  @spec detection_criteria(bifurcation_type()) :: {:ok, [String.t()]} | {:error, term()}
  @doc """
  Executes detection criteria.

iex> PrismaticBifurcation.Types.detection_criteria(arg_1)
    result

iex> PrismaticBifurcation.Types.detection_criteria(arg_2)
    result

iex> PrismaticBifurcation.Types.detection_criteria(arg_3)
    result
  """
  def detection_criteria(type) do
    case properties(type) do
      {:ok, props} -> {:ok, props.detection_criteria}
      error -> error
    end
  end

  # Private helper functions

  @spec classify_by_eigenvalues([complex()]) :: {bifurcation_type(), float()}
  defp classify_by_eigenvalues(eigenvalues) do
    cond do
      has_zero_eigenvalue?(eigenvalues) and has_single_zero?(eigenvalues) ->
        {:saddle_node, 0.8}

      has_pure_imaginary_pair?(eigenvalues) ->
        {:hopf, 0.9}

      has_double_zero?(eigenvalues) ->
        {:bogdanov_takens, 0.7}

      has_eigenvalue_at_minus_one?(eigenvalues) ->
        {:period_doubling, 0.8}

      true ->
        {:none, 0.1}
    end
  end

  @spec dimension_factor(classification_context()) :: float()
  defp dimension_factor(%{system_dimension: dim}) when is_integer(dim) do
    # Higher dimensional systems have more bifurcation possibilities
    min(dim / 10.0, 1.0)
  end
  defp dimension_factor(_), do: 0.5

  @spec combine_evidence({bifurcation_type(), float()}, float(), classification_context()) ::
    {bifurcation_type(), float()}
  defp combine_evidence({primary_type, primary_conf}, dim_factor, _context) do
    # Simple evidence combination - could be more sophisticated
    combined_confidence = primary_conf * 0.8 + dim_factor * 0.2
    {primary_type, combined_confidence}
  end

  @spec has_zero_eigenvalue?([complex()]) :: boolean()
  defp has_zero_eigenvalue?(eigenvalues) do
    Enum.any?(eigenvalues, fn eigenval ->
      abs(real_part(eigenval)) < 1.0e-6 and abs(imaginary_part(eigenval)) < 1.0e-6
    end)
  end

  @spec has_single_zero?([complex()]) :: boolean()
  defp has_single_zero?(eigenvalues) do
    zero_count = Enum.count(eigenvalues, fn eigenval ->
      abs(real_part(eigenval)) < 1.0e-6 and abs(imaginary_part(eigenval)) < 1.0e-6
    end)
    zero_count == 1
  end

  @spec has_pure_imaginary_pair?([complex()]) :: boolean()
  defp has_pure_imaginary_pair?(eigenvalues) do
    imaginary_eigenvals = Enum.filter(eigenvalues, fn eigenval ->
      abs(real_part(eigenval)) < 1.0e-6 and abs(imaginary_part(eigenval)) > 1.0e-6
    end)

    case imaginary_eigenvals do
      [e1, e2] ->
        abs(imaginary_part(e1) + imaginary_part(e2)) < 1.0e-6  # Conjugate pair
      _ ->
        false
    end
  end

  @spec has_double_zero?([complex()]) :: boolean()
  defp has_double_zero?(eigenvalues) do
    zero_count = Enum.count(eigenvalues, fn eigenval ->
      abs(real_part(eigenval)) < 1.0e-6 and abs(imaginary_part(eigenval)) < 1.0e-6
    end)
    zero_count >= 2
  end

  @spec has_eigenvalue_at_minus_one?([complex()]) :: boolean()
  defp has_eigenvalue_at_minus_one?(eigenvalues) do
    Enum.any?(eigenvalues, fn eigenval ->
      abs(real_part(eigenval) + 1.0) < 1.0e-6 and abs(imaginary_part(eigenval)) < 1.0e-6
    end)
  end

  @spec validate_eigenvalue_consistency(bifurcation_type(), map()) :: {:pass | :fail, atom()}
  defp validate_eigenvalue_consistency(:saddle_node, %{eigenvalues: eigenvals}) do
    if has_single_zero?(eigenvals), do: {:pass, :eigenvalue_ok}, else: {:fail, :eigenvalue_mismatch}
  end
  defp validate_eigenvalue_consistency(:hopf, %{eigenvalues: eigenvals}) do
    if has_pure_imaginary_pair?(eigenvals), do: {:pass, :eigenvalue_ok}, else: {:fail, :eigenvalue_mismatch}
  end
  defp validate_eigenvalue_consistency(_, _), do: {:pass, :no_eigenvalue_check}

  @spec validate_codimension_consistency(properties(), map()) :: {:pass | :fail, atom()}
  defp validate_codimension_consistency(_props, _detection_data) do
    # Placeholder - would check parameter space dimension
    {:pass, :codimension_ok}
  end

  @spec validate_detection_criteria(properties(), map()) :: {:pass | :fail, atom()}
  defp validate_detection_criteria(_props, _detection_data) do
    # Placeholder - would validate specific detection criteria
    {:pass, :criteria_ok}
  end

  @spec compute_validation_confidence([{:pass | :fail, atom()}]) :: float()
  defp compute_validation_confidence(checks) do
    passed = Enum.count(checks, fn {result, _} -> result == :pass end)
    passed / length(checks)
  end

  # Complex number helpers (should use proper complex library in production)
  defp real_part(%{real: r}), do: r
  defp real_part(x) when is_number(x), do: x

  defp imaginary_part(%{imaginary: i}), do: i
  defp imaginary_part(x) when is_number(x), do: 0.0
end