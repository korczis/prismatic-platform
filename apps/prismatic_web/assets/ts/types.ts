// Phoenix LiveView Hook Interface
export interface LiveViewHook {
  el: HTMLElement;
  pushEvent(event: string, payload?: any, callback?: (reply: any, ref: number) => void): void;
  pushEventTo(
    selector: string,
    event: string,
    payload?: any,
    callback?: (reply: any, ref: number) => void
  ): void;
  handleEvent(event: string, callback: (event: any) => void): void;
  upload(name: string, files: FileList): void;
  uploadTo(selector: string, name: string, files: FileList): void;
  mounted?(): void;
  updated?(): void;
  destroyed?(): void;
  disconnected?(): void;
  reconnected?(): void;
}

// Chart.js types
export interface ChartData {
  labels: string[];
  datasets: ChartDataset[];
}

export interface ChartDataset {
  label: string;
  data: number[];
  backgroundColor?: string | string[];
  borderColor?: string | string[];
  borderWidth?: number;
  fill?: boolean;
  tension?: number;
}

export interface ChartOptions {
  responsive: boolean;
  maintainAspectRatio: boolean;
  plugins?: {
    legend?: {
      display: boolean;
      position?: 'top' | 'bottom' | 'left' | 'right';
    };
    title?: {
      display: boolean;
      text?: string;
    };
  };
  scales?: {
    [key: string]: {
      display?: boolean;
      beginAtZero?: boolean;
      grid?: {
        display?: boolean;
      };
      ticks?: {
        color?: string;
      };
    };
  };
  animation?: {
    duration?: number;
  };
}

// Metrics types
export interface SystemMetrics {
  cpu_usage: number;
  memory_usage: number;
  disk_usage: number;
  network_io: {
    bytes_in: number;
    bytes_out: number;
  };
  timestamp: string;
}

export interface OperationMetrics {
  operations_per_second: number;
  average_latency: number;
  error_rate: number;
  throughput: number;
  timestamp: string;
}

export interface AdapterMetrics {
  name: string;
  status: 'healthy' | 'degraded' | 'unhealthy';
  operations: number;
  response_time: number;
  error_rate: number;
  last_seen: string;
}

// Form validation types
export interface ValidationRule {
  required?: boolean;
  pattern?: RegExp;
  min?: number;
  max?: number;
  custom?: (value: string) => boolean;
}

export interface FieldValidation {
  isValid: boolean;
  errorMessage?: string;
}

// Event payload types
export interface MetricsUpdatePayload {
  system: SystemMetrics;
  operations: OperationMetrics;
  adapters: AdapterMetrics[];
}

export interface ChartUpdatePayload {
  data: ChartData;
  options?: Partial<ChartOptions>;
}
