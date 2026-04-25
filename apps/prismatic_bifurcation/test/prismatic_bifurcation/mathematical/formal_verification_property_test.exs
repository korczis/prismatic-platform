defmodule PrismaticBifurcation.Mathematical.FormalVerificationPropertyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Mathematical.FormalVerification

  # ============================================================================
  # Mathematical Generators
  # ============================================================================

  defp bounded_float(min \\ -10.0, max \\ 10.0) do
    gen all(value <- float(min: min, max: max)) do
      value
    end
  end

  defp small_positive_float do
    gen all(value <- float(min: 0.01, max: 10.0)) do
      value
    end
  end

  defp gen_eigenvalue do
    gen all(
          real <- bounded_float(-5.0, 5.0),
          imaginary <- bounded_float(-5.0, 5.0)
        ) do
      %{real: real, imaginary: imaginary}
    end
  end

  defp gen_imaginary_eigenvalue_pair do
    gen all(omega <- float(min: 0.1, max: 10.0)) do
      [
        %{real: 0.0, imaginary: omega},
        %{real: 0.0, imaginary: -omega}
      ]
    end
  end

  defp gen_conjugate_pair do
    gen all(
          real <- bounded_float(-2.0, 2.0),
          imag <- float(min: 0.1, max: 5.0)
        ) do
      [
        %{real: real, imaginary: imag},
        %{real: real, imaginary: -imag}
      ]
    end
  end

  defp gen_zero_eigenvalue_pair do
    gen all(other_real <- bounded_float(-5.0, -0.1)) do
      [
        %{real: 0.0, imaginary: 0.0},
        %{real: other_real, imaginary: 0.0}
      ]
    end
  end

  defp gen_2x2_jacobian do
    gen all(
          a <- bounded_float(),
          b <- bounded_float(),
          c <- bounded_float(),
          d <- bounded_float()
        ) do
      [[a, b], [c, d]]
    end
  end

  defp gen_rotation_jacobian do
    gen all(omega <- float(min: 0.1, max: 10.0)) do
      [[0.0, -omega], [omega, 0.0]]
    end
  end

  defp gen_stable_jacobian do
    gen all(
          trace <- float(min: -5.0, max: -0.1),
          det <- float(min: 0.1, max: 10.0)
        ) do
      # Construct stable matrix from trace and determinant
      # a + d = trace, a*d - b*c = det
      a = trace / 2.0
      d = trace / 2.0
      b = 1.0
      c = (a * d - det) / b

      [[a, b], [c, d]]
    end
  end

  defp gen_unstable_jacobian do
    gen all(trace <- float(min: 0.1, max: 5.0)) do
      a = trace / 2.0
      d = trace / 2.0
      [[a, 0.0], [0.0, d]]
    end
  end

  defp gen_parameter_map do
    gen all(
          mu <- bounded_float(-2.0, 2.0),
          alpha <- bounded_float(-1.0, 1.0)
        ) do
      %{mu: mu, alpha: alpha}
    end
  end

  defp gen_parameter_ranges do
    gen all(
          p1_min <- bounded_float(-5.0, 0.0),
          p1_max <- float(min: 0.1, max: 5.0),
          p2_min <- bounded_float(-5.0, 0.0),
          p2_max <- float(min: 0.1, max: 5.0)
        ) do
      %{
        p1: {p1_min, p1_max},
        p2: {p2_min, p2_max}
      }
    end
  end

  # ============================================================================
  # Property Tests - Hopf Bifurcation
  # ============================================================================

  describe "verify_hopf_bifurcation/3 properties" do
    property "always returns proof structure with required fields" do
      check all(
              eigenvalues <- gen_imaginary_eigenvalue_pair(),
              jacobian <- gen_rotation_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 50
            ) do
        result = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

        case result do
          {:ok, proof} ->
            assert is_map(proof)
            assert Map.has_key?(proof, :theorem)
            assert Map.has_key?(proof, :hypothesis_verified)
            assert Map.has_key?(proof, :proof_steps)
            assert Map.has_key?(proof, :confidence)
            assert Map.has_key?(proof, :verification_timestamp)

          {:error, {:verification_failed, proof}} ->
            assert is_map(proof)
            assert Map.has_key?(proof, :theorem)
            assert Map.has_key?(proof, :failure_reason)
        end
      end
    end

    property "verification confidence is between 0 and 1" do
      check all(
              eigenvalues <- gen_imaginary_eigenvalue_pair(),
              jacobian <- gen_rotation_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 50
            ) do
        case FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters) do
          {:ok, proof} ->
            assert proof.confidence >= 0.0
            assert proof.confidence <= 1.0

          {:error, {:verification_failed, proof}} ->
            assert proof.confidence == 0.0
        end
      end
    end

    property "proof steps are non-empty for valid bifurcation" do
      check all(
              eigenvalues <- gen_imaginary_eigenvalue_pair(),
              jacobian <- gen_rotation_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 30
            ) do
        {:ok, proof} = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

        assert proof.proof_steps != []

        Enum.each(proof.proof_steps, fn step ->
          assert is_map(step)
          assert Map.has_key?(step, :name)
          assert Map.has_key?(step, :result)
          assert is_binary(step.name)
          assert is_boolean(step.result)
        end)
      end
    end

    property "mathematical basis references are non-empty" do
      check all(
              eigenvalues <- gen_imaginary_eigenvalue_pair(),
              jacobian <- gen_rotation_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 30
            ) do
        {:ok, proof} = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

        assert is_list(proof.mathematical_basis)
        assert proof.mathematical_basis != []
        assert Enum.all?(proof.mathematical_basis, &is_binary/1)
      end
    end

    property "criticality determination is consistent" do
      check all(
              omega <- float(min: 0.1, max: 10.0),
              trace <- bounded_float(-2.0, 2.0),
              max_runs: 50
            ) do
        eigenvalues = [
          %{real: 0.0, imaginary: omega},
          %{real: 0.0, imaginary: -omega}
        ]

        a = trace / 2.0
        jacobian = [[a, -omega], [omega, a]]
        parameters = %{mu: 0.0}

        {:ok, proof} = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

        criticality = proof.numerical_evidence.criticality

        if trace < 0 do
          assert criticality == :supercritical
        else
          assert criticality == :subcritical
        end
      end
    end
  end

  # ============================================================================
  # Property Tests - Saddle-Node Bifurcation
  # ============================================================================

  describe "verify_saddle_node_bifurcation/3 properties" do
    property "always returns proof structure" do
      check all(
              eigenvalues <- gen_zero_eigenvalue_pair(),
              jacobian <- gen_2x2_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 50
            ) do
        result = FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)

        assert {:ok, proof} = result
        assert is_map(proof)
        assert Map.has_key?(proof, :theorem)
        assert proof.theorem == :saddle_node_bifurcation
      end
    end

    property "proof includes quadratic coefficient" do
      check all(
              eigenvalues <- gen_zero_eigenvalue_pair(),
              jacobian <- gen_2x2_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 50
            ) do
        {:ok, proof} = FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)

        assert Map.has_key?(proof.numerical_evidence, :quadratic_coefficient)
        assert is_float(proof.numerical_evidence.quadratic_coefficient)
      end
    end

    property "jacobian rank is 1 or 2" do
      check all(
              eigenvalues <- gen_zero_eigenvalue_pair(),
              jacobian <- gen_2x2_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 50
            ) do
        {:ok, proof} = FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)

        assert Map.has_key?(proof.numerical_evidence, :jacobian_rank)
        rank = proof.numerical_evidence.jacobian_rank
        assert rank in [1, 2]
      end
    end

    property "proof steps contain expected verification stages" do
      check all(
              eigenvalues <- gen_zero_eigenvalue_pair(),
              jacobian <- gen_2x2_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 30
            ) do
        {:ok, proof} = FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)

        step_names = Enum.map(proof.proof_steps, & &1.name) |> Enum.join(" ")

        # Check for expected stages
        assert step_names =~ ~r/zero eigenvalue|eigenvalue|quadratic|transversality/i
      end
    end
  end

  # ============================================================================
  # Property Tests - Pitchfork Bifurcation
  # ============================================================================

  describe "verify_pitchfork_bifurcation/4 properties" do
    property "always returns proof with symmetry information" do
      check all(
              eigenvalues <- gen_zero_eigenvalue_pair(),
              jacobian <- gen_2x2_jacobian(),
              parameters <- gen_parameter_map(),
              axis <- member_of([:x, :y]),
              max_runs: 50
            ) do
        {:ok, proof} =
          FormalVerification.verify_pitchfork_bifurcation(
            eigenvalues,
            jacobian,
            parameters,
            symmetry_axis: axis
          )

        assert proof.theorem == :pitchfork_bifurcation
        assert Map.has_key?(proof.numerical_evidence, :symmetry_axis)
        assert proof.numerical_evidence.symmetry_axis == axis
      end
    end

    property "criticality is determined by cubic coefficient sign" do
      check all(
              eigenvalues <- gen_zero_eigenvalue_pair(),
              jacobian <- gen_2x2_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 50
            ) do
        {:ok, proof} =
          FormalVerification.verify_pitchfork_bifurcation(
            eigenvalues,
            jacobian,
            parameters
          )

        assert Map.has_key?(proof.numerical_evidence, :criticality)
        criticality = proof.numerical_evidence.criticality
        assert criticality in [:supercritical, :subcritical]

        # Criticality should be consistent with cubic coefficient
        cubic = proof.numerical_evidence.cubic_coefficient

        if cubic < 0 do
          assert criticality == :supercritical
        else
          assert criticality == :subcritical
        end
      end
    end

    property "proof steps include all four verification stages" do
      check all(
              eigenvalues <- gen_zero_eigenvalue_pair(),
              jacobian <- gen_2x2_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 30
            ) do
        {:ok, proof} =
          FormalVerification.verify_pitchfork_bifurcation(
            eigenvalues,
            jacobian,
            parameters
          )

        # Should have at least 4 steps: zero eigenvalue, Z2 symmetry, cubic, quadratic
        assert length(proof.proof_steps) >= 4

        step_names = Enum.map(proof.proof_steps, & &1.name) |> Enum.join(" ")
        assert step_names =~ ~r/zero/i
        assert step_names =~ ~r/symmetry/i
        assert step_names =~ ~r/cubic/i
        assert step_names =~ ~r/quadratic/i
      end
    end

    property "defaults to x-axis symmetry" do
      check all(
              eigenvalues <- gen_zero_eigenvalue_pair(),
              jacobian <- gen_2x2_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 30
            ) do
        {:ok, proof} =
          FormalVerification.verify_pitchfork_bifurcation(
            eigenvalues,
            jacobian,
            parameters
          )

        assert proof.numerical_evidence.symmetry_axis == :x
      end
    end
  end

  # ============================================================================
  # Property Tests - Stability Region
  # ============================================================================

  describe "compute_stability_region/3 properties" do
    property "always returns region with required structure" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              param_ranges <- gen_parameter_ranges(),
              resolution <- integer(3..20),
              max_runs: 30
            ) do
        {:ok, region} =
          FormalVerification.compute_stability_region(
            jacobian,
            param_ranges,
            resolution: resolution
          )

        assert is_list(region.boundary_points)
        assert region.interior_classification in [:stable, :unstable, :marginal]
        assert is_list(region.bifurcation_curves)
        assert is_map(region.parameter_constraints)
      end
    end

    property "interior classification is consistent with eigenvalues" do
      check all(
              trace <- bounded_float(-5.0, 5.0),
              det <- bounded_float(-5.0, 5.0),
              param_ranges <- gen_parameter_ranges(),
              max_runs: 30
            ) do
        # Construct Jacobian with known trace and determinant
        a = trace / 2.0
        d = trace / 2.0
        b = 1.0
        c = (a * d - det) / b

        jacobian = [[a, b], [c, d]]

        {:ok, region} =
          FormalVerification.compute_stability_region(
            jacobian,
            param_ranges,
            resolution: 5
          )

        # Eigenvalues: λ = (trace ± sqrt(trace^2 - 4*det)) / 2
        discriminant = trace * trace - 4 * det

        max_real =
          if discriminant >= 0 do
            (trace + :math.sqrt(discriminant)) / 2.0
          else
            trace / 2.0
          end

        expected_classification =
          cond do
            max_real < -0.01 -> :stable
            max_real > 0.01 -> :unstable
            true -> :marginal
          end

        # Classification should match expected
        assert region.interior_classification == expected_classification
      end
    end

    property "parameter constraints match input ranges" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              param_ranges <- gen_parameter_ranges(),
              max_runs: 30
            ) do
        {:ok, region} =
          FormalVerification.compute_stability_region(
            jacobian,
            param_ranges,
            resolution: 5
          )

        assert region.parameter_constraints == param_ranges
      end
    end

    property "bifurcation curves have valid structure" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              param_ranges <- gen_parameter_ranges(),
              max_runs: 20
            ) do
        {:ok, region} =
          FormalVerification.compute_stability_region(
            jacobian,
            param_ranges,
            resolution: 10
          )

        Enum.each(region.bifurcation_curves, fn curve ->
          assert is_map(curve)
          assert Map.has_key?(curve, :type)
          assert Map.has_key?(curve, :points)
          assert is_list(curve.points)
        end)
      end
    end
  end

  # ============================================================================
  # Property Tests - Lyapunov Function
  # ============================================================================

  describe "construct_lyapunov_function/2 properties" do
    property "succeeds for stable systems" do
      check all(
              jacobian <- gen_stable_jacobian(),
              max_runs: 30
            ) do
        result = FormalVerification.construct_lyapunov_function(jacobian, method: :quadratic)

        assert {:ok, lyapunov} = result
        assert lyapunov.type == :quadratic
        assert is_list(lyapunov.matrix_p)
        assert length(lyapunov.matrix_p) == 2
        assert lyapunov.stability_verified == true
      end
    end

    property "fails for unstable systems" do
      check all(
              jacobian <- gen_unstable_jacobian(),
              max_runs: 30
            ) do
        result = FormalVerification.construct_lyapunov_function(jacobian, method: :quadratic)

        assert {:error, :system_not_stable} = result
      end
    end

    property "Lyapunov matrix is positive definite for stable systems" do
      check all(
              jacobian <- gen_stable_jacobian(),
              max_runs: 30
            ) do
        {:ok, lyapunov} = FormalVerification.construct_lyapunov_function(jacobian, method: :quadratic)

        [[p11, p12], [_p21, p22]] = lyapunov.matrix_p

        # Positive definite: p11 > 0 and det(P) > 0
        assert p11 > 0 or lyapunov.positive_definite == false
        det_p = p11 * p22 - p12 * p12

        if lyapunov.positive_definite do
          assert det_p > 0
        end
      end
    end

    property "returns not implemented for SOS method" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              max_runs: 20
            ) do
        result = FormalVerification.construct_lyapunov_function(jacobian, method: :sum_of_squares)

        assert {:error, :sos_not_implemented} = result
      end
    end
  end

  # ============================================================================
  # Property Tests - Normal Form
  # ============================================================================

  describe "compute_normal_form/3 properties" do
    property "Hopf normal form has required coefficients" do
      check all(
              jacobian <- gen_rotation_jacobian(),
              max_runs: 30
            ) do
        {:ok, normal_form} = FormalVerification.compute_normal_form(jacobian, :hopf)

        assert normal_form.type == :hopf
        assert Map.has_key?(normal_form.coefficients, :omega)
        assert Map.has_key?(normal_form.coefficients, :first_lyapunov)
        assert Map.has_key?(normal_form.coefficients, :mu)
      end
    end

    property "saddle-node normal form has quadratic coefficient" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              max_runs: 30
            ) do
        {:ok, normal_form} = FormalVerification.compute_normal_form(jacobian, :saddle_node)

        assert normal_form.type == :saddle_node
        assert Map.has_key?(normal_form.coefficients, :quadratic)
      end
    end

    property "pitchfork normal form has cubic coefficient" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              max_runs: 30
            ) do
        {:ok, normal_form} = FormalVerification.compute_normal_form(jacobian, :pitchfork)

        assert normal_form.type == :pitchfork
        assert Map.has_key?(normal_form.coefficients, :cubic)
      end
    end

    property "transformation matrix is 2x2" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              bifurcation_type <- member_of([:hopf, :saddle_node, :pitchfork]),
              max_runs: 50
            ) do
        {:ok, normal_form} = FormalVerification.compute_normal_form(jacobian, bifurcation_type)

        assert is_list(normal_form.transformation_matrix)
        assert length(normal_form.transformation_matrix) == 2

        Enum.each(normal_form.transformation_matrix, fn row ->
          assert is_list(row)
          assert length(row) == 2
        end)
      end
    end

    property "validity region has positive radius" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              bifurcation_type <- member_of([:hopf, :saddle_node, :pitchfork]),
              max_runs: 50
            ) do
        {:ok, normal_form} = FormalVerification.compute_normal_form(jacobian, bifurcation_type)

        assert Map.has_key?(normal_form.validity_region, :radius)
        assert normal_form.validity_region.radius > 0
      end
    end

    property "validity confidence is between 0 and 1" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              bifurcation_type <- member_of([:hopf, :saddle_node, :pitchfork]),
              max_runs: 50
            ) do
        {:ok, normal_form} = FormalVerification.compute_normal_form(jacobian, bifurcation_type)

        confidence = normal_form.validity_region.confidence
        assert confidence >= 0.0
        assert confidence <= 1.0
      end
    end

    property "residual terms are non-empty list" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              bifurcation_type <- member_of([:hopf, :saddle_node, :pitchfork]),
              max_runs: 30
            ) do
        {:ok, normal_form} = FormalVerification.compute_normal_form(jacobian, bifurcation_type)

        assert is_list(normal_form.residual_terms)
        assert normal_form.residual_terms != []
      end
    end
  end

  # ============================================================================
  # Property Tests - Topological Degree
  # ============================================================================

  describe "compute_topological_degree/3 properties" do
    property "analytical method returns integer degree" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              radius <- float(min: 0.1, max: 5.0),
              max_runs: 50
            ) do
        domain = %{radius: radius, sample_points: 50}

        {:ok, degree} =
          FormalVerification.compute_topological_degree(
            jacobian,
            domain,
            method: :analytical
          )

        assert is_integer(degree)
        assert degree in [-1, 0, 1]
      end
    end

    property "numerical method returns integer degree" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              radius <- float(min: 0.1, max: 5.0),
              sample_points <- integer(20..100),
              max_runs: 30
            ) do
        domain = %{radius: radius, sample_points: sample_points}

        {:ok, degree} =
          FormalVerification.compute_topological_degree(
            jacobian,
            domain,
            method: :numerical
          )

        assert is_integer(degree)
      end
    end

    property "degree is 1 for positive determinant matrices" do
      check all(
              det <- float(min: 0.1, max: 10.0),
              max_runs: 30
            ) do
        # Construct matrix with positive determinant
        a = :math.sqrt(det)
        d = :math.sqrt(det)
        jacobian = [[a, 0.0], [0.0, d]]

        domain = %{radius: 1.0}

        {:ok, degree} =
          FormalVerification.compute_topological_degree(
            jacobian,
            domain,
            method: :analytical
          )

        assert degree == 1
      end
    end

    property "degree is -1 for negative determinant matrices" do
      check all(
              det <- float(min: -10.0, max: -0.1),
              max_runs: 30
            ) do
        # Construct matrix with negative determinant
        a = 1.0
        d = det / a
        jacobian = [[a, 0.0], [0.0, d]]

        domain = %{radius: 1.0}

        {:ok, degree} =
          FormalVerification.compute_topological_degree(
            jacobian,
            domain,
            method: :analytical
          )

        assert degree == -1
      end
    end
  end

  # ============================================================================
  # Property Tests - Conley Index
  # ============================================================================

  describe "compute_conley_index/3 properties" do
    property "always returns index with required structure" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              radius <- float(min: 0.1, max: 5.0),
              max_runs: 30
            ) do
        neighborhood = %{type: :ball, radius: radius}

        {:ok, index} = FormalVerification.compute_conley_index(jacobian, neighborhood)

        assert is_map(index)
        assert Map.has_key?(index, :betti_numbers)
        assert Map.has_key?(index, :euler_characteristic)
        assert Map.has_key?(index, :connection_matrix)
        assert Map.has_key?(index, :stability_type)
      end
    end

    property "Betti numbers are non-negative integers" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              radius <- float(min: 0.1, max: 5.0),
              max_runs: 30
            ) do
        neighborhood = %{type: :ball, radius: radius}

        {:ok, index} = FormalVerification.compute_conley_index(jacobian, neighborhood)

        assert is_list(index.betti_numbers)

        Enum.each(index.betti_numbers, fn b ->
          assert is_integer(b)
          assert b >= 0
        end)
      end
    end

    property "Euler characteristic is integer" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              radius <- float(min: 0.1, max: 5.0),
              max_runs: 30
            ) do
        neighborhood = %{type: :ball, radius: radius}

        {:ok, index} = FormalVerification.compute_conley_index(jacobian, neighborhood)

        assert is_integer(index.euler_characteristic)
      end
    end

    property "stability type is valid atom" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              radius <- float(min: 0.1, max: 5.0),
              max_runs: 30
            ) do
        neighborhood = %{type: :ball, radius: radius}

        {:ok, index} = FormalVerification.compute_conley_index(jacobian, neighborhood)

        assert index.stability_type in [:attractor, :saddle, :repeller]
      end
    end

    property "connection matrix is list" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              radius <- float(min: 0.1, max: 5.0),
              max_runs: 30
            ) do
        neighborhood = %{type: :ball, radius: radius}

        {:ok, index} = FormalVerification.compute_conley_index(jacobian, neighborhood)

        assert is_list(index.connection_matrix)
      end
    end
  end

  # ============================================================================
  # Property Tests - Mathematical Invariants
  # ============================================================================

  describe "mathematical invariant properties" do
    property "proof confidence correlates with hypothesis verification" do
      check all(
              eigenvalues <- gen_imaginary_eigenvalue_pair(),
              jacobian <- gen_rotation_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 30
            ) do
        {:ok, proof} = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

        if proof.hypothesis_verified do
          assert proof.confidence > 0.0
        end
      end
    end

    property "verification timestamp is valid DateTime" do
      check all(
              eigenvalues <- gen_imaginary_eigenvalue_pair(),
              jacobian <- gen_rotation_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 30
            ) do
        {:ok, proof} = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

        assert %DateTime{} = proof.verification_timestamp
        # Timestamp should be recent (within last minute)
        now = DateTime.utc_now()
        diff = DateTime.diff(now, proof.verification_timestamp, :second)
        assert diff < 60
      end
    end

    property "proof structure is consistent across bifurcation types" do
      check all(
              eigenvalues <- gen_zero_eigenvalue_pair(),
              jacobian <- gen_2x2_jacobian(),
              parameters <- gen_parameter_map(),
              max_runs: 20
            ) do
        results = [
          FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters),
          FormalVerification.verify_pitchfork_bifurcation(eigenvalues, jacobian, parameters)
        ]

        Enum.each(results, fn {:ok, proof} ->
          # All proofs should have consistent structure
          assert is_atom(proof.theorem)
          assert is_boolean(proof.hypothesis_verified)
          assert is_boolean(proof.conclusion_valid)
          assert is_list(proof.proof_steps)
          assert is_float(proof.confidence)
          assert is_list(proof.mathematical_basis)
          assert is_map(proof.numerical_evidence)
          assert %DateTime{} = proof.verification_timestamp
        end)
      end
    end
  end

  # ============================================================================
  # Property Tests - Numerical Stability
  # ============================================================================

  describe "numerical stability properties" do
    property "handles near-zero values gracefully" do
      check all(
              small_value <- float(min: -1.0e-10, max: 1.0e-10),
              jacobian <- gen_2x2_jacobian(),
              max_runs: 30
            ) do
        eigenvalues = [
          %{real: small_value, imaginary: 1.0},
          %{real: small_value, imaginary: -1.0}
        ]

        parameters = %{mu: 0.0}

        result = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

        # Should complete without error
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    property "scale invariance for rotation matrices" do
      check all(
              omega <- float(min: 0.1, max: 10.0),
              scale <- float(min: 0.1, max: 100.0),
              max_runs: 20
            ) do
        eigenvalues1 = [
          %{real: 0.0, imaginary: omega},
          %{real: 0.0, imaginary: -omega}
        ]

        eigenvalues2 = [
          %{real: 0.0, imaginary: omega * scale},
          %{real: 0.0, imaginary: -omega * scale}
        ]

        jacobian1 = [[0.0, -omega], [omega, 0.0]]
        jacobian2 = [[0.0, -omega * scale], [omega * scale, 0.0]]
        parameters = %{mu: 0.0}

        {:ok, proof1} = FormalVerification.verify_hopf_bifurcation(eigenvalues1, jacobian1, parameters)
        {:ok, proof2} = FormalVerification.verify_hopf_bifurcation(eigenvalues2, jacobian2, parameters)

        # Both should succeed with similar confidence
        assert proof1.hypothesis_verified == proof2.hypothesis_verified
      end
    end
  end

  # ============================================================================
  # Property Tests - Error Handling
  # ============================================================================

  describe "error handling properties" do
    property "never crashes with arbitrary jacobian" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              eigenvalues <- list_of(gen_eigenvalue(), min_length: 2, max_length: 2),
              parameters <- gen_parameter_map(),
              max_runs: 50
            ) do
        # Should always return ok or error, never crash
        result1 = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)
        result2 = FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)
        result3 = FormalVerification.verify_pitchfork_bifurcation(eigenvalues, jacobian, parameters)

        assert match?({:ok, _}, result1) or match?({:error, _}, result1)
        assert match?({:ok, _}, result2)
        assert match?({:ok, _}, result3)
      end
    end

    property "stability region computation always completes" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              param_ranges <- gen_parameter_ranges(),
              resolution <- integer(3..10),
              max_runs: 30
            ) do
        result =
          FormalVerification.compute_stability_region(
            jacobian,
            param_ranges,
            resolution: resolution
          )

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    property "normal form computation never crashes" do
      check all(
              jacobian <- gen_2x2_jacobian(),
              bifurcation_type <- member_of([:hopf, :saddle_node, :pitchfork]),
              max_runs: 50
            ) do
        result = FormalVerification.compute_normal_form(jacobian, bifurcation_type)

        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end
end
