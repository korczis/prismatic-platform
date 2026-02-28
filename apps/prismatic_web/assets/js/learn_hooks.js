/**
 * JavaScript hooks for Learn System - Academy × Labs integration
 *
 * Provides Chart.js integration and interactive Labs controls.
 * Architecture compliant: UI orchestration only, calls existing APIs.
 */

import Chart from "chart.js/auto";

/**
 * Parameter Slider Hook - Real-time parameter updates for Labs
 *
 * Updates parameter values as user adjusts sliders, but does NOT
 * automatically trigger API calls (explicit "Run" button required).
 */
export const ParameterSlider = {
  mounted() {
    this.paramName = this.el.dataset.paramName;
    this.el.addEventListener("input", (event) => {
      const value = parseFloat(event.target.value);
      this.updateParameterDisplay(value);
      this.storeParameterValue(this.paramName, value);
    });
  },

  updateParameterDisplay(value) {
    // Find or create value display
    let display = this.el.parentNode.querySelector(".parameter-value");
    if (!display) {
      display = document.createElement("span");
      display.className = "parameter-value text-sm text-muted-foreground ml-2";
      this.el.parentNode.appendChild(display);
    }
    display.textContent = value;
  },

  storeParameterValue(name, value) {
    // Store in window for execution data collection
    if (!window.learnSystemParameters) {
      window.learnSystemParameters = {};
    }
    window.learnSystemParameters[name] = value;
  }
};

/**
 * Academy Confidence Chart Hook - Real-time confidence tracking
 *
 * Visualizes user confidence evolution as they progress through Academy content.
 */
export const AcademyConfidenceChart = {
  mounted() {
    this.initializeChart();

    // Listen for evidence updates from Academy
    this.handleEvent("evidence_recorded", (evidence) => {
      this.updateChart(evidence);
    });

    // Listen for confidence updates
    this.handleEvent("confidence_updated", (data) => {
      this.updateChart(data);
    });
  },

  initializeChart() {
    const ctx = this.el.getContext("2d");
    this.chart = new Chart(ctx, {
      type: "line",
      data: {
        labels: [],
        datasets: [
          {
            label: "Confidence Level",
            data: [],
            borderColor: "rgb(75, 192, 192)",
            backgroundColor: "rgba(75, 192, 192, 0.2)",
            tension: 0.1,
            fill: true
          }
        ]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: "Decision Confidence Evolution"
          },
          legend: {
            display: false
          }
        },
        scales: {
          y: {
            beginAtZero: true,
            max: 1.0,
            ticks: {
              callback: function(value) {
                return (value * 100).toFixed(0) + "%";
              }
            }
          },
          x: {
            display: true,
            title: {
              display: true,
              text: "Timeline"
            }
          }
        },
        interaction: {
          intersect: false,
          mode: "index"
        }
      }
    });

    // Add initial point
    this.addDataPoint(0.5, "Start");
  },

  updateChart(evidence) {
    const confidence = evidence.confidence || 0.5;
    const timestamp = evidence.timestamp || new Date().toLocaleTimeString();

    this.addDataPoint(confidence, timestamp);
  },

  addDataPoint(confidence, label) {
    // Limit to last 20 data points for readability
    if (this.chart.data.labels.length >= 20) {
      this.chart.data.labels.shift();
      this.chart.data.datasets[0].data.shift();
    }

    this.chart.data.labels.push(label);
    this.chart.data.datasets[0].data.push(confidence);
    this.chart.update("none"); // Smooth animation
  }
};

/**
 * Labs Execution Chart Hook - Real-time Labs results visualization
 *
 * Displays Labs execution results with multiple chart types based on data.
 */
