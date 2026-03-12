// Main hooks composition and export file
// This file imports all individual hook modules and re-exports them
// for easy consumption by the main application

import { ChartHook } from './chart';
import { MetricsHook } from './metrics';
import { AdapterCreationFormHook } from './adapter-creation-form';
import { DashboardHook } from './dashboard';
import { ThemeToggleHook } from './theme-toggle';
import { ObservabilityChartHook } from './observability-chart';

// Re-export all hooks
export { ChartHook, MetricsHook, AdapterCreationFormHook, DashboardHook, ThemeToggleHook, ObservabilityChartHook };

// Create a composed hooks object for Phoenix LiveView
export const Hooks = {
  Chart: ChartHook,
  Metrics: MetricsHook,
  AdapterCreationForm: AdapterCreationFormHook,
  Dashboard: DashboardHook,
  ThemeToggle: ThemeToggleHook,
  ObservabilityChart: ObservabilityChartHook,
  // Telemetry Infrastructure Monitoring Hooks - imported via app.js
  TelemetryOperationsChart: (window as any).TelemetryHooks && (window as any).TelemetryHooks.TelemetryOperationsChart || {},
  TelemetryLatencyChart: (window as any).TelemetryHooks && (window as any).TelemetryHooks.TelemetryLatencyChart || {},
  TelemetryGenStageChart: (window as any).TelemetryHooks && (window as any).TelemetryHooks.TelemetryGenStageChart || {},
  TelemetryCircuitBreakerChart: (window as any).TelemetryHooks && (window as any).TelemetryHooks.TelemetryCircuitBreakerChart || {},
};

// Re-export types for external use
export type {
  LiveViewHook,
  ChartData,
  ChartOptions,
  SystemMetrics,
  OperationMetrics,
  AdapterMetrics,
  MetricsUpdatePayload,
  ChartUpdatePayload,
  ValidationRule,
  FieldValidation,
} from '../types';

// Default export for easier importing
export default Hooks;
