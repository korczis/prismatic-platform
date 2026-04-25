defmodule PrismaticPatterns do
  @moduledoc """
  PrismaticPatterns provides fool-proof operation patterns for robust, reliable software.

  This module implements 6 critical patterns:

  1. **Defensive Service Call Pattern** - Safe calls to optional services
  2. **Multi-Mode Startup Pattern** - Environment-aware application startup
  3. **Fail-Fast Secret Validation Pattern** - Immediate validation of required secrets
  4. **Idempotent Start Pattern** - Safe restarts of shared infrastructure
  5. **ETS Pre-Initialization Pattern** - Race-condition-free ETS table creation
  6. **Content Hash Diff Detection Pattern** - Skip unchanged data processing

  ## Usage

  ```elixir
  # Safe service calls
  PrismaticPatterns.SafeCall.call_if_alive(MyService, :do_work, [arg], 5000)

  # Multi-mode startup
  PrismaticPatterns.MultiModeStartup.children_for_mode(:production)

  # Secret validation
  PrismaticPatterns.SecretValidation.validate_required!(["DB_URL", "API_KEY"])

  # Idempotent starts
  PrismaticPatterns.IdempotentStart.start_service(MyWorker, [])

  # ETS pre-initialization
  PrismaticPatterns.ETSPreInit.ensure_table(:my_table, [:set, :public])

  # Content diff detection
  PrismaticPatterns.ContentDiff.changed?("content", previous_hash)
  ```
  """

  @doc """
  Returns the version of the PrismaticPatterns application.
  """
  @spec version() :: String.t()
  def version do
    case Application.spec(:prismatic_patterns, :vsn) do
      vsn when is_list(vsn) -> List.to_string(vsn)
      _ -> "unknown"
    end
  end

  @doc """
  Health check for the patterns library.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    checks = %{
      application: check_application(),
      patterns: check_patterns(),
      dependencies: check_dependencies()
    }

    if Enum.all?(checks, fn {_key, status} -> status == :ok end) do
      {:ok, checks}
    else
      {:error, checks}
    end
  end

  defp check_application do
    case Application.get_application(__MODULE__) do
      :prismatic_patterns -> :ok
      _ -> :error
    end
  end

  defp check_patterns do
    required_modules = [
      PrismaticPatterns.SafeCall,
      PrismaticPatterns.MultiModeStartup,
      PrismaticPatterns.SecretValidation,
      PrismaticPatterns.IdempotentStart,
      PrismaticPatterns.ETSPreInit,
      PrismaticPatterns.ContentDiff
    ]

    if Enum.all?(required_modules, &Code.ensure_loaded?/1) do
      :ok
    else
      :error
    end
  end

  defp check_dependencies do
    try do
      # Test basic functionality
      :crypto.strong_rand_bytes(1)
      :ok
    rescue
      _ -> :error
    end
  end
end
