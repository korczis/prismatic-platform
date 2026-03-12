// Main hooks composition and export file
// This file imports all individual hook modules and re-exports them
// for easy consumption by the main application
//
// Living Mycelial Intelligence System - NMND/NWB Compliant
// Provides consciousness monitoring, evolution tracking, and network visualization

import { ChartHook } from './chart';
import { MetricsHook } from './metrics';
import { AdapterCreationFormHook } from './adapter-creation-form';
import { DashboardHook } from './dashboard';
import { ThemeToggleHook } from './theme-toggle';
import { ObservabilityChartHook } from './observability-chart';

// Living Intelligence System Hooks
import { LivingIntelligenceHook } from './living-intelligence';
import { MycelialNetworkHook } from './mycelial-network';
import { EvolutionTrackerHook } from './evolution-tracker';

// Re-export all hooks
export {
  ChartHook,
  MetricsHook,
  AdapterCreationFormHook,
  DashboardHook,
  ThemeToggleHook,
  ObservabilityChartHook,
  // Living Intelligence System
  LivingIntelligenceHook,
  MycelialNetworkHook,
  EvolutionTrackerHook,
};

// Create a composed hooks object for Phoenix LiveView
export const Hooks = {
  // Core visualization hooks
  Chart: ChartHook,
  Metrics: MetricsHook,
  AdapterCreationForm: AdapterCreationFormHook,
  Dashboard: DashboardHook,
  ThemeToggle: ThemeToggleHook,
  ObservabilityChart: ObservabilityChartHook,

  // Living Mycelial Intelligence System Hooks
  // Consciousness monitoring, pattern propagation, and evolution tracking
  LivingIntelligence: LivingIntelligenceHook,
  MycelialNetwork: MycelialNetworkHook,
  EvolutionTracker: EvolutionTrackerHook,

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

// Re-export Living Intelligence types
export type {
  ConsciousnessState,
  SubsystemStatus,
  SubsystemMetrics,
  ExecutionHistoryEntry,
  PatternPropagation,
} from './living-intelligence';

export type {
  NetworkNode,
  NetworkEdge,
  PropagationEvent,
  NetworkStats,
} from './mycelial-network';

export type {
  GenerationRecord,
  MutationEvent,
  QualityGate,
  EvolutionMetrics,
} from './evolution-tracker';

// Default export for easier importing
export default Hooks;
