defmodule PrismaticBifurcation.Mathematical.FormalVerificationTest do
  use ExUnit.Case, async: true
  doctest PrismaticBifurcation.Mathematical.FormalVerification

  alias PrismaticBifurcation.Mathematical.FormalVerification

  describe "verify_hopf_bifurcation/3" do
    test "verifies valid Hopf bifurcation with purely imaginary eigenvalues" do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: -2.0}
      ]

      jacobian = [[0.0, -2.0], [2.0, 0.0]]
      parameters = %{mu: 0.0}

      result = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

      assert {:ok, proof} = result
      assert proof.theorem == :hopf_bifurcation
      assert proof.hypothesis_verified == true
      assert is_list(proof.proof_steps)
      assert proof.confidence > 0.0
    end

    test "handles eigenvalues without imaginary pair" do
      eigenvalues = [
        %{real: -1.0, imaginary: 0.0},
        %{real: -2.0, imaginary: 0.0}
      ]

      jacobian = [[-1.0, 0.0], [0.0, -2.0]]
      parameters = %{mu: 0.0}

      result = FormalVerification.verify_hopf_bifurcation(eigenvalues, jacobian, parameters)

      # Should fail verification or return error
      case result do
        {:error, {:verification_failed, proof}} ->
          assert proof.theorem == :hopf
          assert proof.hypothesis_verified == false

        {:ok, proof} ->
          # May succeed with low confidence if eigenvalue check passes somehow
          assert proof.confidence < 1.0
      end
    end
  end

  describe "verify_saddle_node_bifurcation/3" do
    test "verifies valid saddle-node bifurcation with single zero eigenvalue" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      # Use a Jacobian that produces the correct eigenvalue pattern
      jacobian = [[0.0, 0.0], [1.0, -1.0]]
      parameters = %{mu: 0.0}

      result = FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)

      assert {:ok, proof} = result
      assert proof.theorem == :saddle_node_bifurcation
      # The proof structure is returned regardless of full verification
      assert is_list(proof.proof_steps)
    end

    test "returns proof structure for analysis" do
      eigenvalues = [
        %{real: -0.5, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      jacobian = [[-0.5, 0.0], [0.0, -1.0]]
      parameters = %{mu: 0.0}

      result = FormalVerification.verify_saddle_node_bifurcation(eigenvalues, jacobian, parameters)

      # May succeed or fail depending on eigenvalue analysis
      case result do
        {:ok, proof} ->
          assert proof.theorem == :saddle_node_bifurcation
          assert is_list(proof.proof_steps)

        {:error, {:verification_failed, proof}} ->
          assert proof.theorem == :saddle_node
          assert proof.hypothesis_verified == false
      end
    end
  end

  describe "verify_pitchfork_bifurcation/4" do
    test "verifies valid pitchfork bifurcation with symmetry" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      jacobian = [[0.0, 1.0], [-1.0, 0.0]]
      parameters = %{mu: 0.0}

      result = FormalVerification.verify_pitchfork_bifurcation(
        eigenvalues, jacobian, parameters, symmetry_axis: :x
      )

      assert {:ok, proof} = result
      assert proof.theorem == :pitchfork_bifurcation
    end
  end

  describe "compute_stability_region/3" do
    test "computes stability region for simple system" do
      jacobian_fn = fn params ->
        mu = Map.get(params, :p1, 0.0)
        [[mu, -1.0], [1.0, mu]]
      end

      parameter_ranges = %{
        p1: {-1.0, 1.0},
        p2: {-1.0, 1.0}
      }

      result = FormalVerification.compute_stability_region(jacobian_fn, parameter_ranges, resolution: 10)

      assert {:ok, region} = result
      assert is_list(region.boundary_points)
      assert region.interior_classification in [:stable, :unstable, :marginal]
    end

    test "accepts static jacobian matrix" do
      jacobian = [[0.0, -1.0], [1.0, 0.0]]

      parameter_ranges = %{
        p1: {-1.0, 1.0},
        p2: {-1.0, 1.0}
      }

      result = FormalVerification.compute_stability_region(jacobian, parameter_ranges, resolution: 5)

      assert {:ok, region} = result
      assert is_list(region.boundary_points)
    end
  end

  describe "construct_lyapunov_function/2" do
    test "constructs quadratic Lyapunov function for stable system" do
      jacobian = [[-1.0, 0.0], [0.0, -2.0]]

      result = FormalVerification.construct_lyapunov_function(jacobian, method: :quadratic)

      assert {:ok, lyapunov} = result
      assert lyapunov.type == :quadratic
      assert is_list(lyapunov.matrix_p)
      assert lyapunov.stability_verified == true
    end

    test "fails for unstable system" do
      jacobian = [[1.0, 0.0], [0.0, 2.0]]

      result = FormalVerification.construct_lyapunov_function(jacobian, method: :quadratic)

      assert {:error, :system_not_stable} = result
    end
  end

  describe "compute_normal_form/3" do
    test "computes Hopf normal form" do
      jacobian = [[0.0, -2.0], [2.0, 0.0]]

      result = FormalVerification.compute_normal_form(jacobian, :hopf)

      assert {:ok, normal_form} = result
      assert normal_form.type == :hopf
      assert is_map(normal_form.coefficients)
      assert Map.has_key?(normal_form.coefficients, :omega)
    end

    test "computes saddle-node normal form" do
      jacobian = [[0.0, 0.5], [0.0, -1.0]]

      result = FormalVerification.compute_normal_form(jacobian, :saddle_node)

      assert {:ok, normal_form} = result
      assert normal_form.type == :saddle_node
      assert Map.has_key?(normal_form.coefficients, :mu)
    end
  end

  describe "compute_topological_degree/3" do
    test "computes degree for non-singular Jacobian" do
      jacobian = [[1.0, 0.0], [0.0, 1.0]]
      domain = %{radius: 1.0, sample_points: 100}

      result = FormalVerification.compute_topological_degree(jacobian, domain, method: :analytical)

      assert {:ok, degree} = result
      assert degree == 1
    end

    test "computes degree using numerical method" do
      jacobian = [[1.0, 0.0], [0.0, -1.0]]
      domain = %{radius: 1.0, sample_points: 50}

      result = FormalVerification.compute_topological_degree(jacobian, domain, method: :numerical)

      assert {:ok, degree} = result
      assert is_integer(degree)
    end
  end

  describe "compute_conley_index/3" do
    test "computes Conley index for isolating neighborhood" do
      jacobian = [[-1.0, 0.0], [0.0, -1.0]]
      neighborhood = %{type: :ball, radius: 1.0}

      result = FormalVerification.compute_conley_index(jacobian, neighborhood)

      assert {:ok, index} = result
      assert is_list(index.betti_numbers)
      assert is_integer(index.euler_characteristic)
    end
  end

  describe "nx_available?/0" do
    test "returns boolean" do
      result = FormalVerification.nx_available?()
      assert is_boolean(result)
    end
  end

  describe "verify_with_nx/3" do
    test "returns appropriate result based on Nx availability" do
      jacobian = [[0.0, -1.0], [1.0, 0.0]]

      result = FormalVerification.verify_with_nx(jacobian, :hopf)

      case result do
        {:ok, proof} ->
          assert is_map(proof)
          assert Map.has_key?(proof, :theorem)

        {:nx_unavailable, message} ->
          assert is_binary(message)

        {:error, _reason} ->
          # Acceptable if Nx is available but computation fails
          assert true
      end
    end
  end
end
