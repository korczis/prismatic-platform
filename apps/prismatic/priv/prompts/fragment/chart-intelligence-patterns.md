+++
title = "Chart Intelligence Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "security", "osint"]
source = ".claude/fragments"
source_file = ".claude/fragments/chart-intelligence-patterns.md"
provider = "any"
variables = ["company_name", "compliance_standard", "customization_notes", "domain_name", "email_address", "integration_target", "ip_address", "risk_threshold", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 5521
use_cases = ["Code snippet integration", "Reusable component", "Risk assessment", "Compliance verification", "Data visualization"]
related_prompts = ["monetization-roi-calculation-fragment", "monetization-competitive-positioning-fragment", "intelligence-fusion-patterns", "google-dorks-comprehensive-library", "agent-workflow-optimization-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Real-time Analytics Visualization and Intelligence Dashboards

**Classification**: Analytics Visualization Patterns
**Authority**: Analytics Intelligence Commander
**Domain**: Chart.js Integration and Business Intelligence Visualization

---

## 📊 Real-time Intelligence Dashboards

### OSINT Activity Monitoring Patterns
```javascript
// Real-time OSINT intelligence collection visualization
export const OSINTIntelligenceMonitor = {
  chartConfig: {
    type: 'line',
    data: {
      labels: [], // Time-based labels
      datasets: [
        {
          label: 'Social Media Discoveries',
          data: [],
          borderColor: 'rgb(59, 130, 246)', // Blue
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          tension: 0.4,
          fill: true,
          pointRadius: 3,
          pointHoverRadius: 6
        },
        {
          label: 'Breach Records Found',
          data: [],
          borderColor: 'rgb(239, 68, 68)', // Red
          backgroundColor: 'rgba(239, 68, 68, 0.1)',
          tension: 0.4,
          fill: true,
          pointRadius: 3,
          pointHoverRadius: 6
        },
        {
          label: 'Domain Intelligence',
          data: [],
          borderColor: 'rgb(34, 197, 94)', // Green
          backgroundColor: 'rgba(34, 197, 94, 0.1)',
          tension: 0.4,
          fill: true,
          pointRadius: 3,
          pointHoverRadius: 6
        },
        {
          label: 'Registry Correlations',
          data: [],
          borderColor: 'rgb(147, 51, 234)', // Purple
          backgroundColor: 'rgba(147, 51, 234, 0.1)',
          tension: 0.4,
          fill: true,
          pointRadius: 3,
          pointHoverRadius: 6
        }
      ]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      interaction: {
        intersect: false,
        mode: 'index'
      },
      scales: {
        x: {
          type: 'time',
          time: {
            unit: 'minute',
            displayFormats: {
              minute: 'HH:mm'
            }
          },
          title: {
            display: true,
            text: 'Collection Timeline'
          }
        },
        y: {
          beginAtZero: true,
          title: {
            display: true,
            text: 'Intelligence Items Collected'
          },
          ticks: {
            stepSize: 1
          }
        }
      },
      plugins: {
        legend: {
          position: 'top'
        },
        title: {
          display: true,
          text: 'Real-time OSINT Intelligence Collection Activity'
        },
        tooltip: {
          callbacks: {
            afterBody: function(context) {
              return `Total Sources: ${context.reduce((sum, item) => sum + item.parsed.y, 0)}`
            }
          }
        }
      },
      animation: {
        duration: 750,
        easing: 'easeInOutQuart'
      }
    }
  },

  // Phoenix LiveView integration
  handleIntelligenceUpdate(data) {
    const timestamp = new Date(data.timestamp)
    const timeLabel = timestamp.toLocaleTimeString()

    // Add new data point
    this.chart.data.labels.push(timeLabel)
    this.chart.data.datasets[0].data.push(data.social_count || 0)
    this.chart.data.datasets[1].data.push(data.breach_count || 0)
    this.chart.data.datasets[2].data.push(data.domain_count || 0)
    this.chart.data.datasets[3].data.push(data.registry_count || 0)

    // Maintain rolling window of 30 data points
    const maxPoints = 30
    if (this.chart.data.labels.length > maxPoints) {
      this.chart.data.labels.shift()
      this.chart.data.datasets.forEach(dataset => dataset.data.shift())
    }

    // Update chart with smooth animation
    this.chart.update('none') // No animation for real-time
  },

  // Alert threshold monitoring
  checkIntelligenceThresholds(data) {
    const thresholds = {
      social_critical: 50,
      breach_critical: 10,
      domain_warning: 20,
      registry_significant: 15
    }

    const alerts = []

    if (data.social_count >= thresholds.social_critical) {
      alerts.push({
        type: 'critical',
        message: `High social media discovery rate: ${data.social_count} profiles found`,
        recommendation: 'Investigate potential data aggregation services'
      })
    }

    if (data.breach_count >= thresholds.breach_critical) {
      alerts.push({
        type: 'critical',
        message: `Multiple breach records: ${data.breach_count} breaches identified`,
        recommendation: 'Immediate security assessment required'
      })
    }

    return alerts
  }
}
```

### Threat Level Visualization Patterns
```javascript
// Multi-dimensional threat assessment visualization
export const ThreatIntelligenceRadar = {
  chartConfig: {
    type: 'radar',
    data: {
      labels: [
        'Digital Footprint Risk',
        'Financial Exposure',
        'Legal Compliance',
        'Network Associations',
        'Operational Security',
        'Reputation Risk'
      ],
      datasets: [{
        label: 'Current Threat Level',
        data: [0, 0, 0, 0, 0, 0],
        borderColor: 'rgb(239, 68, 68)',
        backgroundColor: 'rgba(239, 68, 68, 0.2)',
        pointBackgroundColor: 'rgb(239, 68, 68)',
        pointBorderColor: '#fff',
        pointHoverBackgroundColor: '#fff',
        pointHoverBorderColor: 'rgb(239, 68, 68)',
        borderWidth: 3,
        pointRadius: 6
      }, {
        label: 'Industry Baseline',
        data: [30, 25, 40, 35, 45, 30],
        borderColor: 'rgb(156, 163, 175)',
        backgroundColor: 'rgba(156, 163, 175, 0.1)',
        pointBackgroundColor: 'rgb(156, 163, 175)',
        pointBorderColor: '#fff',
        borderWidth: 2,
        pointRadius: 4
      }]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      scales: {
        r: {
          beginAtZero: true,
          max: 100,
          min: 0,
          ticks: {
            stepSize: 20,
            callback: function(value) {
              return value + '%'
            }
          },
          pointLabels: {
            font: {
              size: 12
            }
          }
        }
      },
      plugins: {
        legend: {
          position: 'top'
        },
        title: {
          display: true,
          text: 'Multi-dimensional Threat Assessment'
        },
        tooltip: {
          callbacks: {
            label: function(context) {
              return `${context.dataset.label}: ${context.parsed.r}% risk level`
            }
          }
        }
      }
    }
  },

  updateThreatAssessment(threatData) {
    const riskMapping = {
      digital_footprint: threatData.digital_risk || 0,
      financial_exposure: threatData.financial_risk || 0,
      legal_compliance: threatData.compliance_risk || 0,
      network_associations: threatData.network_risk || 0,
      operational_security: threatData.security_risk || 0,
      reputation_risk: threatData.reputation_risk || 0
    }

    this.chart.data.datasets[0].data = Object.values(riskMapping)

    // Dynamic color coding based on overall risk
    const avgRisk = Object.values(riskMapping).reduce((a, b) => a + b) / 6
    const riskColor = this.getRiskColor(avgRisk)

    this.chart.data.datasets[0].borderColor = riskColor.border
    this.chart.data.datasets[0].backgroundColor = riskColor.background

    this.chart.update('active')
  },

  getRiskColor(riskLevel) {
    if (riskLevel >= 75) {
      return {
        border: 'rgb(239, 68, 68)',      // Red - Critical
        background: 'rgba(239, 68, 68, 0.2)'
      }
    } else if (riskLevel >= 50) {
      return {
        border: 'rgb(249, 115, 22)',     // Orange - High
        background: 'rgba(249, 115, 22, 0.2)'
      }
    } else if (riskLevel >= 25) {
      return {
        border: 'rgb(250, 204, 21)',     // Yellow - Medium
        background: 'rgba(250, 204, 21, 0.2)'
      }
    } else {
      return {
        border: 'rgb(34, 197, 94)',      // Green - Low
        background: 'rgba(34, 197, 94, 0.2)'
      }
    }
  }
}
```

---

## 📈 Analytics Pattern Library

### Operations Per Second Tracking Patterns
```javascript
// High-frequency operations monitoring
export const OperationsAnalytics = {
  chartConfig: {
    type: 'line',
    data: {
      labels: [],
      datasets: [
        {
          label: 'Total Operations/sec',
          data: [],
          borderColor: 'rgb(59, 130, 246)',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          tension: 0.3,
          fill: true
        },
        {
          label: 'Intelligence Queries/sec',
          data: [],
          borderColor: 'rgb(147, 51, 234)',
          backgroundColor: 'rgba(147, 51, 234, 0.1)',
          tension: 0.3,
          fill: true
        },
        {
          label: 'Storage Operations/sec',
          data: [],
          borderColor: 'rgb(34, 197, 94)',
          backgroundColor: 'rgba(34, 197, 94, 0.1)',
          tension: 0.3,
          fill: true
        }
      ]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      interaction: {
        intersect: false,
        mode: 'index'
      },
      scales: {
        x: {
          type: 'time',
          time: {
            unit: 'second',
            displayFormats: {
              second: 'HH:mm:ss'
            }
          }
        },
        y: {
          beginAtZero: true,
          title: {
            display: true,
            text: 'Operations per Second'
          }
        }
      },
      plugins: {
        legend: {
          position: 'top'
        },
        title: {
          display: true,
          text: 'Real-time Operations Throughput Analytics'
        },
        annotation: {
          annotations: {
            performanceTarget: {
              type: 'line',
              yMin: 1000,
              yMax: 1000,
              borderColor: 'rgb(239, 68, 68)',
              borderWidth: 2,
              borderDash: [10, 5],
              label: {
                content: 'Performance Target: 1000 ops/sec',
                enabled: true,
                position: 'end'
              }
            }
          }
        }
      }
    }
  },

  // Phoenix LiveView event handler
  handleOperationsUpdate(data) {
    const timestamp = new Date(data.timestamp)

    this.chart.data.labels.push(timestamp)
    this.chart.data.datasets[0].data.push(data.total_operations || 0)
    this.chart.data.datasets[1].data.push(data.intelligence_operations || 0)
    this.chart.data.datasets[2].data.push(data.storage_operations || 0)

    // Performance threshold alerting
    this.checkPerformanceThresholds(data)

    // Maintain 2-minute rolling window (120 data points at 1-second intervals)
    const maxPoints = 120
    if (this.chart.data.labels.length > maxPoints) {
      this.chart.data.labels.shift()
      this.chart.data.datasets.forEach(dataset => dataset.data.shift())
    }

    this.chart.update('none')
  },

  checkPerformanceThresholds(data) {
    const thresholds = {
      critical_low: 100,    // Below 100 ops/sec
      warning_low: 500,     // Below 500 ops/sec
      target: 1000,         // Target 1000 ops/sec
      warning_high: 5000,   // Above 5000 ops/sec
      critical_high: 10000  // Above 10000 ops/sec
    }

    if (data.total_operations < thresholds.critical_low) {
      this.triggerAlert('critical', 'Operations throughput critically low')
    } else if (data.total_operations > thresholds.critical_high) {
      this.triggerAlert('critical', 'Operations throughput critically high - potential overload')
    }
  }
}
```

### Latency Distribution Analysis Patterns
```javascript
// Comprehensive latency analytics
export const LatencyDistributionChart = {
  chartConfig: {
    type: 'bar',
    data: {
      labels: ['0-1ms', '1-5ms', '5-10ms', '10-25ms', '25-50ms', '50-100ms', '100-250ms', '250-500ms', '500ms+'],
      datasets: [{
        label: 'Request Count',
        data: [0, 0, 0, 0, 0, 0, 0, 0, 0],
        backgroundColor: [
          'rgba(34, 197, 94, 0.8)',   // Green - Excellent
          'rgba(34, 197, 94, 0.7)',   // Green - Very Good
          'rgba(59, 130, 246, 0.8)',  // Blue - Good
          'rgba(59, 130, 246, 0.7)',  // Blue - Acceptable
          'rgba(250, 204, 21, 0.8)',  // Yellow - Warning
          'rgba(250, 204, 21, 0.7)',  // Yellow - Concerning
          'rgba(249, 115, 22, 0.8)',  // Orange - Poor
          'rgba(239, 68, 68, 0.8)',   // Red - Critical
          'rgba(239, 68, 68, 0.9)'    // Red - Unacceptable
        ],
        borderColor: [
          'rgb(34, 197, 94)',
          'rgb(34, 197, 94)',
          'rgb(59, 130, 246)',
          'rgb(59, 130, 246)',
          'rgb(250, 204, 21)',
          'rgb(250, 204, 21)',
          'rgb(249, 115, 22)',
          'rgb(239, 68, 68)',
          'rgb(239, 68, 68)'
        ],
        borderWidth: 2
      }]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      scales: {
        y: {
          beginAtZero: true,
          title: {
            display: true,
            text: 'Number of Requests'
          }
        },
        x: {
          title: {
            display: true,
            text: 'Response Time Buckets'
          }
        }
      },
      plugins: {
        legend: {
          display: false
        },
        title: {
          display: true,
          text: 'Response Time Distribution Analysis'
        },
        tooltip: {
          callbacks: {
            afterLabel: function(context) {
              const total = context.dataset.data.reduce((a, b) => a + b, 0)
              const percentage = ((context.parsed.y / total) * 100).toFixed(1)
              return `${percentage}% of total requests`
            }
          }
        }
      }
    }
  },

  updateLatencyDistribution(latencyData) {
    // Map latency measurements to histogram buckets
    const buckets = [1, 5, 10, 25, 50, 100, 250, 500, Infinity]
    const distribution = new Array(buckets.length).fill(0)

    latencyData.forEach(latency => {
      const bucketIndex = buckets.findIndex(bucket => latency <= bucket)
      if (bucketIndex !== -1) {
        distribution[bucketIndex]++
      }
    })

    this.chart.data.datasets[0].data = distribution

    // Calculate and display percentiles
    const sortedLatencies = [...latencyData].sort((a, b) => a - b)
    const percentiles = this.calculatePercentiles(sortedLatencies)

    // Update chart annotations with percentile information
    this.updatePercentileAnnotations(percentiles)

    this.chart.update('active')
  },

  calculatePercentiles(sortedData) {
    const n = sortedData.length
    if (n === 0) return { p50: 0, p95: 0, p99: 0 }

    return {
      p50: sortedData[Math.floor(n * 0.5)],
      p95: sortedData[Math.floor(n * 0.95)],
      p99: sortedData[Math.floor(n * 0.99)]
    }
  }
}
```

---

## 🏥 System Health Monitoring Patterns

### Comprehensive System Health Dashboard
```javascript
// Multi-metric system health visualization
export const SystemHealthDashboard = {
  // CPU Utilization Chart
  cpuChart: {
    type: 'doughnut',
    data: {
      labels: ['Used', 'Available'],
      datasets: [{
        data: [0, 100],
        backgroundColor: ['rgb(59, 130, 246)', 'rgb(229, 231, 235)'],
        borderWidth: 0,
        cutout: '70%'
      }]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      plugins: {
        legend: {
          display: false
        },
        title: {
          display: true,
          text: 'CPU Utilization'
        }
      }
    }
  },

  // Memory Usage Chart
  memoryChart: {
    type: 'doughnut',
    data: {
      labels: ['Used', 'Available'],
      datasets: [{
        data: [0, 100],
        backgroundColor: ['rgb(34, 197, 94)', 'rgb(229, 231, 235)'],
        borderWidth: 0,
        cutout: '70%'
      }]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      plugins: {
        legend: {
          display: false
        },
        title: {
          display: true,
          text: 'Memory Usage'
        }
      }
    }
  },

  // Storage Utilization Chart
  storageChart: {
    type: 'doughnut',
    data: {
      labels: ['Used', 'Available'],
      datasets: [{
        data: [0, 100],
        backgroundColor: ['rgb(147, 51, 234)', 'rgb(229, 231, 235)'],
        borderWidth: 0,
        cutout: '70%'
      }]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      plugins: {
        legend: {
          display: false
        },
        title: {
          display: true,
          text: 'Storage Usage'
        }
      }
    }
  },

  // Update all health metrics
  updateSystemHealth(healthData) {
    // CPU utilization update
    const cpuUsage = healthData.cpu_utilization || 0
    this.cpuChart.data.datasets[0].data = [cpuUsage, 100 - cpuUsage]
    this.cpuChart.data.datasets[0].backgroundColor[0] = this.getHealthColor(cpuUsage)

    // Memory utilization update
    const memoryUsage = healthData.memory_utilization || 0
    this.memoryChart.data.datasets[0].data = [memoryUsage, 100 - memoryUsage]
    this.memoryChart.data.datasets[0].backgroundColor[0] = this.getHealthColor(memoryUsage)

    // Storage utilization update
    const storageUsage = healthData.storage_utilization || 0
    this.storageChart.data.datasets[0].data = [storageUsage, 100 - storageUsage]
    this.storageChart.data.datasets[0].backgroundColor[0] = this.getHealthColor(storageUsage)

    // Update all charts
    this.updateAllCharts()

    // Trigger health alerts if necessary
    this.checkSystemHealthAlerts(healthData)
  },

  getHealthColor(utilization) {
    if (utilization >= 90) return 'rgb(239, 68, 68)'    // Critical - Red
    if (utilization >= 75) return 'rgb(249, 115, 22)'   // Warning - Orange
    if (utilization >= 50) return 'rgb(250, 204, 21)'   // Moderate - Yellow
    return 'rgb(34, 197, 94)'                           // Good - Green
  }
}
```

---

## 🔄 Performance Trend Visualization

### Historical Performance Analytics
```javascript
// Long-term performance trend analysis
export const PerformanceTrendAnalysis = {
  chartConfig: {
    type: 'line',
    data: {
      labels: [],
      datasets: [
        {
          label: 'Average Response Time',
          data: [],
          borderColor: 'rgb(59, 130, 246)',
          backgroundColor: 'rgba(59, 130, 246, 0.1)',
          yAxisID: 'y',
          tension: 0.2
        },
        {
          label: 'Throughput (ops/sec)',
          data: [],
          borderColor: 'rgb(34, 197, 94)',
          backgroundColor: 'rgba(34, 197, 94, 0.1)',
          yAxisID: 'y1',
          tension: 0.2
        },
        {
          label: 'Error Rate (%)',
          data: [],
          borderColor: 'rgb(239, 68, 68)',
          backgroundColor: 'rgba(239, 68, 68, 0.1)',
          yAxisID: 'y2',
          tension: 0.2
        }
      ]
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      interaction: {
        mode: 'index',
        intersect: false,
      },
      scales: {
        x: {
          type: 'time',
          time: {
            unit: 'hour',
            displayFormats: {
              hour: 'MMM DD HH:mm'
            }
          }
        },
        y: {
          type: 'linear',
          display: true,
          position: 'left',
          title: {
            display: true,
            text: 'Response Time (ms)'
          }
        },
        y1: {
          type: 'linear',
          display: true,
          position: 'right',
          title: {
            display: true,
            text: 'Operations per Second'
          },
          grid: {
            drawOnChartArea: false,
          },
        },
        y2: {
          type: 'linear',
          display: false,
          position: 'right',
        }
      },
      plugins: {
        legend: {
          position: 'top'
        },
        title: {
          display: true,
          text: '24-Hour Performance Trend Analysis'
        }
      }
    }
  },

  // Trend analysis and prediction
  analyzeTrends(historicalData) {
    const trends = {
      responseTime: this.calculateTrend(historicalData.responseTime),
      throughput: this.calculateTrend(historicalData.throughput),
      errorRate: this.calculateTrend(historicalData.errorRate)
    }

    return {
      trends: trends,
      predictions: this.generatePredictions(trends),
      recommendations: this.generateRecommendations(trends)
    }
  },

  calculateTrend(dataPoints) {
    if (dataPoints.length < 2) return { direction: 'stable', rate: 0 }

    const recent = dataPoints.slice(-10) // Last 10 data points
    const older = dataPoints.slice(-20, -10) // Previous 10 data points

    const recentAvg = recent.reduce((a, b) => a + b, 0) / recent.length
    const olderAvg = older.reduce((a, b) => a + b, 0) / older.length

    const changeRate = ((recentAvg - olderAvg) / olderAvg) * 100

    return {
      direction: changeRate > 5 ? 'improving' : changeRate < -5 ? 'degrading' : 'stable',
      rate: Math.abs(changeRate),
      current: recentAvg,
      previous: olderAvg
    }
  }
}
```

---

**Pattern Classification**: Chart.js Intelligence Visualization
**Maintenance**: Monthly review and performance optimization
**Distribution**: Frontend Development Team, Analytics Specialists
**Next Update**: 2025-02-27

---

*These chart intelligence patterns provide comprehensive real-time visualization capabilities for OSINT operations, system monitoring, and performance analytics across the Prismatic Platform.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
