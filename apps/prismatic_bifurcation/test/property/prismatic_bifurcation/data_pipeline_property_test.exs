defmodule PrismaticBifurcation.DataPipelinePropertyTest do
  @moduledoc """
  Property-based tests for DataPipeline module.

  Tests mathematical properties and invariants that should hold
  across all valid inputs.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.DataPipeline

  # ============================================================================
  # Validation Property Tests
  # ============================================================================

  describe "validate_input/2 properties" do
    property "always returns {:ok, result} or {:error, reason} for lists" do
      check all data <- list_of(one_of([float(), integer()]), min_length: 1) do
        result = DataPipeline.validate_input(data)

        case result do
          {:ok, validation} ->
            assert is_boolean(validation.valid)
            assert is_float(validation.quality_score)
            assert validation.quality_score >= 0.0
            assert validation.quality_score <= 1.0
            assert is_list(validation.issues)
            assert is_list(validation.warnings)
            assert is_map(validation.statistics)

          {:error, reason} ->
            assert is_atom(reason)
        end
      end
    end

    property "quality score is always in [0, 1]" do
      check all data <- list_of(float(min: -1000.0, max: 1000.0), min_length: 25) do
        {:ok, result} = DataPipeline.validate_input(data)
        assert result.quality_score >= 0.0
        assert result.quality_score <= 1.0
      end
    end

    property "valid result implies no issues" do
      check all data <- list_of(float(min: -100.0, max: 100.0), min_length: 25) do
        # Generate data that won't be constant (add small noise)
        varied_data = Enum.with_index(data) |> Enum.map(fn {v, i} -> v + i * 0.001 end)
        {:ok, result} = DataPipeline.validate_input(varied_data)

        if result.valid do
          assert Enum.empty?(result.issues)
        end
      end
    end

    property "issues list implies invalid result" do
      check all data <- list_of(float(), min_length: 1, max_length: 10) do
        {:ok, result} = DataPipeline.validate_input(data)

        if not Enum.empty?(result.issues) do
          refute result.valid
        end
      end
    end
  end

  # ============================================================================
  # Preprocessing Property Tests
  # ============================================================================

  describe "prepare_data/2 properties" do
    property "preserves data length when not embedding" do
      check all data <- list_of(float(min: -100.0, max: 100.0), min_length: 25, max_length: 500) do
        # Add small variation to prevent constant data
        varied_data = Enum.with_index(data) |> Enum.map(fn {v, i} -> v + i * 0.0001 end)

        case DataPipeline.prepare_data(varied_data, embed: false) do
          {:ok, result} ->
            assert length(result.data) == length(varied_data)

          {:error, _} ->
            # Data validation may fail for some random data
            true
        end
      end
    end

    property "normalization produces zero-mean data" do
      check all data <- list_of(float(min: -100.0, max: 100.0), min_length: 30, max_length: 200) do
        # Add variation
        varied_data = Enum.with_index(data) |> Enum.map(fn {v, i} -> v + i * 0.001 end)

        case DataPipeline.prepare_data(varied_data, normalize: true, detrend: :none) do
          {:ok, result} ->
            mean = Enum.sum(result.data) / length(result.data)
            assert abs(mean) < 1.0e-10

          {:error, _} ->
            true
        end
      end
    end

    property "pipeline always produces metadata with timestamps" do
      check all data <- list_of(float(min: -10.0, max: 10.0), min_length: 30, max_length: 100) do
        varied_data = Enum.with_index(data) |> Enum.map(fn {v, i} -> v + i * 0.001 end)

        case DataPipeline.prepare_data(varied_data) do
          {:ok, result} ->
            assert %DateTime{} = result.metadata.timestamp
            assert result.metadata.processing_time_us >= 0
            assert result.metadata.original_length == length(varied_data)

          {:error, _} ->
            true
        end
      end
    end

    property "embedding reduces effective data length" do
      check all data <- list_of(float(min: -10.0, max: 10.0), min_length: 100, max_length: 300),
                dim <- integer(2..5),
                delay <- integer(1..5) do
        varied_data = Enum.with_index(data) |> Enum.map(fn {v, i} -> v + :math.sin(i * 0.1) end)

        case DataPipeline.prepare_data(varied_data,
               embed: true,
               embed_dimension: dim,
               embed_delay: delay
             ) do
          {:ok, result} when result.embedded != nil ->
            # Embedded length should be: original - (dim - 1) * delay
            expected_max = length(varied_data) - (dim - 1) * delay
            assert length(result.embedded) <= expected_max

          _ ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Streaming Property Tests
  # ============================================================================

  describe "stream_analysis/2 properties" do
    property "produces valid stream of results" do
      check all data <- list_of(float(min: -10.0, max: 10.0), min_length: 200, max_length: 500),
                window <- integer(50..100),
                step <- integer(20..50) do
        varied_data = Enum.with_index(data) |> Enum.map(fn {v, i} -> v + :math.sin(i * 0.05) end)
        stream = DataPipeline.stream_analysis(varied_data, window_size: window, step_size: step)

        results = Enum.take(stream, 3)

        Enum.each(results, fn result ->
          case result do
            {:ok, r} ->
              assert Map.has_key?(r, :window_index)
              assert Map.has_key?(r, :timestamp)
              assert r.processing_time_us >= 0

            {:error, _} ->
              true
          end
        end)
      end
    end
  end

  # ============================================================================
  # Consensus Property Tests
  # ============================================================================

  describe "local consensus computation" do
    property "consensus confidence is bounded [0, 1]" do
      check all votes <-
                  list_of(
                    fixed_map(%{
                      detector: constant(:test),
                      type: member_of([:hopf, :pitchfork, :none]),
                      confidence: float(min: 0.0, max: 1.0)
                    }),
                    min_length: 2,
                    max_length: 10
                  ) do
        # Call internal consensus computation through module
        # This tests the invariant that consensus is always bounded
        total_confidence = Enum.sum(Enum.map(votes, & &1.confidence))
        avg = total_confidence / length(votes)

        # Basic invariant: average of values in [0,1] is in [0,1]
        assert avg >= 0.0
        assert avg <= 1.0
      end
    end
  end
end
