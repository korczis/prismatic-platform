defmodule PrismaticApi.Errors.ErrorReporter do
  @moduledoc """
  External error reporting system for the Prismatic API.

  Provides Sentry-compatible error reporting with:
  - Automatic error aggregation
  - Contextual breadcrumbs
  - Rate limiting for error reports
  - Environment-aware reporting

  ## Configuration

      config :prismatic_api, PrismaticApi.Errors.ErrorReporter,
        enabled: true,
        dsn: "https://xxx@sentry.io/xxx",
        environment: "production",
        sample_rate: 1.0,
        rate_limit: 100,
        rate_limit_period: 60_000

  ## Usage

      # Report an error
      ErrorReporter.report_error("INT-501", %{module: "Storage", function: "get"})

      # Report with exception
      ErrorReporter.report_exception(exception, stacktrace, %{user_id: "123"})

      # Add breadcrumb
      ErrorReporter.add_breadcrumb(:info, "User logged in", %{user_id: "123"})
  """

  use GenServer

  require Logger

  alias PrismaticApi.Errors.ErrorCatalog

  @type breadcrumb :: %{
          type: atom(),
          category: String.t(),
          message: String.t(),
          data: map(),
          timestamp: DateTime.t()
        }

  @type error_report :: %{
          error_code: String.t(),
          message: String.t(),
          context: map(),
          breadcrumbs: [breadcrumb()],
          timestamp: DateTime.t(),
          environment: String.t(),
          tags: map()
        }

  # Configuration defaults
  @default_config %{
    enabled: true,
    environment: "development",
    sample_rate: 1.0,
    rate_limit: 100,
    rate_limit_period: 60_000,
    max_breadcrumbs: 50,
    include_local_variables: false
  }

  # Client API

  @doc """
  Starts the ErrorReporter GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Reports an error by error code.

  ## Options

  - `:tags` - Additional tags for the error
  - `:user` - User context
  - `:extra` - Extra context data

  ## Examples

      iex> report_error("INT-501", %{module: "Storage"})
      :ok
  """
  @spec report_error(String.t(), map(), keyword()) :: :ok | {:error, term()}
  def report_error(error_code, context \\ %{}, opts \\ []) do
    entry = ErrorCatalog.get(error_code)
    severity = if entry, do: entry.severity, else: :error

    if should_report?(severity) do
      GenServer.cast(__MODULE__, {:report_error, error_code, context, opts})
    else
      :ok
    end
  end

  @doc """
  Reports an exception with full stacktrace.

  ## Examples

      try do
        dangerous_operation()
      rescue
        e ->
          ErrorReporter.report_exception(e, __STACKTRACE__, %{operation: "dangerous"})
      end
  """
  @spec report_exception(Exception.t(), list(), map(), keyword()) :: :ok | {:error, term()}
  def report_exception(exception, stacktrace, context \\ %{}, opts \\ []) do
    GenServer.cast(__MODULE__, {:report_exception, exception, stacktrace, context, opts})
  end

  @doc """
  Adds a breadcrumb for the current context.

  Breadcrumbs are attached to subsequent error reports to provide context.

  ## Types

  - `:info` - Informational
  - `:debug` - Debug information
  - `:error` - Error occurred
  - `:navigation` - User navigation
  - `:http` - HTTP request
  - `:query` - Database query
  """
  @spec add_breadcrumb(atom(), String.t(), map()) :: :ok
  def add_breadcrumb(type, message, data \\ %{}) do
    breadcrumb = %{
      type: type,
      category: "prismatic_api",
      message: message,
      data: data,
      timestamp: DateTime.utc_now()
    }

    GenServer.cast(__MODULE__, {:add_breadcrumb, breadcrumb})
  end

  @doc """
  Clears all breadcrumbs.
  """
  @spec clear_breadcrumbs() :: :ok
  def clear_breadcrumbs do
    GenServer.cast(__MODULE__, :clear_breadcrumbs)
  end

  @doc """
  Sets user context for error reports.
  """
  @spec set_user_context(map()) :: :ok
  def set_user_context(user) do
    GenServer.cast(__MODULE__, {:set_user_context, user})
  end

  @doc """
  Sets extra context that will be included in all reports.
  """
  @spec set_extra_context(map()) :: :ok
  def set_extra_context(extra) do
    GenServer.cast(__MODULE__, {:set_extra_context, extra})
  end

  @doc """
  Returns error reporting statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 15_000)
  end

  @doc """
  Flushes pending error reports.
  """
  @spec flush() :: :ok
  def flush do
    GenServer.call(__MODULE__, :flush, 15_000)
  end

  # Server callbacks

  @impl true
  def init(opts) do
    config = Keyword.get(opts, :config, %{})
    merged_config = Map.merge(@default_config, config)

    state = %{
      config: merged_config,
      breadcrumbs: [],
      user_context: nil,
      extra_context: %{},
      stats: %{
        reported: 0,
        rate_limited: 0,
        sampled_out: 0,
        failed: 0
      },
      rate_limit_counter: 0,
      rate_limit_reset_at: System.monotonic_time(:millisecond) + merged_config.rate_limit_period
    }

    # Schedule rate limit reset
    schedule_rate_limit_reset(merged_config.rate_limit_period)

    {:ok, state}
  end

  @impl true
  def handle_cast({:report_error, error_code, context, opts}, state) do
    state = maybe_report_error(error_code, context, opts, state)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:report_exception, exception, stacktrace, context, opts}, state) do
    state = maybe_report_exception(exception, stacktrace, context, opts, state)
    {:noreply, state}
  end

  @impl true
  def handle_cast({:add_breadcrumb, breadcrumb}, state) do
    breadcrumbs = [breadcrumb | state.breadcrumbs] |> Enum.take(state.config.max_breadcrumbs)
    {:noreply, %{state | breadcrumbs: breadcrumbs}}
  end

  @impl true
  def handle_cast(:clear_breadcrumbs, state) do
    {:noreply, %{state | breadcrumbs: []}}
  end

  @impl true
  def handle_cast({:set_user_context, user}, state) do
    {:noreply, %{state | user_context: user}}
  end

  @impl true
  def handle_cast({:set_extra_context, extra}, state) do
    {:noreply, %{state | extra_context: Map.merge(state.extra_context, extra)}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_call(:flush, _from, state) do
    # In a real implementation, this would flush pending reports to the external service
    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:reset_rate_limit, state) do
    schedule_rate_limit_reset(state.config.rate_limit_period)

    {:noreply,
     %{
       state
       | rate_limit_counter: 0,
         rate_limit_reset_at: System.monotonic_time(:millisecond) + state.config.rate_limit_period
     }}
  end

  # Private functions

  defp maybe_report_error(error_code, context, opts, state) do
    cond do
      not state.config.enabled ->
        state

      not should_sample?(state.config.sample_rate) ->
        update_stats(state, :sampled_out)

      rate_limited?(state) ->
        update_stats(state, :rate_limited)

      true ->
        do_report_error(error_code, context, opts, state)
    end
  end

  defp maybe_report_exception(exception, stacktrace, context, opts, state) do
    cond do
      not state.config.enabled ->
        state

      not should_sample?(state.config.sample_rate) ->
        update_stats(state, :sampled_out)

      rate_limited?(state) ->
        update_stats(state, :rate_limited)

      true ->
        do_report_exception(exception, stacktrace, context, opts, state)
    end
  end

  defp do_report_error(error_code, context, opts, state) do
    entry = ErrorCatalog.get(error_code) || %{message: "Unknown error", severity: :error}

    report = build_report(error_code, entry.message, context, opts, state)

    # Send to external service (currently logs only - no errors possible)
    :ok = send_to_external_service(report, state)
    emit_telemetry(:error_reported, %{error_code: error_code, severity: entry.severity})
    state |> update_stats(:reported) |> increment_rate_limit()
  end

  defp do_report_exception(exception, stacktrace, context, opts, state) do
    error_code = "INT-501"
    message = Exception.message(exception)

    enhanced_context =
      context
      |> Map.put(:exception_type, exception.__struct__)
      |> Map.put(:stacktrace, format_stacktrace(stacktrace))

    report = build_report(error_code, message, enhanced_context, opts, state)

    # Send to external service (currently logs only - no errors possible)
    :ok = send_to_external_service(report, state)
    emit_telemetry(:exception_reported, %{exception_type: exception.__struct__})
    state |> update_stats(:reported) |> increment_rate_limit()
  end

  defp build_report(error_code, message, context, opts, state) do
    tags = Keyword.get(opts, :tags, %{})
    user = Keyword.get(opts, :user, state.user_context)
    extra = Keyword.get(opts, :extra, %{})

    %{
      error_code: error_code,
      message: message,
      context: Map.merge(state.extra_context, Map.merge(context, extra)),
      breadcrumbs: Enum.reverse(state.breadcrumbs),
      timestamp: DateTime.utc_now(),
      environment: state.config.environment,
      tags: tags,
      user: user,
      server_name: node() |> to_string(),
      release: Application.spec(:prismatic_api, :vsn) |> to_string()
    }
  end

  defp send_to_external_service(report, state) do
    # In production, this would send to Sentry or similar service
    # For now, log the report
    if state.config.environment == "development" do
      Logger.debug("Error report: #{inspect(report, pretty: true, limit: :infinity)}")
    else
      Logger.info("Error reported: #{report.error_code} - #{report.message}")
    end

    # Simulate sending to external service
    # In a real implementation, this would use an HTTP client
    :ok
  end

  defp format_stacktrace(nil), do: []
  defp format_stacktrace([]), do: []

  defp format_stacktrace(stacktrace) when is_list(stacktrace) do
    Enum.map(stacktrace, fn
      {mod, fun, arity, location} when is_integer(arity) ->
        file = Keyword.get(location, :file, "unknown")
        line = Keyword.get(location, :line, 0)
        "#{inspect(mod)}.#{fun}/#{arity} (#{file}:#{line})"

      {mod, fun, args, location} when is_list(args) ->
        file = Keyword.get(location, :file, "unknown")
        line = Keyword.get(location, :line, 0)
        "#{inspect(mod)}.#{fun}/#{length(args)} (#{file}:#{line})"

      other ->
        inspect(other)
    end)
  end

  defp format_stacktrace(_other), do: []

  defp should_sample?(sample_rate) when sample_rate >= 1.0, do: true
  defp should_sample?(sample_rate) when sample_rate <= 0.0, do: false
  defp should_sample?(sample_rate), do: :rand.uniform() <= sample_rate

  defp should_report?(severity) do
    # Only report errors and above by default
    severity in [:error, :critical]
  end

  defp rate_limited?(state) do
    state.rate_limit_counter >= state.config.rate_limit
  end

  defp increment_rate_limit(state) do
    %{state | rate_limit_counter: state.rate_limit_counter + 1}
  end

  defp update_stats(state, key) do
    %{state | stats: Map.update!(state.stats, key, &(&1 + 1))}
  end

  defp schedule_rate_limit_reset(period) do
    Process.send_after(self(), :reset_rate_limit, period)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_api, :error_reporter, event],
      %{count: 1},
      metadata
    )
  end
end
