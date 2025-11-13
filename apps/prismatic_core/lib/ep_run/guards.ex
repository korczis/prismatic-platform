defmodule EpRun.Guards do
  @moduledoc """
  Guard functions for ep_run system data validation.

  Provides compile-time guards for common validation patterns
  used throughout the epistemic run system.
  """

  @doc """
  Guard to check if value is a percentage (0-100 inclusive).

  ## Examples

      defp validate_coverage(coverage) when is_pct(coverage) do
        :ok
      end
  """
  defguard is_pct(value) when is_number(value) and value >= 0 and value <= 100

  @doc """
  Guard to check if value is a ratio (0.0-1.0 inclusive).

  ## Examples

      defp validate_confidence(conf) when is_ratio(conf) do
        :ok
      end
  """
  defguard is_ratio(value) when is_float(value) and value >= 0.0 and value <= 1.0

  @doc """
  Guard to check if value is a non-negative millisecond count.

  ## Examples

      defp validate_timing(ms) when is_nonneg_ms(ms) do
        :ok
      end
  """
  defguard is_nonneg_ms(value) when is_integer(value) and value >= 0

  @doc """
  Guard to check if value is a non-empty binary string.

  ## Examples

      defp validate_text(text) when is_nonempty_bin(text) do
        :ok
      end
  """
  defguard is_nonempty_bin(value) when is_binary(value) and byte_size(value) > 0

  @doc """
  Guard to check if value is a valid IR node kind.

  ## Examples

      defp validate_node_kind(kind) when is_valid_node_kind(kind) do
        :ok
      end
  """
  defguard is_valid_node_kind(kind) when kind in [:query, :evidence, :synthesis]

  @doc """
  Guard to check if value is a valid IR edge kind.

  ## Examples

      defp validate_edge_kind(kind) when is_valid_edge_kind(kind) do
        :ok
      end
  """
  defguard is_valid_edge_kind(kind) when kind in [:supports, :contradicts, :derives]

  @doc """
  Guard to check if value is a valid epistemic event stage.

  ## Examples

      defp validate_stage(stage) when is_valid_stage(stage) do
        :ok
      end
  """
  defguard is_valid_stage(stage) when stage in [:planned, :executing, :scored, :merged, :finalized, :failed]

  @doc """
  Guard to check if value is a valid artifact kind.

  ## Examples

      defp validate_artifact_kind(kind) when is_valid_artifact_kind(kind) do
        :ok
      end
  """
  defguard is_valid_artifact_kind(kind) when kind in [:md, :json, :binary]

  @doc """
  Guard to check if value is a valid run ID format (non-empty binary).

  ## Examples

      defp validate_run_id(id) when is_valid_run_id(id) do
        :ok
      end
  """
  defguard is_valid_run_id(id) when is_nonempty_bin(id)

  @doc """
  Guard to check if value is a valid node ID format (non-empty binary).

  ## Examples

      defp validate_node_id(id) when is_valid_node_id(id) do
        :ok
      end
  """
  defguard is_valid_node_id(id) when is_nonempty_bin(id)

  @doc """
  Guard to check if value is a valid monotonic timestamp (non-negative integer).

  ## Examples

      defp validate_timestamp(ts) when is_valid_timestamp(ts) do
        :ok
      end
  """
  defguard is_valid_timestamp(ts) when is_nonneg_ms(ts)
end
