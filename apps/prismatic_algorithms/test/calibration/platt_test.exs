defmodule PrismaticAlgorithms.Calibration.PlattTest do
  use ExUnit.Case
  # doctest  PrismaticAlgorithms.Calibration.Platt
 # (broken: %{...} placeholder in @doc)

  alias PrismaticAlgorithms.Calibration.Platt
  import PrismaticAlgorithms.TestHelpers

  @moduletag :unit

  describe "Platt scaling" do
    test "fits and predicts on separable data" do
      # Generate linearly separable data
      data = binary_classification_data(100, 2, seed: 42)

      # Fit Platt scaling
      assert {:ok, model} = Platt.fit(data.scores, data.labels)

      # Check that model has required fields
      assert %Platt{a: a, b: b} = model
      assert is_number(a) and is_number(b)

      # Apply to same data (in-sample calibration)
      assert {:ok, calibrated_probs} = Platt.predict(model, data.scores)

      # Check output properties
      assert Nx.shape(calibrated_probs) == Nx.shape(data.scores)

      # All probabilities should be in [0, 1]
      min_prob = Nx.reduce_min(calibrated_probs) |> Nx.to_number()
      max_prob = Nx.reduce_max(calibrated_probs) |> Nx.to_number()
      assert_in_range(min_prob, 0.0, 1.0)
      assert_in_range(max_prob, 0.0, 1.0)

      # Check that calibrated probabilities are different from uncalibrated
      uncalibrated_probs = Nx.sigmoid(data.scores)
      refute_tensors_equal(calibrated_probs, uncalibrated_probs)
    end

    test "handles edge case with all positive labels" do
      scores = Nx.tensor([1.0, 2.0, 3.0, 4.0])
      labels = Nx.tensor([1, 1, 1, 1])

      # Should still fit, though parameters may be extreme
      assert {:ok, model} = Platt.fit(scores, labels)
      assert {:ok, probs} = Platt.predict(model, scores)

      # All probabilities should be high since all labels are positive
      prob_list = Nx.to_list(probs)
      assert Enum.all?(prob_list, &(&1 > 0.5))
    end

    test "handles edge case with all negative labels" do
      scores = Nx.tensor([1.0, 2.0, 3.0, 4.0])
      labels = Nx.tensor([0, 0, 0, 0])

      assert {:ok, model} = Platt.fit(scores, labels)
      assert {:ok, probs} = Platt.predict(model, scores)

      # All probabilities should be low since all labels are negative
      prob_list = Nx.to_list(probs)
      assert Enum.all?(prob_list, &(&1 < 0.5))
    end

    test "convergence information is tracked" do
      data = binary_classification_data(50, 1, seed: 123)

      assert {:ok, model} = Platt.fit(data.scores, data.labels, max_iterations: 10)

      assert %{convergence_info: info} = model
      assert is_map(info)
      assert Map.has_key?(info, :converged)
      assert Map.has_key?(info, :iterations)
      assert Map.has_key?(info, :history)
      assert is_list(info.history)
    end

    test "respects maximum iterations parameter" do
      data = binary_classification_data(30, 1, seed: 456)

      max_iter = 5
      assert {:ok, model} = Platt.fit(data.scores, data.labels, max_iterations: max_iter)

      # Should not exceed max iterations
      assert model.convergence_info.iterations <= max_iter
    end

    test "log likelihood computation" do
      data = binary_classification_data(20, 1, seed: 789)
      assert {:ok, model} = Platt.fit(data.scores, data.labels)

      assert {:ok, ll} = Platt.log_likelihood(model, data.scores, data.labels)
      assert is_number(ll)
      # Log likelihood should be negative
      assert ll <= 0.0
    end

    test "Brier score computation" do
      data = binary_classification_data(25, 1, seed: 101)
      assert {:ok, model} = Platt.fit(data.scores, data.labels)

      assert {:ok, brier} = Platt.brier_score(model, data.scores, data.labels)
      assert is_number(brier)
      # Brier score should be non-negative and <= 1
      assert_in_range(brier, 0.0, 1.0)
    end

    test "monotonicity property for scores" do
      # If score1 < score2, then p(class=1|score1) <= p(class=1|score2)
      # for a well-fitted model on monotonic data
      data = binary_classification_data(100, 1, seed: 202)
      assert {:ok, model} = Platt.fit(data.scores, data.labels)

      # Test on ordered scores
      test_scores = Nx.linspace(-3.0, 3.0, n: 10)
      assert {:ok, test_probs} = Platt.predict(model, test_scores)

      prob_list = Nx.to_list(test_probs)

      # Check that probabilities are generally increasing
      # (allowing some numerical tolerance)
      differences = prob_list
                   |> Enum.chunk_every(2, 1, :discard)
                   |> Enum.map(fn [p1, p2] -> p2 - p1 end)

      # Most differences should be non-negative (monotonic)
      non_negative_count = Enum.count(differences, &(&1 >= -1.0e-6))
      assert non_negative_count / length(differences) >= 0.8
    end
  end

  describe "input validation" do
    test "rejects invalid scores" do
      labels = Nx.tensor([0, 1, 0, 1])

      # Non-finite scores
      invalid_scores = Nx.tensor([:infinity, 1.0, 2.0, 3.0])
      assert {:error, reason} = Platt.fit(invalid_scores, labels)
      assert String.contains?(reason, "non-finite")
    end

    test "rejects invalid labels" do
      scores = Nx.tensor([1.0, 2.0, 3.0, 4.0])

      # Labels outside [0, 1]
      invalid_labels = Nx.tensor([0, 1, 2, 1])
      assert {:error, reason} = Platt.fit(scores, invalid_labels)
      assert String.contains?(reason, "range")

      # Non-binary labels
      invalid_labels2 = Nx.tensor([0.5, 0.3, 0.8, 0.1])
      assert {:error, reason} = Platt.fit(scores, invalid_labels2)
      assert String.contains?(reason, "binary")
    end

    test "rejects mismatched dimensions" do
      scores = Nx.tensor([1.0, 2.0, 3.0])
      labels = Nx.tensor([0, 1])  # Different length

      assert {:error, reason} = Platt.fit(scores, labels)
      assert String.contains?(reason, "same length")
    end
  end

  describe "numerical stability" do
    test "handles extreme scores without overflow" do
      # Very large positive and negative scores
      scores = Nx.tensor([-100.0, -50.0, 0.0, 50.0, 100.0])
      labels = Nx.tensor([0, 0, 0, 1, 1])

      assert {:ok, model} = Platt.fit(scores, labels)
      assert {:ok, probs} = Platt.predict(model, scores)

      # All probabilities should still be finite and in [0, 1]
      prob_list = Nx.to_list(probs)
      assert Enum.all?(prob_list, &(is_number(&1) and &1 >= 0.0 and &1 <= 1.0))
    end

    test "handles very small datasets" do
      scores = Nx.tensor([1.0, -1.0])
      labels = Nx.tensor([1, 0])

      # Should not crash even with minimal data
      result = Platt.fit(scores, labels)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "regression: gradient sign fix" do
    @tag :regression
    test "wide score range produces non-degenerate parameters" do
      # Regression test: before the gradient sign fix in compute_derivatives/5,
      # the optimizer performed gradient ASCENT (error = p - label instead of
      # label - p), causing degenerate parameters (a ≈ 1e8) and inverted
      # or flat probabilities on wide score ranges.
      no_drift = Nx.tensor(for _ <- 1..30, do: 0.31 + :rand.uniform() * 0.04)
      drift = Nx.tensor(for _ <- 1..20, do: 1.0 + :rand.uniform() * 13.0)

      scores = Nx.concatenate([no_drift, drift])
      labels = Nx.concatenate([Nx.broadcast(0, {30}), Nx.broadcast(1, {20})])

      assert {:ok, model} = Platt.fit(scores, labels)

      # Parameters must be finite and not degenerate
      assert abs(model.a) < 1000.0,
             "Degenerate a=#{model.a}: gradient sign regression"

      assert abs(model.b) < 1000.0,
             "Degenerate b=#{model.b}: gradient sign regression"

      # Calibrated probabilities must separate classes
      assert {:ok, probs} = Platt.predict(model, scores)
      prob_list = Nx.to_list(probs)
      no_drift_probs = Enum.take(prob_list, 30)
      drift_probs = Enum.drop(prob_list, 30)

      avg_no_drift = Enum.sum(no_drift_probs) / 30
      avg_drift = Enum.sum(drift_probs) / 20

      assert avg_no_drift < avg_drift,
             "NO_DRIFT avg P=#{avg_no_drift} >= DRIFT avg P=#{avg_drift}: inverted calibration"
    end

    @tag :regression
    test "probabilities are not flat (sigmoid is not stuck at 0.5)" do
      scores = Nx.tensor([0.31, 0.32, 0.33, 0.34, 0.35, 2.0, 5.0, 8.0, 11.0, 14.0])
      labels = Nx.tensor([0, 0, 0, 0, 0, 1, 1, 1, 1, 1])

      assert {:ok, model} = Platt.fit(scores, labels)
      assert {:ok, probs} = Platt.predict(model, scores)

      prob_list = Nx.to_list(probs)
      range = Enum.max(prob_list) - Enum.min(prob_list)

      assert range > 0.3,
             "Probability range #{range} too narrow (flat sigmoid, optimizer not moving)"
    end
  end

  # Helper functions

  defp refute_tensors_equal(tensor1, tensor2, tolerance \\ 1.0e-6) do
    diff = Nx.subtract(tensor1, tensor2)
    max_diff = diff |> Nx.abs() |> Nx.reduce_max() |> Nx.to_number()
    assert max_diff > tolerance, "Tensors should not be equal (diff: #{max_diff})"
  end
end
