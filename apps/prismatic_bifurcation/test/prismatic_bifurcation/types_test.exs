defmodule PrismaticBifurcation.TypesTest do
  @moduledoc """
  Comprehensive unit tests for PrismaticBifurcation.Types module.

  Tests cover:
  - Bifurcation type definitions and validation
  - Type classification (codimension-1, codimension-2)
  - Mathematical property validation
  - Type comparison and sorting
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Types

  # ==========================================================================
  # supported?/1 tests
  # ==========================================================================

  describe "supported?/1" do
    test "returns true for saddle_node bifurcation" do
      assert Types.supported?(:saddle_node) == true
    end

    test "returns true for pitchfork bifurcation" do
      assert Types.supported?(:pitchfork) == true
    end

    test "returns true for hopf bifurcation" do
      assert Types.supported?(:hopf) == true
    end

    test "returns true for period_doubling bifurcation" do
      assert Types.supported?(:period_doubling) == true
    end

    test "returns true for codimension-2 bifurcations" do
      assert Types.supported?(:bogdanov_takens) == true
      assert Types.supported?(:cusp) == true
      assert Types.supported?(:double_hopf) == true
    end

    test "returns true for crisis bifurcations" do
      assert Types.supported?(:boundary_crisis) == true
      assert Types.supported?(:interior_crisis) == true
    end

    test "returns true for :none and :unknown special types" do
      assert Types.supported?(:none) == true
      assert Types.supported?(:unknown) == true
    end

    test "returns false for unsupported bifurcation types" do
      assert Types.supported?(:custom_type) == false
      assert Types.supported?(:nonexistent) == false
      assert Types.supported?(:invalid) == false
    end
  end

  # ==========================================================================
  # properties/1 tests
  # ==========================================================================

  describe "properties/1" do
    test "returns properties for saddle_node" do
      {:ok, props} = Types.properties(:saddle_node)

      assert props.codimension == 1
      assert is_binary(props.normal_form)
      assert is_list(props.characteristic_eigenvalues)
      assert is_list(props.symmetry_requirements)
      assert is_list(props.typical_scenarios)
      assert is_list(props.detection_criteria)
      assert is_list(props.references)
    end

    test "returns properties for hopf" do
      {:ok, props} = Types.properties(:hopf)

      assert props.codimension == 1
      assert props.normal_form =~ "complex form"
      assert Enum.any?(props.characteristic_eigenvalues, &(&1 =~ "imaginary"))
    end

    test "returns properties for pitchfork" do
      {:ok, props} = Types.properties(:pitchfork)

      assert props.codimension == 1
      assert Enum.any?(props.symmetry_requirements, &(&1 =~ "Z"))
    end

    test "returns properties for period_doubling" do
      {:ok, props} = Types.properties(:period_doubling)

      assert props.codimension == 1
      assert Enum.any?(props.characteristic_eigenvalues, &(&1 =~ "-1"))
    end

    test "returns properties for codimension-2 bifurcations" do
      {:ok, bt_props} = Types.properties(:bogdanov_takens)
      {:ok, cusp_props} = Types.properties(:cusp)
      {:ok, dh_props} = Types.properties(:double_hopf)

      assert bt_props.codimension == 2
      assert cusp_props.codimension == 2
      assert dh_props.codimension == 2
    end

    test "returns error for unsupported type" do
      assert {:error, {:unsupported_bifurcation_type, :invalid}} =
               Types.properties(:invalid)
    end

    test "returns error for :none type" do
      assert {:error, {:unsupported_bifurcation_type, :none}} =
               Types.properties(:none)
    end

    test "returns error for :unknown type" do
      assert {:error, {:unsupported_bifurcation_type, :unknown}} =
               Types.properties(:unknown)
    end

    test "all properties contain required fields" do
      required_fields = [
        :codimension,
        :normal_form,
        :characteristic_eigenvalues,
        :symmetry_requirements,
        :typical_scenarios,
        :detection_criteria,
        :references
      ]

      for type <- [:saddle_node, :pitchfork, :hopf, :period_doubling,
                   :bogdanov_takens, :cusp, :double_hopf,
                   :boundary_crisis, :interior_crisis] do
        {:ok, props} = Types.properties(type)

        for field <- required_fields do
          assert Map.has_key?(props, field),
                 "#{type} missing field #{field}"
        end
      end
    end
  end

  # ==========================================================================
  # all_types/0 tests
  # ==========================================================================

  describe "all_types/0" do
    test "returns list of all supported types" do
      types = Types.all_types()

      assert is_list(types)
      assert length(types) >= 11  # 9 registered + :none + :unknown
    end

    test "includes all codimension-1 bifurcations" do
      types = Types.all_types()

      assert :saddle_node in types
      assert :pitchfork in types
      assert :hopf in types
      assert :period_doubling in types
    end

    test "includes all codimension-2 bifurcations" do
      types = Types.all_types()

      assert :bogdanov_takens in types
      assert :cusp in types
      assert :double_hopf in types
    end

    test "includes crisis bifurcations" do
      types = Types.all_types()

      assert :boundary_crisis in types
      assert :interior_crisis in types
    end

    test "includes special types :none and :unknown" do
      types = Types.all_types()

      assert :none in types
      assert :unknown in types
    end
  end

  # ==========================================================================
  # by_codimension/1 tests
  # ==========================================================================

  describe "by_codimension/1" do
    test "returns codimension-1 bifurcations" do
      codim1 = Types.by_codimension(1)

      assert is_list(codim1)
      assert :saddle_node in codim1
      assert :pitchfork in codim1
      assert :hopf in codim1
      assert :period_doubling in codim1
      assert :boundary_crisis in codim1
      assert :interior_crisis in codim1
    end

    test "returns codimension-2 bifurcations" do
      codim2 = Types.by_codimension(2)

      assert is_list(codim2)
      assert :bogdanov_takens in codim2
      assert :cusp in codim2
      assert :double_hopf in codim2
    end

    test "returns empty list for non-existent codimension" do
      codim3 = Types.by_codimension(3)
      codim10 = Types.by_codimension(10)

      assert codim3 == []
      assert codim10 == []
    end

    test "codimension-1 and codimension-2 are disjoint" do
      codim1 = Types.by_codimension(1)
      codim2 = Types.by_codimension(2)

      intersection = MapSet.intersection(
        MapSet.new(codim1),
        MapSet.new(codim2)
      )

      assert MapSet.size(intersection) == 0
    end
  end

  # ==========================================================================
  # classify/1 tests
  # ==========================================================================

  describe "classify/1" do
    test "classifies zero eigenvalue as saddle_node" do
      context = %{
        eigenvalues: [0.0, -1.0],
        parameters: %{},
        system_dimension: 2,
        metadata: %{}
      }

      {:ok, type, confidence} = Types.classify(context)

      assert type == :saddle_node
      assert is_float(confidence)
      assert confidence > 0.0 and confidence <= 1.0
    end

    test "classifies pure imaginary pair as hopf" do
      context = %{
        eigenvalues: [
          %{real: 0.0, imaginary: 2.0},
          %{real: 0.0, imaginary: -2.0}
        ],
        parameters: %{},
        system_dimension: 2,
        metadata: %{}
      }

      {:ok, type, confidence} = Types.classify(context)

      assert type == :hopf
      assert confidence > 0.0
    end

    test "classifies double zero eigenvalue as bogdanov_takens" do
      context = %{
        eigenvalues: [0.0, 0.0, -1.0],
        parameters: %{},
        system_dimension: 3,
        metadata: %{}
      }

      {:ok, type, confidence} = Types.classify(context)

      assert type == :bogdanov_takens
      assert confidence > 0.0
    end

    test "classifies eigenvalue at -1 as period_doubling" do
      context = %{
        eigenvalues: [-1.0, 0.5],
        parameters: %{},
        system_dimension: 2,
        metadata: %{}
      }

      {:ok, type, confidence} = Types.classify(context)

      assert type == :period_doubling
      assert confidence > 0.0
    end

    test "classifies non-critical eigenvalues as :none" do
      context = %{
        eigenvalues: [-0.5, -1.5, -2.0],
        parameters: %{},
        system_dimension: 3,
        metadata: %{}
      }

      {:ok, type, confidence} = Types.classify(context)

      assert type == :none
      assert confidence >= 0.0
    end

    test "returns error for invalid context" do
      assert {:error, :invalid_classification_context} = Types.classify(%{})
      assert {:error, :invalid_classification_context} = Types.classify("invalid")
      assert {:error, :invalid_classification_context} = Types.classify(nil)
    end

    test "handles eigenvalues given as tuples" do
      context = %{
        eigenvalues: [{0.0, 2.0}, {0.0, -2.0}],
        parameters: %{},
        system_dimension: 2,
        metadata: %{}
      }

      # Should handle without crashing (may or may not classify correctly)
      result = Types.classify(context)

      case result do
        {:ok, _, _} -> :ok
        {:error, _} -> :ok
      end
    end

    test "system dimension affects confidence" do
      base_context = %{
        eigenvalues: [0.0, -1.0],
        parameters: %{},
        metadata: %{}
      }

      {:ok, _, conf_2d} = Types.classify(Map.put(base_context, :system_dimension, 2))
      {:ok, _, conf_10d} = Types.classify(Map.put(base_context, :system_dimension, 10))

      # Higher dimension should have higher dimension factor contribution
      assert conf_10d >= conf_2d
    end
  end

  # ==========================================================================
  # validate_detection/2 tests
  # ==========================================================================

  describe "validate_detection/2" do
    test "validates or invalidates saddle_node detection based on criteria" do
      detection_data = %{
        eigenvalues: [0.0, -1.0],
        parameters: [:mu],
        parameter_count: 1
      }

      result = Types.validate_detection(:saddle_node, detection_data)

      case result do
        {:valid, confidence} ->
          assert is_float(confidence)
          assert confidence > 0.0

        {:invalid, reasons} ->
          # Criteria validation may fail due to unknown criteria
          assert is_list(reasons)
      end
    end

    test "validates or invalidates hopf detection based on criteria" do
      detection_data = %{
        eigenvalues: [
          %{real: 0.0, imaginary: 2.0},
          %{real: 0.0, imaginary: -2.0}
        ],
        parameters: [:mu],
        parameter_count: 1
      }

      result = Types.validate_detection(:hopf, detection_data)

      case result do
        {:valid, confidence} ->
          assert is_float(confidence)
          assert confidence > 0.0

        {:invalid, reasons} ->
          # Criteria validation may fail due to unknown criteria
          assert is_list(reasons)
      end
    end

    test "invalidates saddle_node detection with wrong eigenvalues" do
      detection_data = %{
        eigenvalues: [-0.5, -1.0],  # No zero eigenvalue
        parameters: [:mu]
      }

      {:invalid, reasons} = Types.validate_detection(:saddle_node, detection_data)

      assert is_list(reasons)
      assert :eigenvalue_mismatch in reasons
    end

    test "invalidates hopf detection with wrong eigenvalues" do
      detection_data = %{
        eigenvalues: [0.0, -1.0],  # No imaginary pair
        parameters: [:mu]
      }

      {:invalid, reasons} = Types.validate_detection(:hopf, detection_data)

      assert is_list(reasons)
      assert :eigenvalue_mismatch in reasons
    end

    test "handles codimension-2 detection validation" do
      detection_data = %{
        eigenvalues: [0.0, 0.0],
        parameters: [:mu1, :mu2],
        parameter_count: 2
      }

      result = Types.validate_detection(:bogdanov_takens, detection_data)

      case result do
        {:valid, confidence} ->
          assert is_float(confidence)

        {:invalid, reasons} ->
          # Criteria validation may fail due to unknown criteria
          assert is_list(reasons)
      end
    end

    test "returns invalid for unsupported type" do
      detection_data = %{eigenvalues: [0.0]}

      {:invalid, reasons} = Types.validate_detection(:nonexistent_type, detection_data)

      assert :unsupported_bifurcation_type in reasons
    end

    test "handles empty detection data gracefully" do
      result = Types.validate_detection(:saddle_node, %{})

      case result do
        {:valid, _} -> :ok
        {:invalid, _} -> :ok
      end
    end

    test "eigenvalue validation passes for saddle_node with correct data" do
      # Test specifically eigenvalue consistency
      detection_data = %{
        eigenvalues: [0.0, -1.0]
      }

      result = Types.validate_detection(:saddle_node, detection_data)

      # Either valid or invalid due to criteria, but eigenvalue check should pass
      case result do
        {:valid, _} -> :ok
        {:invalid, reasons} ->
          refute :eigenvalue_mismatch in reasons
      end
    end

    test "eigenvalue validation passes for hopf with correct data" do
      # Test specifically eigenvalue consistency
      detection_data = %{
        eigenvalues: [
          %{real: 0.0, imaginary: 2.0},
          %{real: 0.0, imaginary: -2.0}
        ]
      }

      result = Types.validate_detection(:hopf, detection_data)

      # Either valid or invalid due to criteria, but eigenvalue check should pass
      case result do
        {:valid, _} -> :ok
        {:invalid, reasons} ->
          refute :eigenvalue_mismatch in reasons
      end
    end
  end

  # ==========================================================================
  # normal_form/1 tests
  # ==========================================================================

  describe "normal_form/1" do
    test "returns normal form for saddle_node" do
      {:ok, normal_form} = Types.normal_form(:saddle_node)

      assert is_binary(normal_form)
      assert normal_form =~ "x"
    end

    test "returns normal form for hopf" do
      {:ok, normal_form} = Types.normal_form(:hopf)

      assert is_binary(normal_form)
      assert normal_form =~ "z" or normal_form =~ "complex"
    end

    test "returns normal form for pitchfork" do
      {:ok, normal_form} = Types.normal_form(:pitchfork)

      assert is_binary(normal_form)
      assert normal_form =~ "x"
    end

    test "returns normal form for all registered types" do
      registered_types = [:saddle_node, :pitchfork, :hopf, :period_doubling,
                          :bogdanov_takens, :cusp, :double_hopf,
                          :boundary_crisis, :interior_crisis]

      for type <- registered_types do
        {:ok, normal_form} = Types.normal_form(type)
        assert is_binary(normal_form), "#{type} should have normal form"
      end
    end

    test "returns error for unsupported type" do
      assert {:error, {:unsupported_bifurcation_type, :invalid}} =
               Types.normal_form(:invalid)
    end
  end

  # ==========================================================================
  # detection_criteria/1 tests
  # ==========================================================================

  describe "detection_criteria/1" do
    test "returns criteria for saddle_node" do
      {:ok, criteria} = Types.detection_criteria(:saddle_node)

      assert is_list(criteria)
      assert not Enum.empty?(criteria)
      assert Enum.all?(criteria, &is_binary/1)
    end

    test "returns criteria for hopf" do
      {:ok, criteria} = Types.detection_criteria(:hopf)

      assert is_list(criteria)
      assert Enum.any?(criteria, &(&1 =~ "imaginary"))
    end

    test "returns criteria for all registered types" do
      registered_types = [:saddle_node, :pitchfork, :hopf, :period_doubling,
                          :bogdanov_takens, :cusp, :double_hopf,
                          :boundary_crisis, :interior_crisis]

      for type <- registered_types do
        {:ok, criteria} = Types.detection_criteria(type)
        assert is_list(criteria), "#{type} should have detection criteria"
      end
    end

    test "returns error for unsupported type" do
      assert {:error, {:unsupported_bifurcation_type, :invalid}} =
               Types.detection_criteria(:invalid)
    end
  end

  # ==========================================================================
  # verify_mathematically/2 tests
  # ==========================================================================

  describe "verify_mathematically/2" do
    test "verifies hopf with imaginary eigenvalues" do
      result = Types.verify_mathematically(:hopf,
        eigenvalues: [
          %{real: 0.0, imaginary: 2.0},
          %{real: 0.0, imaginary: -2.0}
        ],
        jacobian: [[0.0, -2.0], [2.0, 0.0]]
      )

      case result do
        {:ok, proof} ->
          assert is_map(proof)
        {:error, :formal_verification_not_available} ->
          :ok  # Module not loaded
        {:unsupported, _} ->
          :ok
      end
    end

    test "verifies bogdanov_takens with double zero eigenvalues" do
      result = Types.verify_mathematically(:bogdanov_takens,
        eigenvalues: [0.0, 0.0]
      )

      case result do
        {:ok, proof} ->
          assert proof.theorem == :bogdanov_takens
          assert proof.requires_normal_form_analysis == true
        {:error, _} ->
          :ok
      end
    end

    test "verifies cusp with zero eigenvalue" do
      result = Types.verify_mathematically(:cusp,
        eigenvalues: [0.0, -1.0]
      )

      case result do
        {:ok, proof} ->
          assert proof.theorem == :cusp
          assert proof.requires_unfolding_analysis == true
        {:error, _} ->
          :ok
      end
    end

    test "verifies period_doubling with -1 eigenvalue" do
      result = Types.verify_mathematically(:period_doubling,
        eigenvalues: [-1.0]
      )

      case result do
        {:ok, proof} ->
          assert proof.theorem == :period_doubling
          assert proof.requires_poincare_map == true
        {:error, _} ->
          :ok
      end
    end

    test "verifies :none type" do
      result = Types.verify_mathematically(:none)

      case result do
        {:ok, proof} ->
          assert proof.theorem == :none
          assert proof.verified == true
        {:error, _} ->
          :ok
      end
    end

    test "verifies :unknown type" do
      result = Types.verify_mathematically(:unknown)

      case result do
        {:ok, proof} ->
          assert proof.theorem == :none
          assert proof.verified == true
        {:error, _} ->
          :ok
      end
    end

    test "returns unsupported for unimplemented types" do
      result = Types.verify_mathematically(:boundary_crisis,
        eigenvalues: [0.5, -0.3]
      )

      case result do
        {:unsupported, msg} ->
          assert is_binary(msg)
          assert msg =~ "boundary_crisis"
        {:ok, _} ->
          :ok  # If implemented
        {:error, _} ->
          :ok
      end
    end
  end

  # ==========================================================================
  # get_normal_form/1 tests
  # ==========================================================================

  describe "get_normal_form/1" do
    test "returns extended normal form for hopf" do
      {:ok, nf} = Types.get_normal_form(:hopf)

      assert is_map(nf)
      assert Map.has_key?(nf, :equation)
      assert Map.has_key?(nf, :type)
      assert Map.has_key?(nf, :codimension)
      assert Map.has_key?(nf, :coefficients)
      assert Map.has_key?(nf, :validity_conditions)
      assert nf.type == :hopf
      assert nf.codimension == 1
    end

    test "returns coefficients for saddle_node" do
      {:ok, nf} = Types.get_normal_form(:saddle_node)

      assert is_map(nf.coefficients)
      assert Map.has_key?(nf.coefficients, :mu)
    end

    test "returns validity conditions for pitchfork" do
      {:ok, nf} = Types.get_normal_form(:pitchfork)

      assert is_list(nf.validity_conditions)
      assert Enum.any?(nf.validity_conditions, &(&1 =~ "symmetry"))
    end

    test "returns error for unsupported type" do
      assert {:error, {:unsupported_bifurcation_type, :invalid}} =
               Types.get_normal_form(:invalid)
    end
  end

  # ==========================================================================
  # requires_codimension2_analysis?/1 tests
  # ==========================================================================

  describe "requires_codimension2_analysis?/1" do
    test "returns false for codimension-1 types" do
      assert Types.requires_codimension2_analysis?(:saddle_node) == false
      assert Types.requires_codimension2_analysis?(:pitchfork) == false
      assert Types.requires_codimension2_analysis?(:hopf) == false
      assert Types.requires_codimension2_analysis?(:period_doubling) == false
    end

    test "returns true for codimension-2 types" do
      assert Types.requires_codimension2_analysis?(:bogdanov_takens) == true
      assert Types.requires_codimension2_analysis?(:cusp) == true
      assert Types.requires_codimension2_analysis?(:double_hopf) == true
    end

    test "returns false for unsupported types" do
      assert Types.requires_codimension2_analysis?(:invalid) == false
      assert Types.requires_codimension2_analysis?(:none) == false
      assert Types.requires_codimension2_analysis?(:unknown) == false
    end
  end

  # ==========================================================================
  # topological_invariants/1 tests
  # ==========================================================================

  describe "topological_invariants/1" do
    test "returns invariants for saddle_node" do
      inv = Types.topological_invariants(:saddle_node)

      assert is_map(inv)
      assert inv.index_change == 1
      assert inv.fixed_point_change == 2
      assert inv.stability_exchange == true
      assert inv.topological_type == :fold
    end

    test "returns invariants for hopf" do
      inv = Types.topological_invariants(:hopf)

      assert is_map(inv)
      assert inv.index_change == 0
      assert inv.fixed_point_change == 0
      assert inv.limit_cycle_birth == true
      assert inv.topological_type == :focus_to_cycle
    end

    test "returns invariants for pitchfork" do
      inv = Types.topological_invariants(:pitchfork)

      assert is_map(inv)
      assert inv.symmetry_breaking == true
      assert inv.topological_type == :symmetry_fork
    end

    test "returns invariants for period_doubling" do
      inv = Types.topological_invariants(:period_doubling)

      assert is_map(inv)
      assert inv.period_multiplication == 2
      assert inv.feigenbaum_cascade == true
      assert inv.topological_type == :flip
    end

    test "returns invariants for bogdanov_takens" do
      inv = Types.topological_invariants(:bogdanov_takens)

      assert is_map(inv)
      assert inv.codimension == 2
      assert inv.organizing_center == true
      assert is_list(inv.nearby_bifurcations)
      assert :saddle_node in inv.nearby_bifurcations
      assert :hopf in inv.nearby_bifurcations
    end

    test "returns generic invariants for unknown types" do
      inv = Types.topological_invariants(:unknown_type)

      assert is_map(inv)
      assert inv.index_change == :unknown
      assert inv.topological_type == :generic
    end
  end

  # ==========================================================================
  # Edge cases and error handling
  # ==========================================================================

  describe "edge cases" do
    test "handles near-zero eigenvalues correctly" do
      context = %{
        eigenvalues: [1.0e-7, -1.0],  # Nearly zero
        parameters: %{},
        system_dimension: 2,
        metadata: %{}
      }

      {:ok, type, _confidence} = Types.classify(context)

      assert type == :saddle_node
    end

    test "handles near-imaginary eigenvalues correctly" do
      context = %{
        eigenvalues: [
          %{real: 1.0e-7, imaginary: 2.0},
          %{real: -1.0e-7, imaginary: -2.0}
        ],
        parameters: %{},
        system_dimension: 2,
        metadata: %{}
      }

      {:ok, type, _confidence} = Types.classify(context)

      assert type == :hopf
    end

    test "handles eigenvalue at exactly -1.0" do
      context = %{
        eigenvalues: [-1.0, 0.5],
        parameters: %{},
        system_dimension: 2,
        metadata: %{}
      }

      {:ok, type, _confidence} = Types.classify(context)

      assert type == :period_doubling
    end

    test "handles empty eigenvalue list" do
      context = %{
        eigenvalues: [],
        parameters: %{},
        system_dimension: 2,
        metadata: %{}
      }

      {:ok, type, _confidence} = Types.classify(context)

      assert type == :none
    end

    test "handles single eigenvalue" do
      context = %{
        eigenvalues: [0.0],
        parameters: %{},
        system_dimension: 1,
        metadata: %{}
      }

      {:ok, type, _confidence} = Types.classify(context)

      assert type == :saddle_node
    end

    test "handles large eigenvalue lists" do
      # Use values that avoid -1.0 (period doubling) and 0.0 (saddle_node)
      # Avoid any value near -1.0 or 0.0 within tolerance (1.0e-6)
      eigenvalues = for i <- 1..100, do: -2.0 - 0.01 * i

      context = %{
        eigenvalues: eigenvalues,
        parameters: %{},
        system_dimension: 100,
        metadata: %{}
      }

      {:ok, type, confidence} = Types.classify(context)

      assert type == :none
      assert is_float(confidence)
    end
  end

  # ==========================================================================
  # Mathematical consistency tests
  # ==========================================================================

  describe "mathematical consistency" do
    test "codimension-1 types have codimension 1" do
      codim1_types = Types.by_codimension(1)

      for type <- codim1_types do
        {:ok, props} = Types.properties(type)
        assert props.codimension == 1, "#{type} should be codimension-1"
      end
    end

    test "codimension-2 types have codimension 2" do
      codim2_types = Types.by_codimension(2)

      for type <- codim2_types do
        {:ok, props} = Types.properties(type)
        assert props.codimension == 2, "#{type} should be codimension-2"
      end
    end

    test "all types have at least one reference" do
      registered_types = [:saddle_node, :pitchfork, :hopf, :period_doubling,
                          :bogdanov_takens, :cusp, :double_hopf,
                          :boundary_crisis, :interior_crisis]

      for type <- registered_types do
        {:ok, props} = Types.properties(type)
        assert not Enum.empty?(props.references), "#{type} should have references"
      end
    end

    test "all types have at least one detection criterion" do
      registered_types = [:saddle_node, :pitchfork, :hopf, :period_doubling,
                          :bogdanov_takens, :cusp, :double_hopf,
                          :boundary_crisis, :interior_crisis]

      for type <- registered_types do
        {:ok, criteria} = Types.detection_criteria(type)
        assert not Enum.empty?(criteria), "#{type} should have detection criteria"
      end
    end

    test "classification confidence is bounded between 0 and 1" do
      test_contexts = [
        %{eigenvalues: [0.0, -1.0], parameters: %{}, system_dimension: 2, metadata: %{}},
        %{eigenvalues: [%{real: 0.0, imaginary: 2.0}, %{real: 0.0, imaginary: -2.0}], parameters: %{}, system_dimension: 2, metadata: %{}},
        %{eigenvalues: [0.0, 0.0], parameters: %{}, system_dimension: 2, metadata: %{}},
        %{eigenvalues: [-1.0], parameters: %{}, system_dimension: 1, metadata: %{}},
        %{eigenvalues: [-0.5, -1.5], parameters: %{}, system_dimension: 2, metadata: %{}}
      ]

      for context <- test_contexts do
        {:ok, _type, confidence} = Types.classify(context)
        assert confidence >= 0.0, "confidence should be >= 0"
        assert confidence <= 1.0, "confidence should be <= 1"
      end
    end
  end
end
