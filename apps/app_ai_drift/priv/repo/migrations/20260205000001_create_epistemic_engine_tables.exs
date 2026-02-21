defmodule AppAiDrift.Repo.Migrations.CreateEpistemicEngineTables do
  use Ecto.Migration

  def change do
    # Epistemic state transitions table
    # Stores the complete epistemic state at each transition
    create table(:ai_drift_epistemic_states, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :state_id, :string, null: false  # Unique identifier for this state
      add :previous_state_id, :string      # Link to previous state for transitions
      add :state_type, :string, null: false  # nominal, degraded, bifurcating, recovering

      # Core epistemic values
      add :confidence, :float, null: false
      add :uncertainty, :float, null: false
      add :entropy, :float, null: false
      add :coherence, :float, null: false  # Internal consistency measure

      # State vector (high-dimensional epistemic representation)
      add :state_vector, {:array, :float}, null: false
      add :state_dimensions, :integer, null: false

      # Evidence tracking
      add :evidence_count, :integer, null: false
      add :contradiction_count, :integer, default: 0
      add :signal_strength, :float, null: false

      # Timing
      add :observed_at, :utc_datetime_usec, null: false
      add :transition_duration_ms, :integer  # Time from previous state

      # Metadata
      add :metadata, :map, default: %{}
      add :feature_snapshot, :map  # Current feature values at this state

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_epistemic_states, [:tenant_id, :system_id])
    create index(:ai_drift_epistemic_states, [:state_id])
    create index(:ai_drift_epistemic_states, [:previous_state_id])
    create index(:ai_drift_epistemic_states, [:state_type])
    create index(:ai_drift_epistemic_states, [:observed_at])
    create index(:ai_drift_epistemic_states, [:confidence])
    create index(:ai_drift_epistemic_states, [:tenant_id, :system_id, :observed_at])

    # Bifurcation windows table
    # Tracks periods of epistemic bifurcation
    create table(:ai_drift_bifurcation_windows, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :window_id, :string, null: false  # Unique identifier for this window

      # Window boundaries
      add :start_state_id, :string, null: false  # Reference to epistemic state
      add :end_state_id, :string               # NULL if still open
      add :started_at, :utc_datetime_usec, null: false
      add :ended_at, :utc_datetime_usec        # NULL if still open
      add :duration_ms, :integer               # NULL if still open

      # Bifurcation characteristics
      add :bifurcation_type, :string, null: false  # divergent, oscillating, chaotic, unstable
      add :branch_count, :integer, null: false, default: 2  # Number of epistemic branches
      add :max_divergence, :float, null: false    # Maximum distance between branches
      add :oscillation_frequency, :float          # For oscillating bifurcations

      # Resolution
      add :resolution_type, :string  # convergence, timeout, intervention, forced
      add :resolved_to_state_id, :string  # Which epistemic state was chosen
      add :resolution_confidence, :float

      # Impact metrics
      add :decisions_affected, :integer, default: 0
      add :risk_accumulation, :float, default: 0.0
      add :stability_impact, :float  # Impact on system stability

      # Status
      add :status, :string, null: false, default: "open"  # open, closed, intervened
      add :requires_intervention, :boolean, default: false
      add :intervention_notes, :text

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:ai_drift_bifurcation_windows, [:tenant_id, :system_id, :window_id])
    create index(:ai_drift_bifurcation_windows, [:tenant_id, :system_id])
    create index(:ai_drift_bifurcation_windows, [:status])
    create index(:ai_drift_bifurcation_windows, [:started_at])
    create index(:ai_drift_bifurcation_windows, [:bifurcation_type])
    create index(:ai_drift_bifurcation_windows, [:requires_intervention])

    # Epistemic evidence table
    # Stores deterministic evidence/reasons for state transitions
    create table(:ai_drift_epistemic_evidence, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :state_id, :string, null: false  # Reference to epistemic state
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false

      # Evidence details
      add :evidence_type, :string, null: false  # metric, threshold, pattern, anomaly, rule
      add :evidence_source, :string, null: false  # Component that generated evidence
      add :evidence_key, :string, null: false    # Unique key for this evidence type
      add :evidence_value, :map, null: false     # Structured evidence data

      # Deterministic reasoning
      add :rule_triggered, :string              # Which rule/threshold was triggered
      add :threshold_value, :float              # If threshold-based
      add :actual_value, :float                 # Observed value
      add :deviation, :float                    # Deviation from expected

      # Evidence strength
      add :weight, :float, null: false, default: 1.0
      add :confidence, :float, null: false
      add :contradicts, {:array, :string}, default: []  # IDs of contradicting evidence

      # Timing
      add :observed_at, :utc_datetime_usec, null: false
      add :valid_until, :utc_datetime_usec      # For time-bounded evidence

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_epistemic_evidence, [:state_id])
    create index(:ai_drift_epistemic_evidence, [:tenant_id, :system_id])
    create index(:ai_drift_epistemic_evidence, [:evidence_type])
    create index(:ai_drift_epistemic_evidence, [:observed_at])
    create index(:ai_drift_epistemic_evidence, [:evidence_key])

    # Persistence windows table
    # Manages hysteresis and persistence requirements
    create table(:ai_drift_persistence_windows, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false

      # Window configuration
      add :window_type, :string, null: false  # hysteresis, debounce, smoothing
      add :metric_key, :string, null: false   # Which metric this applies to
      add :window_size_ms, :integer, null: false
      add :minimum_samples, :integer, null: false

      # Current window state
      add :current_value, :float
      add :window_started_at, :utc_datetime_usec
      add :samples_collected, :integer, default: 0
      add :values_buffer, {:array, :float}, default: []

      # Thresholds
      add :activation_threshold, :float, null: false
      add :deactivation_threshold, :float      # For hysteresis
      add :current_state, :string, null: false  # active, inactive, transitioning

      # Statistics
      add :mean_value, :float
      add :std_deviation, :float
      add :min_value, :float
      add :max_value, :float

      # State changes
      add :last_state_change_at, :utc_datetime_usec
      add :state_changes_count, :integer, default: 0

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:ai_drift_persistence_windows, [:tenant_id, :system_id, :metric_key])
    create index(:ai_drift_persistence_windows, [:window_type])
    create index(:ai_drift_persistence_windows, [:current_state])

    # Epistemic trajectories table
    # Stores predicted/projected epistemic paths
    create table(:ai_drift_epistemic_trajectories, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :current_state_id, :string, null: false  # Starting epistemic state

      # Trajectory details
      add :trajectory_id, :string, null: false
      add :projection_horizon_ms, :integer, null: false
      add :trajectory_points, {:array, :map}, null: false  # Array of {time, state_vector}
      add :confidence_bounds, {:array, :float}, null: false  # Upper/lower confidence

      # Predictions
      add :predicted_state_type, :string  # What state we expect to reach
      add :bifurcation_probability, :float
      add :stability_probability, :float
      add :intervention_recommended, :boolean, default: false

      # Validation
      add :actual_trajectory, {:array, :map}, default: []  # What actually happened
      add :prediction_error, :float
      add :validated_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_epistemic_trajectories, [:tenant_id, :system_id])
    create index(:ai_drift_epistemic_trajectories, [:current_state_id])
    create index(:ai_drift_epistemic_trajectories, [:trajectory_id])

    # Epistemic narrative table (Optional - for LLM-rendered explanations)
    create table(:ai_drift_epistemic_narratives, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :state_id, :string  # Can reference a state
      add :window_id, :string  # Or a bifurcation window
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false

      # Narrative details
      add :narrative_type, :string, null: false  # explanation, summary, alert, report
      add :audience, :string, null: false        # technical, executive, operator
      add :content, :text, null: false
      add :key_insights, {:array, :string}, default: []

      # Generation metadata
      add :generated_by, :string  # LLM model used
      add :generation_params, :map
      add :generation_latency_ms, :integer

      # Review status
      add :reviewed, :boolean, default: false
      add :reviewed_by, :string
      add :reviewed_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_epistemic_narratives, [:state_id])
    create index(:ai_drift_epistemic_narratives, [:window_id])
    create index(:ai_drift_epistemic_narratives, [:tenant_id, :system_id])
    create index(:ai_drift_epistemic_narratives, [:narrative_type])

    # Performance optimization: Create a materialized view for active bifurcations
    execute """
    CREATE MATERIALIZED VIEW IF NOT EXISTS active_bifurcations AS
    SELECT
      bw.tenant_id,
      bw.system_id,
      bw.window_id,
      bw.started_at,
      bw.bifurcation_type,
      bw.branch_count,
      bw.max_divergence,
      es.confidence as current_confidence,
      es.uncertainty as current_uncertainty,
      COUNT(DISTINCT ee.id) as evidence_count
    FROM ai_drift_bifurcation_windows bw
    LEFT JOIN ai_drift_epistemic_states es
      ON es.state_id = bw.start_state_id
    LEFT JOIN ai_drift_epistemic_evidence ee
      ON ee.state_id = es.state_id
    WHERE bw.status = 'open'
    GROUP BY
      bw.tenant_id, bw.system_id, bw.window_id,
      bw.started_at, bw.bifurcation_type, bw.branch_count,
      bw.max_divergence, es.confidence, es.uncertainty
    WITH DATA;
    """, "DROP MATERIALIZED VIEW IF EXISTS active_bifurcations;"

    # Create index on the materialized view
    execute """
    CREATE UNIQUE INDEX IF NOT EXISTS active_bifurcations_idx
    ON active_bifurcations (tenant_id, system_id, window_id);
    """, ""

    # Create refresh function for materialized view
    execute """
    CREATE OR REPLACE FUNCTION refresh_active_bifurcations()
    RETURNS trigger AS $$
    BEGIN
      REFRESH MATERIALIZED VIEW CONCURRENTLY active_bifurcations;
      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """, "DROP FUNCTION IF EXISTS refresh_active_bifurcations();"

    # Create trigger to refresh view on bifurcation changes
    execute """
    CREATE TRIGGER refresh_active_bifurcations_trigger
    AFTER INSERT OR UPDATE OR DELETE ON ai_drift_bifurcation_windows
    FOR EACH STATEMENT
    EXECUTE FUNCTION refresh_active_bifurcations();
    """, "DROP TRIGGER IF EXISTS refresh_active_bifurcations_trigger ON ai_drift_bifurcation_windows;"

    # Add table comments
    execute "COMMENT ON TABLE ai_drift_epistemic_states IS 'Complete epistemic state snapshots with transition tracking'", ""
    execute "COMMENT ON TABLE ai_drift_bifurcation_windows IS 'Tracks periods of epistemic bifurcation and divergence'", ""
    execute "COMMENT ON TABLE ai_drift_epistemic_evidence IS 'Deterministic evidence for epistemic state transitions'", ""
    execute "COMMENT ON TABLE ai_drift_persistence_windows IS 'Hysteresis and persistence window management'", ""
    execute "COMMENT ON TABLE ai_drift_epistemic_trajectories IS 'Predicted and actual epistemic path tracking'", ""
    execute "COMMENT ON TABLE ai_drift_epistemic_narratives IS 'Optional LLM-generated explanations for epistemic events'", ""
    execute "COMMENT ON MATERIALIZED VIEW active_bifurcations IS 'Performance-optimized view of currently active bifurcations'", ""
  end

  def down do
    # Drop triggers and functions
    execute "DROP TRIGGER IF EXISTS refresh_active_bifurcations_trigger ON ai_drift_bifurcation_windows;"
    execute "DROP FUNCTION IF EXISTS refresh_active_bifurcations();"
    execute "DROP MATERIALIZED VIEW IF EXISTS active_bifurcations;"

    # Drop tables in reverse order
    drop table(:ai_drift_epistemic_narratives)
    drop table(:ai_drift_epistemic_trajectories)
    drop table(:ai_drift_persistence_windows)
    drop table(:ai_drift_epistemic_evidence)
    drop table(:ai_drift_bifurcation_windows)
    drop table(:ai_drift_epistemic_states)
  end
end
