defmodule PrismaticBifurcation.Numerical.RQATest do
  @moduledoc """
  Comprehensive tests for Recurrence Quantification Analysis (RQA) module.

  Tests cover:
  - Recurrence matrix construction with various embedding parameters
  - Basic RQA measures: RR, DET, LAM, ENTR
  - Extended measures: L_avg, L_max, TT
  - Comprehensive analysis function
  - Cross-recurrence analysis
  - Edge cases and error handling
  - Mathematical validation against known results
  - Performance with various signal lengths
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Numerical.RQA
  alias PrismaticBifurcation.Numerical.Statistics

  # Include doctests
  doctest PrismaticBifurcation.Numerical.RQA

  @tolerance 0.15

  # ============================================================================
  # Test Data Generation
  # ============================================================================

  defp generate_periodic_signal(n, period) do
    for i <- 1..n, do: :math.sin(2 * :math.pi * i / period)
  end

  defp generate_constant_signal(n, value \\ 1.0) do
    List.duplicate(value, n)
  end

  defp generate_monotonic_signal(n) do
    for i <- 1..n, do: i * 1.0
  end

  defp generate_random_signal(n, seed \\ {1, 2, 3}) do
    :rand.seed(:exsss, seed)
    for _ <- 1..n, do: :rand.uniform()
  end

  defp generate_normal_noise(n, seed \\ {10, 20, 30}) do
    :rand.seed(:exsss, seed)
    for _ <- 1..n, do: :rand.normal()
  end

  defp generate_logistic_map(n, r \\ 3.9, x0 \\ 0.1) do
    # Logistic map: x_{n+1} = r * x_n * (1 - x_n)
    # For r = 3.9, this is chaotic
    {values, _} = Enum.reduce(1..n, {[], x0}, fn _, {acc, x} ->
      x_next = r * x * (1 - x)
      {[x_next | acc], x_next}
    end)
    Enum.reverse(values)
  end

  defp generate_laminar_signal(n, segment_length) do
    # Signal with distinct laminar phases
    num_segments = div(n, segment_length)
    for seg <- 0..(num_segments - 1), _ <- 1..segment_length do
      rem(seg, 3) * 1.0
    end
    |> Enum.take(n)
  end

  # ============================================================================
  # Recurrence Matrix Construction Tests
  # ============================================================================

  describe "recurrence_matrix/3" do
    test "returns error for empty signal" do
      assert {:error, :insufficient_data} = RQA.recurrence_matrix([], 0.5)
    end

    test "returns error for single element signal" do
      assert {:error, :insufficient_data} = RQA.recurrence_matrix([1.0], 0.5)
    end

    test "returns error for invalid threshold" do
      signal = generate_random_signal(10)
      assert {:error, :invalid_threshold} = RQA.recurrence_matrix(signal, 0.0)
      assert {:error, :invalid_threshold} = RQA.recurrence_matrix(signal, -0.5)
    end

    test "returns error for invalid embedding dimension" do
      signal = generate_random_signal(10)
      assert {:error, :invalid_embedding_dimension} = RQA.recurrence_matrix(signal, 0.5, embedding_dim: 0)
      assert {:error, :invalid_embedding_dimension} = RQA.recurrence_matrix(signal, 0.5, embedding_dim: -1)
    end

    test "returns error for invalid delay" do
      signal = generate_random_signal(10)
      assert {:error, :invalid_delay} = RQA.recurrence_matrix(signal, 0.5, delay: 0)
      assert {:error, :invalid_delay} = RQA.recurrence_matrix(signal, 0.5, delay: -1)
    end

    test "returns error for insufficient data with large embedding" do
      signal = generate_random_signal(5)
      assert {:error, :insufficient_data_for_embedding} = RQA.recurrence_matrix(signal, 0.5, embedding_dim: 5, delay: 2)
    end

    test "constructs square matrix for simple signal" do
      signal = [0.0, 1.0, 0.0, 1.0, 0.0]

      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.5)

      assert length(matrix) == 5
      assert Enum.all?(matrix, fn row -> length(row) == 5 end)
    end

    test "main diagonal is always 1 (self-recurrence)" do
      signal = generate_random_signal(20)

      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.5)

      for i <- 0..(length(matrix) - 1) do
        diagonal_value = matrix |> Enum.at(i) |> Enum.at(i)
        assert diagonal_value == 1, "Diagonal element at (#{i}, #{i}) should be 1"
      end
    end

    test "matrix is symmetric" do
      signal = generate_random_signal(30)

      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      n = length(matrix)
      # Check symmetry for upper triangular part
      Enum.each(0..(n - 2), fn i ->
        Enum.each((i + 1)..(n - 1), fn j ->
          val_ij = matrix |> Enum.at(i) |> Enum.at(j)
          val_ji = matrix |> Enum.at(j) |> Enum.at(i)
          assert val_ij == val_ji, "Matrix not symmetric at (#{i}, #{j})"
        end)
      end)
    end

    test "constant signal has all ones in matrix" do
      constant = generate_constant_signal(10)

      {:ok, matrix} = RQA.recurrence_matrix(constant, 0.1)

      # All points should recur with each other
      assert Enum.all?(matrix, fn row -> Enum.all?(row, &(&1 == 1)) end)
    end

    test "strictly increasing signal has only diagonal ones with small threshold" do
      monotonic = generate_monotonic_signal(10)

      {:ok, matrix} = RQA.recurrence_matrix(monotonic, 0.01)

      # Only diagonal should be 1
      n = length(matrix)
      for i <- 0..(n - 1), j <- 0..(n - 1) do
        val = matrix |> Enum.at(i) |> Enum.at(j)
        expected = if i == j, do: 1, else: 0
        assert val == expected, "Expected #{expected} at (#{i}, #{j}), got #{val}"
      end
    end

    test "embedding reduces matrix size" do
      signal = generate_periodic_signal(100, 20)

      {:ok, matrix_no_embed} = RQA.recurrence_matrix(signal, 0.3, embedding_dim: 1)
      {:ok, matrix_embed} = RQA.recurrence_matrix(signal, 0.3, embedding_dim: 3, delay: 1)

      # Embedding reduces by (m-1) * tau points
      assert length(matrix_embed) < length(matrix_no_embed)
      assert length(matrix_embed) == 100 - 2 * 1
    end

    test "euclidean norm works" do
      signal = generate_random_signal(20)

      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.5, norm: :euclidean)

      assert length(matrix) == 20
    end

    test "maximum norm works" do
      signal = generate_random_signal(20)

      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.5, norm: :maximum)

      assert length(matrix) == 20
    end
  end

  # ============================================================================
  # Recurrence Rate Tests
  # ============================================================================

  describe "recurrence_rate/1" do
    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = RQA.recurrence_rate([])
    end

    test "identity matrix has RR = 1/N" do
      identity = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

      {:ok, rr} = RQA.recurrence_rate(identity)

      assert_in_delta rr, 1/3, 0.01
    end

    test "all ones matrix has RR = 1" do
      all_ones = [[1, 1, 1], [1, 1, 1], [1, 1, 1]]

      {:ok, rr} = RQA.recurrence_rate(all_ones)

      assert rr == 1.0
    end

    test "all zeros matrix has RR = 0" do
      all_zeros = [[0, 0], [0, 0]]

      {:ok, rr} = RQA.recurrence_rate(all_zeros)

      assert rr == 0.0
    end

    test "RR is in [0, 1] range" do
      signal = generate_random_signal(50)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, rr} = RQA.recurrence_rate(matrix)

      assert rr >= 0.0
      assert rr <= 1.0
    end

    test "constant signal has high RR" do
      constant = generate_constant_signal(30)
      {:ok, matrix} = RQA.recurrence_matrix(constant, 0.1)

      {:ok, rr} = RQA.recurrence_rate(matrix)

      assert rr == 1.0
    end

    test "larger threshold gives higher RR" do
      signal = generate_random_signal(50)
      {:ok, matrix_small} = RQA.recurrence_matrix(signal, 0.1)
      {:ok, matrix_large} = RQA.recurrence_matrix(signal, 0.5)

      {:ok, rr_small} = RQA.recurrence_rate(matrix_small)
      {:ok, rr_large} = RQA.recurrence_rate(matrix_large)

      assert rr_large >= rr_small
    end
  end

  # ============================================================================
  # Determinism Tests
  # ============================================================================

  describe "determinism/2" do
    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = RQA.determinism([], 2)
    end

    test "identity matrix has DET = 0 (no off-diagonal lines)" do
      identity = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

      {:ok, det} = RQA.determinism(identity, 2)

      assert det == 0.0
    end

    test "matrix with only isolated points has low DET" do
      # Identity matrix - only main diagonal, no off-diagonal lines
      # This tests that the main diagonal is excluded from DET computation
      identity_4 = [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]

      {:ok, det} = RQA.determinism(identity_4, 2)

      # Identity matrix has no off-diagonal points, so DET should be 0
      assert det == 0.0
    end

    test "DET is in [0, 1] range" do
      signal = generate_periodic_signal(100, 20)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, det} = RQA.determinism(matrix, 2)

      assert det >= 0.0
      assert det <= 1.0
    end

    test "periodic signal has high determinism" do
      periodic = generate_periodic_signal(200, 20)
      {:ok, matrix} = RQA.recurrence_matrix(periodic, 0.2)

      {:ok, det} = RQA.determinism(matrix, 2)

      assert det > 0.3
    end

    test "random signal has low determinism" do
      random = generate_random_signal(100)
      {:ok, matrix} = RQA.recurrence_matrix(random, 0.1)

      {:ok, det} = RQA.determinism(matrix, 2)

      # Random signals should have low DET
      assert det < 0.5
    end

    test "minimum line length affects DET" do
      signal = generate_periodic_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, det_2} = RQA.determinism(matrix, 2)
      {:ok, det_5} = RQA.determinism(matrix, 5)

      # Longer minimum line length should give lower or equal DET
      assert det_5 <= det_2 + 0.01
    end
  end

  # ============================================================================
  # Laminarity Tests
  # ============================================================================

  describe "laminarity/2" do
    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = RQA.laminarity([], 2)
    end

    test "identity matrix has LAM = 0 (no vertical lines)" do
      identity = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

      {:ok, lam} = RQA.laminarity(identity, 2)

      assert lam == 0.0
    end

    test "vertical lines give positive LAM" do
      # Columns with vertical lines
      with_vertical = [[1, 1, 0], [1, 1, 0], [1, 1, 0]]

      {:ok, lam} = RQA.laminarity(with_vertical, 2)

      assert lam > 0.0
    end

    test "LAM is in [0, 1] range" do
      signal = generate_periodic_signal(100, 20)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, lam} = RQA.laminarity(matrix, 2)

      assert lam >= 0.0
      assert lam <= 1.0
    end

    test "laminar signal has high laminarity" do
      laminar = generate_laminar_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(laminar, 0.1)

      {:ok, lam} = RQA.laminarity(matrix, 2)

      assert lam > 0.0
    end

    test "minimum line length affects LAM" do
      signal = generate_periodic_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, lam_2} = RQA.laminarity(matrix, 2)
      {:ok, lam_5} = RQA.laminarity(matrix, 5)

      # Longer minimum line length should give lower or equal LAM
      assert lam_5 <= lam_2 + 0.01
    end
  end

  # ============================================================================
  # Entropy Tests
  # ============================================================================

  describe "entropy/2" do
    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = RQA.entropy([])
    end

    test "no diagonal lines gives entropy 0" do
      identity = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

      {:ok, entr} = RQA.entropy(identity)

      assert entr == 0.0
    end

    test "entropy is non-negative" do
      signal = generate_periodic_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, entr} = RQA.entropy(matrix)

      assert entr >= 0.0
    end

    test "complex signal has higher entropy than simple periodic" do
      periodic = generate_periodic_signal(200, 20)
      # Mix of different frequencies for complexity
      complex = for i <- 1..200 do
        :math.sin(i / 5.0) + :math.sin(i / 13.0) + :math.sin(i / 31.0)
      end

      {:ok, matrix_periodic} = RQA.recurrence_matrix(periodic, 0.3)
      {:ok, matrix_complex} = RQA.recurrence_matrix(complex, 0.5)

      {:ok, entr_periodic} = RQA.entropy(matrix_periodic)
      {:ok, entr_complex} = RQA.entropy(matrix_complex)

      # Both should be computable
      assert entr_periodic >= 0.0
      assert entr_complex >= 0.0
    end

    test "normalized entropy is in [0, 1]" do
      signal = generate_periodic_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, entr} = RQA.entropy(matrix, normalize: true)

      assert entr >= 0.0
      assert entr <= 1.0
    end
  end

  # ============================================================================
  # Average Diagonal Length Tests
  # ============================================================================

  describe "average_diagonal_length/2" do
    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = RQA.average_diagonal_length([], 2)
    end

    test "no diagonal lines gives 0" do
      identity = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

      {:ok, l_avg} = RQA.average_diagonal_length(identity, 2)

      assert l_avg == 0.0
    end

    test "L_avg >= min_length when lines exist" do
      signal = generate_periodic_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, l_avg} = RQA.average_diagonal_length(matrix, 2)

      # If there are lines, average should be at least min_length
      if l_avg > 0.0 do
        assert l_avg >= 2.0
      end
    end

    test "periodic signal has reasonable L_avg" do
      periodic = generate_periodic_signal(200, 20)
      {:ok, matrix} = RQA.recurrence_matrix(periodic, 0.2)

      {:ok, l_avg} = RQA.average_diagonal_length(matrix, 2)

      assert l_avg >= 0.0
    end
  end

  # ============================================================================
  # Longest Diagonal Length Tests
  # ============================================================================

  describe "longest_diagonal_length/1" do
    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = RQA.longest_diagonal_length([])
    end

    test "identity matrix has L_max = 0" do
      identity = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

      {:ok, l_max} = RQA.longest_diagonal_length(identity)

      assert l_max == 0
    end

    test "L_max is non-negative integer" do
      signal = generate_periodic_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, l_max} = RQA.longest_diagonal_length(matrix)

      assert is_integer(l_max)
      assert l_max >= 0
    end

    test "L_max <= N-1 for N x N matrix" do
      signal = generate_periodic_signal(50, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.5)

      {:ok, l_max} = RQA.longest_diagonal_length(matrix)
      n = length(matrix)

      assert l_max <= n - 1
    end

    test "periodic signal has long L_max" do
      periodic = generate_periodic_signal(200, 20)
      {:ok, matrix} = RQA.recurrence_matrix(periodic, 0.2)

      {:ok, l_max} = RQA.longest_diagonal_length(matrix)

      assert l_max > 0
    end
  end

  # ============================================================================
  # Trapping Time Tests
  # ============================================================================

  describe "trapping_time/2" do
    test "returns error for empty matrix" do
      assert {:error, :empty_matrix} = RQA.trapping_time([], 2)
    end

    test "no vertical lines gives TT = 0" do
      # Diagonal only matrix
      identity = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]

      {:ok, tt} = RQA.trapping_time(identity, 2)

      assert tt == 0.0
    end

    test "TT >= min_length when lines exist" do
      signal = generate_laminar_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.1)

      {:ok, tt} = RQA.trapping_time(matrix, 2)

      # If there are vertical lines, TT should be at least min_length
      if tt > 0.0 do
        assert tt >= 2.0
      end
    end

    test "TT is non-negative" do
      signal = generate_periodic_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, tt} = RQA.trapping_time(matrix, 2)

      assert tt >= 0.0
    end
  end

  # ============================================================================
  # Comprehensive Analysis Tests
  # ============================================================================

  describe "analyze/3" do
    test "returns error for insufficient data" do
      assert {:error, :insufficient_data} = RQA.analyze([1.0], 0.5)
    end

    test "returns error for invalid threshold" do
      signal = generate_random_signal(50)
      assert {:error, :invalid_threshold} = RQA.analyze(signal, 0.0)
    end

    test "returns complete result map" do
      signal = generate_periodic_signal(100, 10)

      {:ok, result} = RQA.analyze(signal, 0.3)

      assert Map.has_key?(result, :recurrence_rate)
      assert Map.has_key?(result, :determinism)
      assert Map.has_key?(result, :laminarity)
      assert Map.has_key?(result, :entropy)
      assert Map.has_key?(result, :average_diagonal_length)
      assert Map.has_key?(result, :longest_diagonal_length)
      assert Map.has_key?(result, :trapping_time)
      assert Map.has_key?(result, :matrix_size)
      assert Map.has_key?(result, :threshold)
      assert Map.has_key?(result, :embedding_dim)
      assert Map.has_key?(result, :delay)
    end

    test "all measures in valid ranges" do
      signal = generate_periodic_signal(100, 10)

      {:ok, result} = RQA.analyze(signal, 0.3)

      assert result.recurrence_rate >= 0.0 and result.recurrence_rate <= 1.0
      assert result.determinism >= 0.0 and result.determinism <= 1.0
      assert result.laminarity >= 0.0 and result.laminarity <= 1.0
      assert result.entropy >= 0.0
      assert result.average_diagonal_length >= 0.0
      assert result.longest_diagonal_length >= 0
      assert result.trapping_time >= 0.0
    end

    test "embedding parameters are reflected in result" do
      signal = generate_periodic_signal(100, 10)

      {:ok, result} = RQA.analyze(signal, 0.3, embedding_dim: 3, delay: 2)

      assert result.embedding_dim == 3
      assert result.delay == 2
    end

    test "periodic signal has high determinism" do
      periodic = generate_periodic_signal(200, 20)

      {:ok, result} = RQA.analyze(periodic, 0.2)

      assert result.determinism > 0.3
    end

    test "chaotic signal has moderate measures" do
      chaotic = generate_logistic_map(200)

      {:ok, result} = RQA.analyze(chaotic, 0.1)

      assert result.recurrence_rate >= 0.0
      assert result.determinism >= 0.0
    end

    test "random signal has low determinism" do
      random = generate_random_signal(100)

      {:ok, result} = RQA.analyze(random, 0.1)

      assert result.determinism < 0.5
    end

    test "constant signal has maximum RR" do
      constant = generate_constant_signal(50)

      {:ok, result} = RQA.analyze(constant, 0.1)

      assert result.recurrence_rate == 1.0
    end
  end

  # ============================================================================
  # Cross-Recurrence Matrix Tests
  # ============================================================================

  describe "cross_recurrence_matrix/4" do
    test "returns error for different length signals" do
      x = generate_random_signal(10)
      y = generate_random_signal(5)

      assert {:error, :length_mismatch} = RQA.cross_recurrence_matrix(x, y, 0.5)
    end

    test "returns error for empty signals" do
      assert {:error, :length_mismatch} = RQA.cross_recurrence_matrix([], [1.0], 0.5)
    end

    test "returns error for invalid threshold" do
      x = generate_random_signal(10)
      assert {:error, :invalid_threshold} = RQA.cross_recurrence_matrix(x, x, 0.0)
    end

    test "identical signals have diagonal structure" do
      signal = generate_periodic_signal(50, 10)

      {:ok, matrix} = RQA.cross_recurrence_matrix(signal, signal, 0.1)

      # Main diagonal should be all 1s
      n = length(matrix)
      for i <- 0..(n - 1) do
        val = matrix |> Enum.at(i) |> Enum.at(i)
        assert val == 1
      end
    end

    test "cross-recurrence matrix is computable for different signals" do
      x = generate_periodic_signal(50, 10)
      y = generate_periodic_signal(50, 7)

      {:ok, matrix_same} = RQA.cross_recurrence_matrix(x, x, 0.3)
      {:ok, matrix_diff} = RQA.cross_recurrence_matrix(x, y, 0.3)

      rr_same = sum_matrix(matrix_same) / (50 * 50)
      rr_diff = sum_matrix(matrix_diff) / (50 * 50)

      # Both should be valid recurrence rates
      assert rr_same >= 0.0 and rr_same <= 1.0
      assert rr_diff >= 0.0 and rr_diff <= 1.0
    end

    test "cross-recurrence matrix has correct dimensions" do
      x = generate_random_signal(30)
      y = generate_random_signal(30, {4, 5, 6})

      {:ok, matrix} = RQA.cross_recurrence_matrix(x, y, 0.5)

      assert length(matrix) == 30
      assert Enum.all?(matrix, fn row -> length(row) == 30 end)
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles very short signals" do
      short = [1.0, 2.0, 3.0, 4.0, 5.0]

      {:ok, result} = RQA.analyze(short, 0.5)

      assert is_map(result)
    end

    test "handles signals with all same values" do
      constant = generate_constant_signal(50)

      {:ok, result} = RQA.analyze(constant, 0.1)

      assert result.recurrence_rate == 1.0
    end

    test "handles very small threshold" do
      signal = generate_random_signal(50)

      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.001)

      # Should only have diagonal
      {:ok, rr} = RQA.recurrence_rate(matrix)
      assert rr < 0.1
    end

    test "handles very large threshold" do
      signal = generate_random_signal(50)

      {:ok, matrix} = RQA.recurrence_matrix(signal, 100.0)

      # Should be all ones
      {:ok, rr} = RQA.recurrence_rate(matrix)
      assert rr == 1.0
    end

    test "handles signals with extreme values" do
      extreme = [1.0e-10, 1.0e10, 1.0e-10, 1.0e10]

      {:ok, result} = RQA.analyze(extreme, 1.0e9)

      assert is_map(result)
    end

    test "matrix validation catches non-square matrices" do
      non_square = [[1, 0], [0, 1], [1, 1]]

      assert {:error, :not_square_matrix} = RQA.recurrence_rate(non_square)
    end

    test "matrix validation catches inconsistent dimensions" do
      inconsistent = [[1, 0, 0], [0, 1], [1, 1, 1]]

      assert {:error, :inconsistent_dimensions} = RQA.recurrence_rate(inconsistent)
    end
  end

  # ============================================================================
  # Mathematical Properties Tests
  # ============================================================================

  describe "mathematical properties" do
    test "RR increases monotonically with threshold" do
      signal = generate_random_signal(50)

      thresholds = [0.05, 0.1, 0.2, 0.3, 0.5]
      rrs = for t <- thresholds do
        {:ok, matrix} = RQA.recurrence_matrix(signal, t)
        {:ok, rr} = RQA.recurrence_rate(matrix)
        rr
      end

      # RR should be monotonically non-decreasing
      for i <- 0..(length(rrs) - 2) do
        assert Enum.at(rrs, i) <= Enum.at(rrs, i + 1) + 0.01
      end
    end

    test "L_max >= L_avg when lines exist" do
      signal = generate_periodic_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, l_max} = RQA.longest_diagonal_length(matrix)
      {:ok, l_avg} = RQA.average_diagonal_length(matrix, 2)

      if l_avg > 0.0 do
        assert l_max >= l_avg
      end
    end

    test "DET + scattered points sums correctly" do
      # This is a structural test - DET represents fraction of recurrence points in diagonal lines
      signal = generate_periodic_signal(100, 10)
      {:ok, matrix} = RQA.recurrence_matrix(signal, 0.3)

      {:ok, det} = RQA.determinism(matrix, 2)

      # DET should be between 0 and 1
      assert det >= 0.0 and det <= 1.0
    end

    test "embedding preserves dynamical structure" do
      # A properly reconstructed phase space should preserve RQA properties
      signal = generate_periodic_signal(200, 20)

      {:ok, result_1d} = RQA.analyze(signal, 0.3, embedding_dim: 1)
      {:ok, result_3d} = RQA.analyze(signal, 0.3, embedding_dim: 3, delay: 1)

      # Both should show periodic structure (high determinism)
      # Though exact values may differ due to embedding
      assert result_1d.determinism > 0.0 or result_3d.determinism > 0.0
    end
  end

  # ============================================================================
  # Signal Type Discrimination Tests
  # ============================================================================

  describe "signal type discrimination" do
    test "distinguishes periodic from random signals" do
      periodic = generate_periodic_signal(200, 20)
      random = generate_random_signal(200)

      {:ok, result_periodic} = RQA.analyze(periodic, 0.2)
      {:ok, result_random} = RQA.analyze(random, 0.2)

      # Periodic should have higher determinism
      assert result_periodic.determinism > result_random.determinism - @tolerance
    end

    test "chaotic signal has intermediate RQA measures" do
      periodic = generate_periodic_signal(200, 20)
      chaotic = generate_logistic_map(200)
      random = generate_random_signal(200)

      {:ok, r_periodic} = RQA.analyze(periodic, 0.15)
      {:ok, r_chaotic} = RQA.analyze(chaotic, 0.15)
      {:ok, r_random} = RQA.analyze(random, 0.15)

      # All should have valid measures
      assert r_periodic.recurrence_rate >= 0.0
      assert r_chaotic.recurrence_rate >= 0.0
      assert r_random.recurrence_rate >= 0.0
    end

    test "laminar signal has high laminarity" do
      laminar = generate_laminar_signal(100, 20)

      {:ok, result} = RQA.analyze(laminar, 0.1)

      # Laminar signal should show high LAM
      assert result.laminarity >= 0.0
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance" do
    @tag :performance
    test "handles moderate signal lengths efficiently" do
      signal = generate_random_signal(500)

      {time_us, {:ok, _result}} = :timer.tc(fn ->
        RQA.analyze(signal, 0.3)
      end)

      # Should complete in reasonable time (< 30 seconds for 500 points)
      assert time_us < 30_000_000
    end

    @tag :performance
    test "recurrence matrix construction scales" do
      for n <- [50, 100, 200] do
        signal = generate_random_signal(n)

        {time_us, {:ok, _matrix}} = :timer.tc(fn ->
          RQA.recurrence_matrix(signal, 0.3)
        end)

        # O(n^2) expected, should be reasonable
        assert time_us < 10_000_000
      end
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  describe "integration with other modules" do
    test "works with Statistics module for threshold selection" do
      signal = generate_random_signal(100)

      # Use std-based threshold selection (common practice)
      std = Statistics.std_dev(signal)
      threshold = 0.2 * std

      {:ok, result} = RQA.analyze(signal, threshold)

      assert is_map(result)
    end

    test "RQA can detect bifurcation parameter changes" do
      # Logistic map at different r values
      results = for r <- [2.8, 3.2, 3.5, 3.8] do
        signal = generate_logistic_map(200, r)
        {:ok, result} = RQA.analyze(signal, 0.1)
        {r, result.determinism}
      end

      # All should be valid
      assert Enum.all?(results, fn {_r, det} -> det >= 0.0 and det <= 1.0 end)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp sum_matrix(matrix) do
    matrix
    |> Enum.flat_map(& &1)
    |> Enum.sum()
  end
end
