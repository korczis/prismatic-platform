defmodule PrismaticSignals.Types do
  @moduledoc """
  Type definitions for Prismatic Signals system.

  Provides structured types for signal samples, weak signal candidates,
  and configuration parameters used throughout the signal processing pipeline.
  """

  @typedoc """
  Channel identifier for grouping related signals.

  Examples:
  - `:confidence` - epistemic confidence over time
  - `:uncertainty` - epistemic uncertainty over time
  - `:score` - system scoring metrics
  - `:event_rate` - event occurrence rate
  - `:decision_flip` - binary decisions (0/1)
  - `:novelty` - novelty detection metrics
  """
  @type channel_id :: atom() | String.t()

  @typedoc """
  Context identifier for isolating signal streams.

  Examples:
  - `"user_session_123"`
  - `"analysis_run_456"`
  - `:global`
  """
  @type context_id :: atom() | String.t()

  @typedoc """
  Timestamp in milliseconds since Unix epoch or monotonic index.
  """
  @type timestamp :: non_neg_integer()

  @typedoc """
  Single time-series sample point.
  """
  @type sample :: %{
          channel_id: channel_id(),
          timestamp: timestamp(),
          value: float(),
          metadata: map()
        }

  @typedoc """
  Weak signal candidate detected by multiscale DWT analysis.

  Contains:
  - Time span (t0..t1)
  - Scale bands where signal was detected
  - Strength measure (0.0..1.0)
  - Evidence supporting the detection
  """
  @type weak_signal :: %{
          context_id: context_id(),
          channel_id: channel_id(),
          t0: timestamp(),
          t1: timestamp(),
          scales: [pos_integer()],
          strength: float(),
          evidence: %{
            peaks: non_neg_integer(),
            persistence: float(),
            consensus: float(),
            scale_band: {pos_integer(), pos_integer()},
            entropy: float()
          },
          detected_at: DateTime.t()
        }

  @typedoc """
  Configuration for DWT and feature extraction.
  """
  @type config :: %{
          # DWT parameters
          wavelet: :db4 | :db6 | :db8,
          levels: pos_integer(),
          padding: :symmetric | :periodic | :zero,

          # Sliding window
          window_size: pos_integer(),
          overlap: float(),

          # Feature extraction
          peak_threshold_percentile: float(),
          persistence_window: pos_integer(),
          persistence_threshold: float(),
          consensus_tolerance: pos_integer(),

          # Computation
          compute_every_n: pos_integer(),
          compute_interval_ms: pos_integer()
        }

  @typedoc """
  Turbulence measure for decision gating.
  Higher values indicate epistemic instability.
  """
  @type turbulence :: %{
          value: float(),
          level: :low | :medium | :high | :critical,
          components: %{
            detail_energy: float(),
            entropy: float(),
            variance: float(),
            flip_rate: float()
          },
          computed_at: DateTime.t()
        }

  @typedoc """
  Snapshot of current signal state for debugging/UI.
  """
  @type snapshot :: %{
          context_id: context_id(),
          channels: %{channel_id() => [sample()]},
          weak_signals: [weak_signal()],
          turbulence: turbulence(),
          statistics: map(),
          captured_at: DateTime.t()
        }

  @doc """
  Default configuration for signal processing.
  """
  @spec default_config() :: config()
  def default_config do
    %{
      # DWT settings
      wavelet: :db4,
      levels: 5,
      padding: :symmetric,

      # Sliding window
      window_size: 256,
      overlap: 0.5,

      # Feature extraction
      peak_threshold_percentile: 0.95,
      persistence_window: 8,
      persistence_threshold: 0.7,
      consensus_tolerance: 2,

      # Computation
      compute_every_n: 16,
      compute_interval_ms: 1000
    }
  end
end
