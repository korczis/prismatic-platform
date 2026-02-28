defmodule PrismaticWeb.AnalyticsMlRegressionTest do
  @moduledoc """
  Regression test suite for ML Analytics Dashboard.

  Comprehensive coverage of the extended ML analytics functionality including:
  - ML-specific metrics display
  - Model comparison dashboard
  - Dataset quality monitoring
  - Recent predictions table
  - Model deployment status
  - Training history visualization
  - Confusion matrix and advanced metrics
  - Feature analysis deep dive

  This test suite ensures that the ML analytics page properly displays all
  machine learning operational data and that all navigation links are properly configured.
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "ML Analytics: Core Metrics" do
    test "mounts ML analytics dashboard successfully", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      # Page title should indicate ML analytics
      assert html =~ "ML Analytics" or html =~ "Model Accuracy"
      assert view.assigns.analytics_type == "ml"
    end

    test "displays model accuracy metric card", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      model_accuracy = Map.get(view.assigns[:metrics] || %{}, :model_accuracy)
      assert model_accuracy
      assert html =~ "Model Accuracy"
      assert html =~ "#{model_accuracy}%"

      # Model accuracy should be in realistic range (92.5-97.5%)
      assert model_accuracy >= 92.5 and model_accuracy <= 97.5
    end

    test "displays training progress metric", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      training_progress = Map.get(view.assigns[:metrics] || %{}, :training_progress)
      assert training_progress
      assert html =~ "Training Progress"
      assert html =~ "#{training_progress}%"

      # Training progress should be 0-100%
      assert training_progress >= 0 and training_progress <= 100
    end

    test "displays predictions today count", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      predictions_today = Map.get(view.assigns[:metrics] || %{}, :predictions_today)
      assert predictions_today
      assert html =~ "Predictions Today"

      # Should be a reasonable number of predictions
      assert predictions_today >= 10_000
    end

    test "displays data quality score", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      data_quality = Map.get(view.assigns[:metrics] || %{}, :training_data_quality)
      assert data_quality
      assert html =~ "Data Quality" or html =~ "#{data_quality}"

      # Data quality should be high (94-98%)
      assert data_quality >= 94.0 and data_quality <= 98.0
    end
  end

  describe "ML Analytics: Feature Importance" do
    test "displays feature importance list", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      feature_importance = Map.get(view.assigns[:metrics] || %{}, :feature_importance)
      assert is_list(feature_importance)
      assert length(feature_importance) >= 4

      assert html =~ "Feature Importance"
    end

    test "shows feature names and importance scores", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      feature_importance = Map.get(view.assigns[:metrics] || %{}, :feature_importance)
      first_feature = List.first(feature_importance)

      assert first_feature.feature
      assert first_feature.importance
      assert html =~ first_feature.feature
    end

    test "displays importance as percentage with progress bars", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      feature_importance = Map.get(view.assigns[:metrics] || %{}, :feature_importance)

      Enum.each(feature_importance, fn feature ->
        percentage = Float.round(feature.importance * 100, 1)
        assert html =~ "#{percentage}%"
      end)

      # Progress bars should be present
      assert html =~ "bg-purple-600" or html =~ "rounded-full"
    end

    test "features have correlation and impact metadata", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/ml")

      feature_importance = Map.get(view.assigns[:metrics] || %{}, :feature_importance)
      first_feature = List.first(feature_importance)

      assert Map.has_key?(first_feature, :correlation)
      assert Map.has_key?(first_feature, :impact)
      assert first_feature.correlation >= 0 and first_feature.correlation <= 1
    end
  end

  describe "ML Analytics: Model Performance" do
    test "displays precision metric", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      precision = Map.get(view.assigns[:metrics] || %{}, :model_performance)[:precision]
      assert precision
      assert html =~ "Precision"
      assert html =~ "#{precision}"

      # Precision should be high
      assert precision >= 0.91 and precision <= 0.99
    end

    test "displays recall metric", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      recall = Map.get(view.assigns[:metrics] || %{}, :model_performance)[:recall]
      assert recall
      assert html =~ "Recall"
      assert html =~ "#{recall}"

      # Recall should be high
      assert recall >= 0.89 and recall <= 0.98
    end

    test "displays F1 score", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      f1_score = Map.get(view.assigns[:metrics] || %{}, :model_performance)[:f1_score]
      assert f1_score
      assert html =~ "F1 Score"
      assert html =~ "#{f1_score}"

      # F1 score should be high
      assert f1_score >= 0.90 and f1_score <= 0.98
    end

    test "displays AUC-ROC score", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      auc_roc = Map.get(view.assigns[:metrics] || %{}, :model_performance)[:auc_roc]
      assert auc_roc
      assert html =~ "AUC-ROC"

      # AUC-ROC should be very high
      assert auc_roc >= 0.92 and auc_roc <= 0.98
    end

    test "displays Matthews Correlation Coefficient", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      matthews = Map.get(view.assigns[:metrics] || %{}, :model_performance)[:matthews_correlation]
      assert matthews
      assert html =~ "Matthews"

      # Matthews correlation should be high
      assert matthews >= 0.85 and matthews <= 0.97
    end
  end

  describe "ML Analytics: Model Comparison Dashboard" do
    test "displays multiple models for comparison", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      model_comparison = Map.get(view.assigns[:metrics] || %{}, :model_comparison)
      assert is_list(model_comparison)
      assert length(model_comparison) >= 4

      assert html =~ "Model Comparison"
    end

    test "shows model names, accuracy, type, and status", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      model_comparison = Map.get(view.assigns[:metrics] || %{}, :model_comparison)
      first_model = List.first(model_comparison)

      assert first_model.name
      assert first_model.accuracy
      assert first_model.type
      assert first_model.status

      assert html =~ first_model.name
      assert html =~ "#{first_model.accuracy}%"
    end

    test "displays model versions", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      model_comparison = Map.get(view.assigns[:metrics] || %{}, :model_comparison)

      Enum.each(model_comparison, fn model ->
        assert model.version
        assert html =~ model.version
      end)
    end

    test "shows status badges for active/training/archived models", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      model_comparison = Map.get(view.assigns[:metrics] || %{}, :model_comparison)
      statuses = Enum.map(model_comparison, & &1.status)

      assert "active" in statuses
      assert html =~ "bg-green-100" or html =~ "bg-yellow-100"
    end

    test "model cards have navigation links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")

      # Navigation links should be present
      assert html =~ "navigate=" or html =~ "phx-click"
      assert html =~ "/analytics/ml/models/"
    end
  end

  describe "ML Analytics: Dataset Quality Monitoring" do
    test "displays total sample counts", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      dataset_quality = Map.get(view.assigns[:metrics] || %{}, :dataset_quality)
      assert Map.get(dataset_quality, :total_samples) == 2_450_000
      assert Map.get(dataset_quality, :training_samples) == 1_715_000
      assert Map.get(dataset_quality, :validation_samples) == 490_000
      assert Map.get(dataset_quality, :test_samples) == 245_000

      assert html =~ "Training Samples"
      assert html =~ "Validation Samples"
    end

    test "displays missing values rate", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      missing_values = Map.get(view.assigns[:metrics] || %{}, :dataset_quality)[:missing_values]
      assert missing_values
      assert html =~ "Missing Values"

      # Missing values should be low
      assert missing_values >= 0.0 and missing_values <= 2.5
    end

    test "displays data drift score", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      drift_score = Map.get(view.assigns[:metrics] || %{}, :dataset_quality)[:data_drift_score]
      assert drift_score
      assert html =~ "Data Drift"

      # Drift score should be reasonable
      assert drift_score >= 0.15 and drift_score <= 0.40
    end

    test "displays outliers detected count", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      outliers = Map.get(view.assigns[:metrics] || %{}, :dataset_quality)[:outliers_detected]
      assert outliers
      assert html =~ "Outliers"

      # Should detect some outliers
      assert outliers >= 200 and outliers <= 1700
    end

    test "dataset metrics have color-coded status indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")

      # Color coding based on thresholds
      assert html =~ "text-green-600" or html =~ "text-yellow-600" or html =~ "text-red-600"
    end
  end

  describe "ML Analytics: Recent Predictions" do
    test "displays list of recent predictions", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      recent_predictions = Map.get(view.assigns[:metrics] || %{}, :recent_predictions)
      assert is_list(recent_predictions)
      assert length(recent_predictions) >= 4

      assert html =~ "Recent Predictions"
    end

    test "shows prediction confidence scores", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      recent_predictions = Map.get(view.assigns[:metrics] || %{}, :recent_predictions)
      first_prediction = List.first(recent_predictions)

      assert first_prediction.confidence
      confidence_pct = Float.round(first_prediction.confidence * 100, 1)
      assert html =~ "#{confidence_pct}%"

      # Confidence should be high
      assert first_prediction.confidence >= 0.85 and first_prediction.confidence <= 0.99
    end

    test "displays prediction results (positive/negative/uncertain)", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      recent_predictions = Map.get(view.assigns[:metrics] || %{}, :recent_predictions)
      results = Enum.map(recent_predictions, & &1.result)

      assert "positive" in results or "negative" in results or "uncertain" in results
      assert html =~ "positive" or html =~ "negative"
    end

    test "shows prediction timestamps", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/ml")

      recent_predictions = Map.get(view.assigns[:metrics] || %{}, :recent_predictions)
      first_prediction = List.first(recent_predictions)

      assert %DateTime{} = first_prediction.timestamp
    end

    test "predictions have navigation links to detail pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")

      assert html =~ "/analytics/ml/predictions/"
    end
  end

  describe "ML Analytics: Model Deployment Status" do
    test "displays production and staging model counts", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      deployment = Map.get(view.assigns[:metrics] || %{}, :deployment_status)
      assert Map.get(deployment, :production_models) == 3
      assert Map.get(deployment, :staging_models) == 2
      assert Map.get(deployment, :development_models) == 5

      assert html =~ "Production"
      assert html =~ "Staging"
    end

    test "shows total endpoints count", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/ml")

      endpoints = Map.get(view.assigns[:metrics] || %{}, :deployment_status)[:total_endpoints]
      assert endpoints == 8
    end

    test "displays active requests metric", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      active_requests = Map.get(view.assigns[:metrics] || %{}, :deployment_status)[:active_requests]
      assert active_requests
      assert html =~ "Active Requests"

      # Should be a reasonable number
      assert active_requests >= 5_000 and active_requests <= 20_000
    end

    test "shows average response time", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      avg_response_time = Map.get(view.assigns[:metrics] || %{}, :deployment_status)[:avg_response_time]
      assert avg_response_time
      assert html =~ "Response Time"
      assert html =~ "#{avg_response_time}ms"

      # Response time should be reasonable
      assert avg_response_time >= 25.0 and avg_response_time <= 40.0
    end

    test "displays uptime percentage", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      uptime = Map.get(view.assigns[:metrics] || %{}, :deployment_status)[:uptime_percentage]
      assert uptime
      assert html =~ "Uptime"
      assert html =~ "#{uptime}%"

      # Uptime should be very high
      assert uptime >= 99.7 and uptime <= 99.95
    end
  end

  describe "ML Analytics: Training History" do
    test "displays training history epochs", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      training_history = Map.get(view.assigns[:metrics] || %{}, :training_history)
      assert is_list(training_history)
      assert length(training_history) == 4

      assert html =~ "Training History"
    end

    test "shows training accuracy per epoch", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      training_history = Map.get(view.assigns[:metrics] || %{}, :training_history)
      last_epoch = List.last(training_history)

      assert last_epoch.accuracy == 96.1
      assert html =~ "Training Acc:"
    end

    test "displays validation accuracy per epoch", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      training_history = Map.get(view.assigns[:metrics] || %{}, :training_history)
      last_epoch = List.last(training_history)

      assert last_epoch.val_accuracy == 95.4
      assert html =~ "Val Acc:"
    end

    test "shows training and validation loss", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      training_history = Map.get(view.assigns[:metrics] || %{}, :training_history)
      last_epoch = List.last(training_history)

      assert last_epoch.loss == 0.125
      assert last_epoch.val_loss == 0.158
      assert html =~ "Training Loss:"
      assert html =~ "Val Loss:"
    end

    test "displays epoch duration", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/ml")

      training_history = Map.get(view.assigns[:metrics] || %{}, :training_history)

      Enum.each(training_history, fn epoch ->
        assert epoch.duration >= 45 and epoch.duration <= 52
      end)
    end

    test "training epochs have navigation links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")

      assert html =~ "/analytics/ml/training/epoch/"
    end
  end

  describe "ML Analytics: Confusion Matrix" do
    test "displays confusion matrix values", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      confusion_matrix = Map.get(view.assigns[:metrics] || %{}, :confusion_matrix)
      assert Map.get(confusion_matrix, :true_positive) == 1850
      assert Map.get(confusion_matrix, :false_positive) == 120
      assert Map.get(confusion_matrix, :true_negative) == 1920
      assert Map.get(confusion_matrix, :false_negative) == 110
      assert Map.get(confusion_matrix, :total_samples) == 4000

      assert html =~ "Confusion Matrix"
      assert html =~ "1850"
      assert html =~ "120"
      assert html =~ "1920"
      assert html =~ "110"
    end

    test "confusion matrix cells have color coding", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")

      # Different cells should have different colors
      # True positive
      assert html =~ "bg-green-100"
      # False positive
      assert html =~ "bg-red-100"
      # False negative
      assert html =~ "bg-orange-100"
      # True negative
      assert html =~ "bg-blue-100"
    end

    test "confusion matrix cells have navigation links", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")

      assert html =~ "/analytics/ml/metrics/true-positive"
      assert html =~ "/analytics/ml/metrics/false-positive"
      assert html =~ "/analytics/ml/metrics/true-negative"
      assert html =~ "/analytics/ml/metrics/false-negative"
    end

    test "displays calculated specificity", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      confusion_matrix = Map.get(view.assigns[:metrics] || %{}, :confusion_matrix)
      tn = Map.get(confusion_matrix, :true_negative)
      fp = Map.get(confusion_matrix, :false_positive)

      specificity = Float.round(tn / (tn + fp), 3)
      assert html =~ "Specificity"
      assert html =~ "#{specificity}"

      # Specificity should be high
      assert specificity >= 0.90
    end
  end

  describe "ML Analytics: Feature Analysis Deep Dive" do
    test "displays feature analysis for all features", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      feature_analysis = Map.get(view.assigns[:metrics] || %{}, :feature_analysis)
      assert is_list(feature_analysis)
      assert length(feature_analysis) == 4

      assert html =~ "Feature Analysis"
    end

    test "shows feature types (numerical/categorical)", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      feature_analysis = Map.get(view.assigns[:metrics] || %{}, :feature_analysis)
      types = Enum.map(feature_analysis, & &1.type)

      assert "numerical" in types
      assert "categorical" in types
      assert html =~ "numerical" or html =~ "categorical"
    end

    test "displays feature importance scores", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      feature_analysis = Map.get(view.assigns[:metrics] || %{}, :feature_analysis)
      first_feature = List.first(feature_analysis)

      assert first_feature.importance == 0.34
      importance_pct = Float.round(first_feature.importance * 100, 1)
      assert html =~ "#{importance_pct}%"
    end

    test "shows distribution types", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      feature_analysis = Map.get(view.assigns[:metrics] || %{}, :feature_analysis)
      distributions = Enum.map(feature_analysis, & &1.distribution)

      assert "normal" in distributions
      assert "log_normal" in distributions
      assert html =~ "Distribution:"
    end

    test "displays missing value rates", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      feature_analysis = Map.get(view.assigns[:metrics] || %{}, :feature_analysis)

      Enum.each(feature_analysis, fn feature ->
        assert feature.missing_rate >= 0.0 and feature.missing_rate <= 0.1
      end)

      assert html =~ "Missing Rate:"
    end

    test "shows unique value counts", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      feature_analysis = Map.get(view.assigns[:metrics] || %{}, :feature_analysis)
      first_feature = List.first(feature_analysis)

      assert first_feature.unique_values == 15_420
      assert html =~ "Unique Values:"
    end

    test "features have navigation links to detail pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")

      assert html =~ "/analytics/ml/features/"
    end
  end

  describe "ML Analytics: Real-time Updates" do
    test "updates ML metrics in real-time", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/ml")

      initial_metrics = view.assigns.metrics

      # Wait for update cycle
      :timer.sleep(2100)

      current_metrics = view.assigns.metrics

      # Metrics should be updated
      assert is_map(current_metrics)
      assert Map.get(current_metrics, :model_accuracy)
    end

    test "pushes chart update events for ML data", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/ml")

      # Trigger update
      send(view.pid, :update_analytics)
      :timer.sleep(100)

      # Process should still be alive
      assert Process.alive?(view.pid)
      assert is_map(view.assigns.metrics)
    end

    test "maintains historical data for ML accuracy", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/ml")

      # Trigger multiple updates
      Enum.each(1..5, fn _ ->
        send(view.pid, :update_analytics)
        :timer.sleep(100)
      end)

      historical = view.assigns.historical_data
      assert is_list(historical)
      assert length(historical) >= 5
    end

    test "handles concurrent ML analytics updates", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/analytics/ml")

      # Send rapid updates
      Enum.each(1..10, fn _ ->
        send(view.pid, :update_analytics)
      end)

      :timer.sleep(300)

      # Should handle gracefully
      assert Process.alive?(view.pid)
      assert is_map(view.assigns.metrics)
    end
  end

  describe "ML Analytics: Integration Flow" do
    test "complete ML analytics dashboard lifecycle", %{conn: conn} do
      # Mount ML analytics
      {:ok, view, html} = live(conn, "/analytics/ml")

      # Verify all major sections are present
      assert html =~ "Model Accuracy"
      assert html =~ "Feature Importance"
      assert html =~ "Model Performance"
      assert html =~ "Model Comparison"
      assert html =~ "Dataset Quality"
      assert html =~ "Recent Predictions"
      assert html =~ "Deployment Status"
      assert html =~ "Training History"
      assert html =~ "Confusion Matrix"
      assert html =~ "Feature Analysis"

      # Verify data is loaded
      assert Map.get(view.assigns[:metrics] || %{}, :model_accuracy)
      assert Map.get(view.assigns[:metrics] || %{}, :feature_importance) != []
      assert Map.get(view.assigns[:metrics] || %{}, :model_comparison) != []
      assert Map.get(view.assigns[:metrics] || %{}, :recent_predictions) != []

      # Trigger update and verify still functional
      send(view.pid, :update_analytics)
      :timer.sleep(100)

      assert Process.alive?(view.pid)
      assert is_map(view.assigns.metrics)
    end

    test "all navigation links are properly formatted", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")

      # Verify navigation paths
      assert html =~ ~s(navigate=)
      assert html =~ "/analytics/ml/models/"
      assert html =~ "/analytics/ml/datasets/"
      assert html =~ "/analytics/ml/predictions"
      assert html =~ "/analytics/ml/deployment/"
      assert html =~ "/analytics/ml/training/"
      assert html =~ "/analytics/ml/metrics/"
      assert html =~ "/analytics/ml/features/"
    end

    test "displays chart with ML-specific configuration", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/analytics/ml")

      # Chart should be configured for ML data
      assert html =~ "analytics-chart"
      assert html =~ "phx-hook=\"AnalyticsChart\""
      assert html =~ "Model Accuracy Trend"
    end

    test "formats large numbers in ML context", %{conn: conn} do
      {:ok, view, html} = live(conn, "/analytics/ml")

      predictions_today = Map.get(view.assigns[:metrics] || %{}, :predictions_today)

      # Should format large numbers with K/M suffix
      if predictions_today >= 1_000_000 do
        assert html =~ "M"
      else
        if predictions_today >= 1_000 do
          assert html =~ "K"
        end
      end
    end
  end
end
