defmodule PrismaticQuantumSecurity.Application do
  @moduledoc """
  Generation 21+ Quantum Security Foundation Application.

  Supervises the quantum cryptography subsystem with post-quantum
  cryptographic algorithms including:
  - CRYSTALS-Kyber KEM (Key Exchange Mechanism)
  - CRYSTALS-Dilithium Digital Signatures
  - FALCON Digital Signatures (high-security mode)
  - SPHINCS+ Hash-based Signatures
  """

  use Application

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("[QuantumSecurity] Initializing Generation 21+ Quantum Security Foundation")

    children = [
      # Algorithm Registry (must start first)
      PrismaticQuantumSecurity.AlgorithmRegistry,

      # Key Management Services
      PrismaticQuantumSecurity.SessionVault,
      PrismaticQuantumSecurity.KeyManager,

      # Evolution and Health Monitoring
      PrismaticQuantumSecurity.Evolution.AlgorithmHealth,

      # Trinity Gate Layer 14 Validation (must start after all infrastructure)
      PrismaticQuantumSecurity.TrinityGate.Layer14
    ]

    opts = [strategy: :rest_for_one, name: PrismaticQuantumSecurity.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        Logger.info("[QuantumSecurity] Quantum Security Foundation initialized successfully")

        # Emit telemetry for startup
        :telemetry.execute(
          [:prismatic_quantum_security, :application, :started],
          %{startup_time: System.monotonic_time(:millisecond)},
          %{mode: compilation_mode(), security_level: security_level()}
        )

        {:ok, pid}

      {:error, reason} ->
        Logger.error(
          "[QuantumSecurity] Failed to start Quantum Security Foundation: #{inspect(reason)}"
        )

        {:error, reason}
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("[QuantumSecurity] Stopping Generation 21+ Quantum Security Foundation")

    :telemetry.execute(
      [:prismatic_quantum_security, :application, :stopped],
      %{shutdown_time: System.monotonic_time(:millisecond)},
      %{}
    )

    :ok
  end

  @doc """
  Get the current quantum security compilation mode.
  """
  @spec compilation_mode() :: :source | :precompiled
  def compilation_mode do
    case System.get_env("PRISMATIC_QUANTUM_MODE", "precompiled") do
      "source" -> :source
      _ -> :precompiled
    end
  end

  @doc """
  Get the current quantum security level.
  """
  @spec security_level() :: :standard | :high | :maximum
  def security_level do
    case System.get_env("QUANTUM_SECURITY_LEVEL", "standard") do
      "high" -> :high
      "maximum" -> :maximum
      _ -> :standard
    end
  end

  @doc """
  Check if quantum security is enabled.
  """
  @spec quantum_enabled?() :: boolean()
  def quantum_enabled? do
    System.get_env("QUANTUM_ENABLED", "false") == "true"
  end
end