export const LabsExecutionChart = {
  mounted() {
    this.currentChart = null;

    // Listen for Labs execution results
    this.handleEvent("labs_execution_complete", (result) => {
      this.renderChart(result);
    });

    // Listen for chart updates
    this.handleEvent("labs_chart_update", (data) => {
      this.updateChart(data);
    });
  },

  renderChart(result) {
    // Destroy existing chart
    if (this.currentChart) {
      this.currentChart.destroy();
    }

    // Determine chart type based on result data
    const chartConfig = this.buildChartConfig(result);
    const ctx = this.el.getContext("2d");
    this.currentChart = new Chart(ctx, chartConfig);
  },

  buildChartConfig(result) {
    const outputData = result.output_data || {};

    // Default configuration
    let config = {
      type: "bar",
      data: {
        labels: ["Result"],
        datasets: [{
          label: "Execution Result",
          data: [1],
          backgroundColor: "rgba(54, 162, 235, 0.2)",
          borderColor: "rgba(54, 162, 235, 1)",
          borderWidth: 1
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: "Labs Execution Results"
          }
        }
      }
    };

    // Customize based on data type
    if (outputData.chart_data) {
      // Direct Chart.js configuration from API
      config = {
        ...config,
        ...outputData.chart_data
      };
    } else if (outputData.risk_score !== undefined) {
      // Risk scoring visualization
      config = this.buildRiskScoreChart(outputData);
    } else if (outputData.bifurcation_points) {
      // Bifurcation analysis visualization
      config = this.buildBifurcationChart(outputData);
    }

    return config;
  },

  buildRiskScoreChart(data) {
    return {
      type: "doughnut",
      data: {
        labels: ["Risk Score", "Remaining"],
        datasets: [{
          data: [data.risk_score || 0, 1000 - (data.risk_score || 0)],
          backgroundColor: [
            data.risk_score > 700 ? "rgba(239, 68, 68, 0.8)" : "rgba(34, 197, 94, 0.8)",
            "rgba(229, 231, 235, 0.3)"
          ],
          borderWidth: 2
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: `Risk Score: ${data.risk_score || 0}/1000`
          }
        }
      }
    };
  },

  buildBifurcationChart(data) {
    const points = data.bifurcation_points || [];
    return {
      type: "line",
      data: {
        labels: points.map(p => p.timestamp),
        datasets: [{
          label: "System State",
          data: points.map(p => p.value),
          borderColor: "rgba(239, 68, 68, 1)",
          backgroundColor: "rgba(239, 68, 68, 0.1)",
          tension: 0.1
        }]
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          title: {
            display: true,
            text: "Bifurcation Analysis"
          }
        },
        scales: {
          y: {
            title: {
              display: true,
              text: "System State"
            }
          }
        }
      }
    };
  },

  updateChart(data) {
    if (!this.currentChart) return;

    // Update chart data based on new information
    if (data.append) {
      // Append new data point
      this.currentChart.data.labels.push(data.label);
      this.currentChart.data.datasets[0].data.push(data.value);
    } else {
      // Replace data
      this.currentChart.data = data;
    }

    this.currentChart.update();
  }
};

/**
 * Learn Navigation Hook - Handle drawer navigation and context preservation
 */
export const LearnNavigation = {
  mounted() {
    this.handleEvent("navigate_learn", (data) => {
      this.navigateToLearn(data);
    });

    // Handle escape key to close drawer
    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape") {
        this.closeLearnDrawer();
      }
    });
  },

  navigateToLearn(data) {
    const { target, mode, context } = data;
    const url = this.buildLearnUrl(target, mode, context);
    window.history.pushState({}, "", url);
  },

  buildLearnUrl(target, mode, context) {
    const [type, slug] = target.split(":");
    let url = `/learn/${type}/${slug}`;

    const params = new URLSearchParams();
    if (mode && mode !== "auto") {
      params.append("mode", mode);
    }
    if (context) {
      params.append("context", btoa(JSON.stringify(context)));
    }

    const queryString = params.toString();
    return queryString ? `${url}?${queryString}` : url;
  },

  closeLearnDrawer() {
    this.pushEvent("close_learn", {});
  }
};

/**
 * Labs Parameter Collection Hook - Collect all parameters for execution
 */
export const LabsParameterCollector = {
  mounted() {
    this.el.addEventListener("submit", (event) => {
      event.preventDefault();
      this.collectAndExecute();
    });
  },

  collectAndExecute() {
    const parameters = this.collectParameters();
    const executionData = {
      execution_type: this.el.dataset.executionType || "template_render",
      input_data: {
        type: "evaluate",
        parameters: parameters,
        timestamp: new Date().toISOString()
      }
    };

    // Send to LiveView for processing
    this.pushEvent("labs_execute", { execution_data: executionData });
  },

  collectParameters() {
    const parameters = {};

    // Collect from form inputs
    const inputs = this.el.querySelectorAll("input, select, textarea");
    inputs.forEach(input => {
      if (input.dataset.paramName) {
        let value = input.value;

        // Type conversion based on input type
        if (input.type === "number" || input.type === "range") {
          value = parseFloat(value);
        } else if (input.type === "checkbox") {
          value = input.checked;
        }

        parameters[input.dataset.paramName] = value;
      }
    });

    // Merge with stored parameters from sliders
    if (window.learnSystemParameters) {
      Object.assign(parameters, window.learnSystemParameters);
    }

    return parameters;
  }
};

// Export all hooks for use in app.js
export default {
  ParameterSlider,
  AcademyConfidenceChart,
  LabsExecutionChart,
  LearnNavigation,
  LabsParameterCollector
};