defmodule PrismaticBifurcation do
  @moduledoc """
  Prismatic Bifurcation Engine - Production-grade bifurcation detection system.

  This module provides the main API for the Prismatic Platform's bifurcation detection
  capabilities. It follows a three-level architecture:

  ## Level 1 — Core Dynamics (Mathematical Layer)
  - `PrismaticBifurcation.State` - State space representation
  - `PrismaticBifurcation.Attractor` - Attractor analysis
  - `PrismaticBifurcation.Types` - Bifurcation type definitions

  ## Level 2 — Epistemic & Decision Layer
  - `PrismaticBifurcation.Epistemic` - Interpretational changes
  - `PrismaticBifurcation.Decision` - Decision trajectory analysis
  - `PrismaticBifurcation.Detection` - Bifurcation point detection

  ## Level 3 — System Integration Layer
  - `PrismaticBifurcation.Engine` - Main orchestration GenServer
  - `PrismaticBifurcation.BlackboardAdapter` - Platform integration
  - `PrismaticBifurcation.Alerting` - Alert management

  ## Philosophy

  This engine does not predict the future. It identifies points where
  the past ceases to be a reliable guide.

  ## Quick Start

      # Create a detector
      detector = PrismaticBifurcation.detector(:hopf, frequency_threshold: 0.1)

      # Analyze time series
      {:ok, result} = PrismaticBifurcation.detect(detector, time_series)

      # Monitor in real-time
      {:ok, monitor} = PrismaticBifurcation.monitor(detector, data_source)

  """

  alias PrismaticBifurcation.{Detection, Detectors, Engine}

  @type time_series :: [number()]
  @type detector :: struct()
  @type detection_result :: Detection.result()

  @doc """
  Create a bifurcation detector of the specified type.

  ## Supported Types

  - `:saddle_node` - Saddle-node bifurcation
  - `:pitchfork` - Pitchfork bifurcation (super/subcritical)
  - `:hopf` - Hopf bifurcation (limit cycles)
  - `:crisis` - Crisis bifurcation (chaotic attractors)
  - `:codimension2` - Codimension-2 bifurcations

  ## Options

  Detector-specific parameters. See individual detector modules for details.

  ## Examples

      detector = PrismaticBifurcation.detector(:hopf,
        frequency_threshold: 0.05,
        amplitude_threshold: 0.01
      )

  """
  @spec detector(atom(), keyword()) :: detector()
  def detector(type, opts \\ [])
  def detector(:saddle_node, opts), do: Detectors.SaddleNode.new(opts)
  def detector(:pitchfork, opts), do: Detectors.Pitchfork.new(opts)
  def detector(:hopf, opts), do: Detectors.Hopf.new(opts)
  def detector(:crisis, opts), do: Detectors.Crisis.new(opts)
  def detector(:codimension2, opts), do: Detectors.Codimension2.new(opts)

  @doc """
  Detect bifurcations in a time series using the specified detector.

  Returns detection results including bifurcation type, confidence,
  and supporting evidence.

  ## Examples

      iex> {:ok, result} = PrismaticBifurcation.detect(detector, time_series)
      iex> case result.bifurcation_type do
      ...>   :none -> IO.puts("No bifurcation detected")
      ...>   :hopf -> IO.puts("Hopf bifurcation detected")
      ...> end

  """
  @spec detect(detector(), time_series(), keyword()) ::
    {:ok, detection_result()} | {:error, term()}
  def detect(detector, time_series, opts \\ []) do
    Detection.analyze(detector, time_series, opts)
  end

  @doc """
  Start real-time monitoring for bifurcations.

  Returns a monitor process that continuously analyzes incoming data
  and publishes detection events.

  ## Examples

      {:ok, monitor} = PrismaticBifurcation.monitor(detector, data_source,
        window_size: 1000,
        analysis_interval: 1000
      )

  """
  @spec monitor(detector(), term(), keyword()) ::
    {:ok, pid()} | {:error, term()}
  def monitor(detector, data_source, opts \\ []) do
    Engine.start_monitor(detector, data_source, opts)
  end

  @doc """
  List all supported bifurcation types.

  ## Examples

      types = PrismaticBifurcation.supported_types()
      # => [:saddle_node, :pitchfork, :hopf, :crisis, :codimension2]

  """
  @spec supported_types() :: [atom()]
  def supported_types do
    [:saddle_node, :pitchfork, :hopf, :crisis, :codimension2]
  end

  @doc """
  Get version information.
  """
  @spec version() :: String.t()
  def version do
    case :application.get_key(:prismatic_bifurcation, :vsn) do
      {:ok, version} -> List.to_string(version)
      :undefined -> "development"
    end
  end
end
