# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticOsintNetwork.Tools.Behaviour do
  @moduledoc """
  Unified behaviour for all OSINT/Kali tool integrations.

  Implements 3NL (Three-Nested-Loops) architecture:

  ## L1: Logic Layer
  - Rule-based validation and argument building
  - Structured result parsing
  - Error handling patterns

  ## L2: Neural Layer
  - Pattern matching for service detection
  - Anomaly detection in results
  - Adaptive timeout calculation

  ## L3: Linguistic Layer
  - Natural language descriptions
  - Human-readable reporting
  - Documentation generation

  ## Usage

  ```elixir
  defmodule MyTool do
    use PrismaticOsintNetwork.Tools.Behaviour,
      binary: "mytool",
      install_method: :brew,
      category: :reconnaissance
  end
  ```
  """

  @type tool_status :: %{
          available: boolean(),
          version: String.t() | nil,
          path: String.t() | nil,
          install_method: atom(),
          last_check: DateTime.t()
        }

  @type install_result :: {:ok, String.t()} | {:error, term()}

  @type scan_result :: %{
          tool: atom(),
          target: String.t(),
          started_at: DateTime.t(),
          completed_at: DateTime.t(),
          duration_ms: non_neg_integer(),
          results: list(),
          metadata: map()
        }

  @doc "Check if tool is available on the system"
  @callback available?() :: boolean()

  @doc "Get tool version information"
  @callback version() :: {:ok, map()} | {:error, term()}

  @doc "Get installation instructions"
  @callback install_instructions() :: String.t()

  @doc "Install the tool (if supported)"
  @callback install() :: install_result()

  @doc "Get tool status with all metadata"
  @callback status() :: tool_status()

  @doc "Perform main scan/operation"
  @callback run(target :: String.t(), opts :: keyword()) ::
              {:ok, scan_result()} | {:error, term()}

  @doc "Parse raw output into structured results"
  @callback parse_output(output :: String.t()) :: {:ok, list()} | {:error, term()}

  @doc "Generate human-readable report (L3: Linguistic)"
  @callback report(results :: scan_result()) :: String.t()

  @optional_callbacks [install: 0, report: 1]

  defmacro __using__(opts) do
    binary = Keyword.fetch!(opts, :binary)
    install_method = Keyword.get(opts, :install_method, :manual)
    category = Keyword.get(opts, :category, :general)

    quote do
      @behaviour PrismaticOsintNetwork.Tools.Behaviour

      require Logger

      @binary unquote(binary)
      @install_method unquote(install_method)
      @category unquote(category)
      @default_timeout 120_000

      # L1: Logic Layer - Core availability check
      @impl true
      def available? do
        case System.find_executable(@binary) do
          nil -> false
          _path -> true
        end
      end

      # L1: Logic Layer - Get binary path
      @spec path() :: String.t() | nil
      def path, do: System.find_executable(@binary)

      # L1: Logic Layer - Tool status
      @impl true
      def status do
        path = path()

        version_info =
          case version() do
            {:ok, v} -> v
            {:error, _} -> nil
          end

        %{
          available: available?(),
          version: version_info,
          path: path,
          install_method: @install_method,
          category: @category,
          last_check: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end

      # L1: Logic Layer - Installation instructions
      @impl true
      def install_instructions do
        case @install_method do
          :brew ->
            "brew install #{@binary}"

          :apt ->
            "sudo apt-get install #{@binary}"

          :go ->
            "go install github.com/projectdiscovery/#{@binary}/v2/cmd/#{@binary}@latest"

          :pip ->
            "pip install #{@binary}"

          :cargo ->
            "cargo install #{@binary}"

          :manual ->
            "Please install #{@binary} manually from the official repository"

          _ ->
            "Installation method not specified for #{@binary}"
        end
      end

      # L1: Logic Layer - Execute command with timeout
      @spec execute(args :: [String.t()], opts :: keyword()) ::
              {:ok, String.t()} | {:error, term()}
      defp execute(args, opts \\ []) do
        timeout = Keyword.get(opts, :timeout, @default_timeout)

        Logger.info("[#{@binary}] Executing with args: #{inspect(args)}")

        # Check if binary exists first to avoid Task crash
        if !available?() do
          throw({:error, :binary_not_found})
        end

        task =
          Task.async(fn ->
            try do
              case System.cmd(@binary, args, stderr_to_stdout: true) do
                {output, 0} -> {:ok, output}
                {output, code} -> {:error, {:exit_code, code, output}}
              end
            rescue
              e in [ErlangError, ArgumentError, RuntimeError, MatchError] -> {:error, {:exception, e}}
            end
          end)

        case Task.yield(task, timeout) || Task.shutdown(task) do
          {:ok, result} -> result
          nil -> {:error, :timeout}
        end
      rescue
        e in [ErlangError, ArgumentError, RuntimeError, MatchError, FunctionClauseError] -> {:error, {:exception, e}}
      catch
        {:error, reason} -> {:error, reason}
      end

      # L2: Neural Layer - Adaptive timeout calculation
      @spec calculate_timeout(target :: String.t(), opts :: keyword()) :: non_neg_integer()
      defp calculate_timeout(target, opts) do
        base_timeout = Keyword.get(opts, :timeout, @default_timeout)

        # Adapt timeout based on target complexity
        multiplier =
          cond do
            # CIDR range
            String.contains?(target, "/") -> 2.0
            # Multiple targets
            String.contains?(target, ",") -> 1.5
            true -> 1.0
          end

        round(base_timeout * multiplier)
      end

      # L3: Linguistic Layer - Generate human-readable report
      @impl true
      def report(results) do
        """
        # #{String.upcase(to_string(@binary))} Scan Report

        **Target**: #{results.target}
        **Started**: #{results.started_at}
        **Completed**: #{results.completed_at}
        **Duration**: #{results.duration_ms}ms

        ## Results Summary

        Total findings: #{length(results.results)}

        #{format_results(results.results)}

        ---
        Generated by Prismatic OSINT Network
        """
      end

      defp format_results(results) when is_list(results) do
        results
        |> Enum.with_index(1)
        |> Enum.map_join("\n", fn {result, idx} ->
          "#{idx}. #{inspect(result)}"
        end)
      end

      # Allow override of default implementations
      defoverridable available?: 0,
                     status: 0,
                     install_instructions: 0,
                     report: 1
    end
  end
end
