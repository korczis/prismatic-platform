# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Mix task — predictive quality command-line interface.
defmodule Mix.Tasks.Quality.Predict do
  @moduledoc """
  Mix task for quality prediction management.

  ARCHER SUPREME Quality Prediction Engine CLI interface.

  ## Usage

      # Get current predictions for all horizons
      mix quality.predict

      # Get prediction for specific horizon
      mix quality.predict --horizon hour_1

      # Get alert status
      mix quality.predict --alert

      # Get model status
      mix quality.predict --model

      # Get dashboard metrics
      mix quality.predict --dashboard

      # Simulate a quality score
      mix quality.predict --simulate 85

      # Force immediate prediction
      mix quality.predict --now

      # Force feature extraction
      mix quality.predict --extract

      # Watch mode (continuous updates)
      mix quality.predict --watch

      # Verbose output
      mix quality.predict --verbose

  ## Options

      --horizon HORIZON   Specific horizon (hour_1, hour_4, hour_24, day_7)
      --alert             Show alert status
      --model             Show model status
      --dashboard         Show dashboard metrics
      --simulate SCORE    Simulate quality score (0-100)
      --now               Force immediate prediction
      --extract           Force feature extraction
      --watch             Continuous monitoring mode
      --verbose           Detailed output
      --json              Output as JSON

  ## DOCTRINE

  NO MERCY, NO DOUBTS - Predict quality with supreme confidence.
  """

  use Mix.Task

  @shortdoc "Quality prediction engine management"

  @impl Mix.Task
  def run(args) do
    {parsed, _remaining, _invalid} =
      OptionParser.parse(args,
        strict: [
          horizon: :string,
          alert: :boolean,
          model: :boolean,
          dashboard: :boolean,
          simulate: :float,
          now: :boolean,
          extract: :boolean,
          watch: :boolean,
          verbose: :boolean,
          json: :boolean
        ]
      )

    # Every handler reads options with Map.get/2, which raises BadMapError on the
    # keyword list OptionParser returns.
    opts = Map.new(parsed)

    # Ensure application is started
    Mix.Task.run("app.start", ["--no-start"])
    Application.ensure_all_started(:prismatic_safety)

    # Small delay for GenServer initialization
    receive do
    after
      500 -> :ok
    end

    cond do
      Map.get(opts, :watch) ->
        run_watch_mode(opts)

      Map.get(opts, :alert) ->
        show_alert_status(opts)

      Map.get(opts, :model) ->
        show_model_status(opts)

      Map.get(opts, :dashboard) ->
        show_dashboard_metrics(opts)

      Map.get(opts, :simulate) ->
        simulate_score(Map.get(opts, :simulate), opts)

      Map.get(opts, :now) ->
        force_prediction(opts)

      Map.get(opts, :extract) ->
        force_extraction(opts)

      Map.get(opts, :horizon) ->
        show_horizon_prediction(Map.get(opts, :horizon), opts)

      true ->
        show_all_predictions(opts)
    end
  end

  defp show_all_predictions(opts) do
    alias Prismatic.Safety.Prediction.QualityPredictionEngine

    case QualityPredictionEngine.get_predictions() do
      {:ok, predictions} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(predictions, pretty: true))
        else
          print_header("QUALITY PREDICTIONS")
          print_predictions(predictions, opts)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get predictions: #{inspect(reason)}")
    end
  end

  defp show_horizon_prediction(horizon_str, opts) do
    alias Prismatic.Safety.Prediction.QualityPredictionEngine

    horizon =
      case horizon_str do
        "short" -> :short
        "medium" -> :medium
        "long" -> :long
        _ -> String.to_existing_atom(horizon_str)
      end

    case QualityPredictionEngine.get_prediction(horizon) do
      {:ok, prediction} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(prediction, pretty: true))
        else
          print_header("QUALITY PREDICTION - #{String.upcase(horizon_str)}")
          print_single_prediction(prediction, opts)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get prediction: #{inspect(reason)}")
    end
  end

  defp show_alert_status(opts) do
    alias Prismatic.Safety.Prediction.QualityPredictionEngine

    case QualityPredictionEngine.get_alert_status() do
      {:ok, status} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(status, pretty: true))
        else
          print_header("ALERT STATUS")
          print_alert_status(status, opts)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get alert status: #{inspect(reason)}")
    end
  end

  defp show_model_status(opts) do
    alias Prismatic.Safety.Prediction.QualityPredictionEngine

    case QualityPredictionEngine.get_model_status() do
      {:ok, status} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(status, pretty: true))
        else
          print_header("MODEL STATUS")
          print_model_status(status)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get model status: #{inspect(reason)}")
    end
  end

  defp show_dashboard_metrics(opts) do
    alias Prismatic.Safety.Prediction.QualityPredictionEngine

    case QualityPredictionEngine.get_dashboard_metrics() do
      {:ok, metrics} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(metrics, pretty: true))
        else
          print_header("DASHBOARD METRICS")
          print_dashboard_metrics(metrics)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get dashboard metrics: #{inspect(reason)}")
    end
  end

  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_score(score, opts) do
    alias Prismatic.Safety.Prediction.QualityPredictionEngine

    case QualityPredictionEngine.simulate_score(score) do
      {:ok, result} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(result, pretty: true))
        else
          print_header("SCORE SIMULATION")
          print_simulation_result(result)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to simulate score: #{inspect(reason)}")
    end
  end

  defp force_prediction(opts) do
    alias Prismatic.Safety.Prediction.QualityPredictionEngine

    Mix.shell().info("Forcing immediate prediction...")

    case QualityPredictionEngine.predict_now() do
      {:ok, predictions} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(predictions, pretty: true))
        else
          print_header("FORCED PREDICTIONS")
          print_predictions(predictions, opts)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to generate predictions: #{inspect(reason)}")
    end
  end

  defp force_extraction(opts) do
    alias Prismatic.Safety.Prediction.QualityPredictionEngine

    Mix.shell().info("Forcing feature extraction...")

    case QualityPredictionEngine.extract_features_now() do
      {:ok, features} ->
        if Map.get(opts, :json) do
          IO.puts(Jason.encode!(features, pretty: true))
        else
          print_header("EXTRACTED FEATURES")
          print_features(features)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to extract features: #{inspect(reason)}")
    end
  end

  defp run_watch_mode(opts) do
    alias Prismatic.Safety.Prediction.QualityPredictionEngine

    interval = 30_000

    Mix.shell().info("Starting watch mode (Ctrl+C to exit)...")
    Mix.shell().info("Refresh interval: #{div(interval, 1000)} seconds\n")

    Stream.iterate(0, &(&1 + 1))
    |> Stream.each(fn iteration ->
      # Clear screen
      IO.write(IO.ANSI.clear() <> IO.ANSI.home())

      print_header("QUALITY PREDICTION MONITOR")
      IO.puts("Iteration: #{iteration + 1} | Time: #{DateTime.utc_now() |> DateTime.to_string()}")
      IO.puts("")

      case QualityPredictionEngine.get_alert_status() do
        {:ok, status} ->
          print_compact_alert_status(status)

        {:error, _} ->
          IO.puts("Error getting status")
      end

      case QualityPredictionEngine.get_current_features() do
        {:ok, features} ->
          print_compact_features(features)

        {:error, _} ->
          IO.puts("Error getting features")
      end

      if Map.get(opts, :verbose) do
        case QualityPredictionEngine.get_predictions() do
          {:ok, predictions} ->
            IO.puts("")
            print_predictions(predictions, opts)

          {:error, _} ->
            :ok
        end
      end

      receive do
      after
        interval -> :ok
      end
    end)
    |> Stream.run()
  end

  # Print helpers

  defp print_header(title) do
    line = String.duplicate("=", 60)
    IO.puts(line)
    IO.puts(String.pad_leading(title, 30 + div(String.length(title), 2)))
    IO.puts(line)
    IO.puts("")
  end

  defp print_predictions(predictions, opts) do
    for prediction <- predictions do
      alert_color = alert_level_color(prediction.alert_level)
      trend_symbol = trend_symbol(prediction.trend)

      IO.puts(
        "#{alert_color}#{String.pad_trailing(to_string(prediction.horizon), 10)}#{IO.ANSI.reset()} | " <>
          "Score: #{format_score(prediction.predicted_score)} | " <>
          "Alert: #{format_alert_level(prediction.alert_level)} | " <>
          "Trend: #{trend_symbol}"
      )

      if Map.get(opts, :verbose) do
        IO.puts("    Target: #{DateTime.to_string(prediction.target_time)}")

        for interval <- prediction.confidence_intervals do
          IO.puts(
            "    #{Float.round(interval.confidence * 100, 0)}% CI: [#{interval.lower}, #{interval.upper}]"
          )
        end

        if prediction.recommendations != [] do
          IO.puts("    Recommendations:")

          for rec <- Enum.take(prediction.recommendations, 3) do
            IO.puts("      - [#{rec.priority}] #{rec.message}")
          end
        end

        IO.puts("")
      end
    end
  end

  defp print_single_prediction(prediction, opts) do
    IO.puts("Horizon: #{prediction.horizon}")
    IO.puts("Target Time: #{DateTime.to_string(prediction.target_time)}")
    IO.puts("")
    IO.puts("Predicted Score: #{format_score(prediction.predicted_score)}")
    IO.puts("Alert Level: #{format_alert_level(prediction.alert_level)}")
    IO.puts("Trend: #{trend_symbol(prediction.trend)} #{prediction.trend}")
    IO.puts("")

    IO.puts("Confidence Intervals:")

    for interval <- prediction.confidence_intervals do
      IO.puts(
        "  #{Float.round(interval.confidence * 100, 0)}%: [#{interval.lower}, #{interval.upper}]"
      )
    end

    IO.puts("")
    IO.puts("Model: #{prediction.model_type}")
    IO.puts("Features Used: #{Enum.join(prediction.features_used, ", ")}")

    if Map.get(opts, :verbose) and prediction.recommendations != [] do
      IO.puts("")
      IO.puts("Recommendations:")

      for rec <- prediction.recommendations do
        IO.puts("  [#{rec.priority}] #{rec.type}")
        IO.puts("    #{rec.message}")
        IO.puts("    Action: #{rec.action}")
      end
    end
  end

  defp print_alert_status(status, _opts) do
    IO.puts("Current Alert Level: #{format_alert_level(status.level)}")
    IO.puts("Timestamp: #{DateTime.to_string(status.timestamp)}")
    IO.puts("")

    if status.critical_predictions != [] do
      IO.puts("Critical Predictions:")

      for pred <- status.critical_predictions do
        IO.puts(
          "  - #{pred.horizon}: #{format_score(pred.predicted_score)} (#{pred.alert_level})"
        )
      end

      IO.puts("")
    end

    if status.recommendations != [] do
      IO.puts("Top Recommendations:")

      for rec <- Enum.take(status.recommendations, 5) do
        IO.puts("  [#{rec.priority}] #{rec.message}")
      end
    end
  end

  defp print_compact_alert_status(status) do
    IO.puts("Alert Level: #{format_alert_level(status.level)}")

    if status.critical_predictions != [] do
      IO.puts("Critical: #{length(status.critical_predictions)} predictions")
    end
  end

  defp print_model_status(status) do
    IO.puts("Training Samples: #{status.training_samples}")
    IO.puts("Model Accuracy: #{Float.round(status.model_accuracy * 100, 1)}%")

    if status.last_update do
      IO.puts("Last Update: #{DateTime.to_string(status.last_update)}")
    end

    IO.puts("")
    IO.puts("Parameters:")
    IO.puts("  EWMA Alpha: #{status.parameters.ewma_alpha}")
    IO.puts("  Holt-Winters Alpha: #{status.parameters.holt_winters_alpha}")
    IO.puts("  Holt-Winters Beta: #{status.parameters.holt_winters_beta}")
    IO.puts("  Seasonality Period: #{status.parameters.seasonality_period}h")
  end

  defp print_dashboard_metrics(metrics) do
    IO.puts("Alert Level: #{format_alert_level(metrics.current_alert_level)}")
    IO.puts("")

    IO.puts("Predictions:")

    for pred <- metrics.predictions do
      IO.puts(
        "  #{String.pad_trailing(to_string(pred.horizon), 10)} | " <>
          "#{format_score(pred.predicted_score)} | " <>
          "#{format_alert_level(pred.alert_level)} | " <>
          "#{trend_symbol(pred.trend)}"
      )
    end

    IO.puts("")
    IO.puts("Current Features:")
    IO.puts("  Quality Score: #{metrics.features.quality_score || "N/A"}")
    IO.puts("  Violations: #{metrics.features.violation_count}")
    IO.puts("  Integration Health: #{format_percent(metrics.features.integration_health)}")
    IO.puts("  Failure Rate: #{Float.round(metrics.features.failure_rate * 100, 1)}%")
    IO.puts("  Healing Rate: #{Float.round(metrics.features.healing_rate * 100, 1)}%")
    IO.puts("")

    IO.puts("Model:")
    IO.puts("  Accuracy: #{Float.round(metrics.model.accuracy * 100, 1)}%")
    IO.puts("  Training Samples: #{metrics.model.training_samples}")
    IO.puts("  Trend: #{Float.round(metrics.model.trend, 3)}")
    IO.puts("")

    IO.puts("Statistics:")
    IO.puts("  Predictions Generated: #{metrics.statistics.prediction_count}")
    IO.puts("  Alerts Triggered: #{metrics.statistics.alert_count}")
    IO.puts("  Uptime: #{Float.round(metrics.statistics.uptime_hours, 1)}h")
  end

  defp print_features(features) do
    IO.puts("Timestamp: #{DateTime.to_string(features.timestamp)}")
    IO.puts("")
    IO.puts("Quality Score: #{features.quality_score || "N/A"}")
    IO.puts("Violation Count: #{features.violation_count}")
    IO.puts("Trend Direction: #{features.trend_direction}")
    IO.puts("")
    IO.puts("Integration Health: #{format_percent(features.integration_health)}")
    IO.puts("Coupling Score: #{format_decimal(features.coupling_score)}")
    IO.puts("Healing Rate: #{Float.round(features.healing_rate * 100, 1)}%")
    IO.puts("Failure Rate: #{Float.round(features.failure_rate * 100, 1)}%")
    IO.puts("")
    IO.puts("Memory Usage: #{Float.round(features.memory_usage * 100, 1)}%")
    IO.puts("Process Count: #{features.process_count}")
  end

  defp print_compact_features(features) do
    IO.puts("")
    IO.puts("Features:")

    IO.puts(
      "  Score: #{features.quality_score || "N/A"} | " <>
        "Violations: #{features.violation_count} | " <>
        "Trend: #{features.trend_direction}"
    )

    IO.puts(
      "  Health: #{format_percent(features.integration_health)} | " <>
        "Failures: #{Float.round(features.failure_rate * 100, 1)}% | " <>
        "Memory: #{Float.round(features.memory_usage * 100, 1)}%"
    )
  end

  defp print_simulation_result(result) do
    IO.puts("Simulated Score: #{result.simulated_score}")
    IO.puts("Alert Level: #{format_alert_level(result.alert_level)}")
    IO.puts("Would Trigger Evolution: #{result.would_trigger_evolution}")
    IO.puts("")

    IO.puts("Confidence Intervals (1h horizon):")

    for interval <- result.confidence_intervals do
      IO.puts(
        "  #{Float.round(interval.confidence * 100, 0)}%: [#{interval.lower}, #{interval.upper}]"
      )
    end

    if result.recommendations != [] do
      IO.puts("")
      IO.puts("Recommendations:")

      for rec <- result.recommendations do
        IO.puts("  [#{rec.priority}] #{rec.message}")
      end
    end
  end

  # integration_health and coupling_score are nil when CrossAppIntegrationMapper is not
  # running: print that they were not measured instead of crashing in Float.round/2.
  defp format_percent(nil), do: "unmeasured"
  defp format_percent(value) when is_number(value), do: "#{Float.round(value * 100.0, 1)}%"

  defp format_decimal(nil), do: "unmeasured"
  defp format_decimal(value) when is_number(value), do: "#{Float.round(value / 1.0, 3)}"

  defp format_score(score) do
    color =
      cond do
        score >= 99 -> IO.ANSI.green()
        score >= 95 -> IO.ANSI.cyan()
        score >= 90 -> IO.ANSI.yellow()
        score >= 80 -> IO.ANSI.red()
        true -> IO.ANSI.red() <> IO.ANSI.bright()
      end

    "#{color}#{Float.round(score, 1)}#{IO.ANSI.reset()}"
  end

  defp format_alert_level(level) do
    color = alert_level_color(level)
    symbol = alert_level_symbol(level)
    "#{color}#{symbol} #{String.upcase(to_string(level))}#{IO.ANSI.reset()}"
  end

  defp alert_level_color(level) do
    case level do
      :optimal -> IO.ANSI.green()
      :watch -> IO.ANSI.cyan()
      :warning -> IO.ANSI.yellow()
      :critical -> IO.ANSI.red()
      :emergency -> IO.ANSI.red() <> IO.ANSI.bright()
    end
  end

  defp alert_level_symbol(level) do
    case level do
      :optimal -> "[OK]"
      :watch -> "[!]"
      :warning -> "[!!]"
      :critical -> "[!!!]"
      :emergency -> "[EMERGENCY]"
    end
  end

  defp trend_symbol(trend) do
    case trend do
      :improving -> IO.ANSI.green() <> "^" <> IO.ANSI.reset()
      :stable -> IO.ANSI.cyan() <> "-" <> IO.ANSI.reset()
      :degrading -> IO.ANSI.yellow() <> "v" <> IO.ANSI.reset()
      :critical -> IO.ANSI.red() <> "V" <> IO.ANSI.reset()
    end
  end
end
