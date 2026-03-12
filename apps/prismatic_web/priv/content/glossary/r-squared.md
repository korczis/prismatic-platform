+++
title = "R-squared"
weight = 50

[extra]
description = "A statistical measure (coefficient of determination) indicating the proportion of variance in a dependent variable explained by independent variables, ranging from 0 to 1."
category = "data"
related_terms = ["variance", "standard-deviation", "statistics", "trend", "scatter-plot", "statistical-detection"]
tags = ["r-squared", "statistics", "regression", "correlation", "data-analysis", "metrics"]
status = "active"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
difficulty = "advanced"
quality_score = 84
platforms = ["Prismatic Platform", "BEAM/OTP"]
key_takeaway = "R-squared quantifies how well a model explains observed variance, critical for validating anomaly detection models and OSINT signal correlation in Prismatic Platform."
date_created = "2026-02-24"
date_modified = "2026-02-24"
keywords = ["R-squared", "coefficient of determination", "regression", "statistics", "glossary", "Prismatic Platform"]
image = "/images/sections/glossary.png"
image_alt = "R-squared - Prismatic Platform"
word_count = 870
see_also = ["capabilities", "architecture"]
+++

## Definition

**R-squared** (R2), also known as the coefficient of determination, is a statistical measure that represents the proportion of variance in a dependent variable that is predictable from independent variable(s). An R2 value of 1.0 indicates that the model perfectly explains all variability in the response data. A value of 0.0 indicates the model explains none of the variability. In practice, R2 values between 0.7 and 0.9 are considered strong for most predictive models, though the acceptable threshold depends heavily on the domain.

In the Prismatic Platform, R-squared is used to evaluate the quality of statistical models in anomaly detection, trend analysis for OSINT signals, and performance regression detection. When the platform builds models to predict expected behavior (request latency, query duration, signal frequency), R2 quantifies how well those models capture the underlying patterns.

## Technical Deep Dive

The formula for R-squared is: R2 = 1 - (SS_res / SS_tot), where SS_res is the residual sum of squares (sum of squared differences between observed and predicted values) and SS_tot is the total sum of squares (sum of squared differences between observed values and their mean). This ratio measures how much better the model is compared to simply predicting the mean for every observation.

Adjusted R-squared accounts for the number of predictors in the model, penalizing the addition of variables that do not improve the model. This is important when comparing models with different numbers of features, as raw R2 always increases (or stays the same) when adding variables, even if they provide no real explanatory power.

For time series data common in platform monitoring, R2 must be interpreted carefully. Autocorrelation in residuals can inflate R2 values, giving a false sense of model quality. The Durbin-Watson statistic should accompany R2 for time series models.

## Usage in Prismatic Platform

The platform uses R-squared in several analytical contexts. The statistical detection system evaluates anomaly detection model quality using R2 -- models with R2 below 0.6 are flagged as insufficiently predictive and trigger retraining. The performance monitoring system fits regression models to response time distributions and uses R2 to validate that the model captures the true performance characteristics.

In OSINT signal analysis, R2 helps quantify the strength of correlation between different intelligence signals, supporting the NABLA axiom of signal plurality by quantifying how well one signal predicts another.

## Code Examples

```elixir
defmodule PrismaticStats.RSquared do
  @moduledoc """
  Calculates R-squared and adjusted R-squared for model evaluation.
  Used in anomaly detection and performance trend analysis.
  """

  @spec calculate(list(number()), list(number())) :: {:ok, float()} | {:error, :length_mismatch}
  def calculate(observed, predicted) when length(observed) == length(predicted) do
    n = length(observed)
    mean = Enum.sum(observed) / n

    ss_tot = observed |> Enum.map(fn y -> (y - mean) ** 2 end) |> Enum.sum()
    ss_res = Enum.zip(observed, predicted) |> Enum.map(fn {y, f} -> (y - f) ** 2 end) |> Enum.sum()

    r2 = if ss_tot == 0, do: 1.0, else: 1.0 - ss_res / ss_tot
    {:ok, r2}
  end

  def calculate(_, _), do: {:error, :length_mismatch}

  @spec adjusted(float(), pos_integer(), pos_integer()) :: float()
  def adjusted(r2, n, p) when n > p + 1 do
    1.0 - (1.0 - r2) * (n - 1) / (n - p - 1)
  end

  @spec model_quality(float()) :: :excellent | :good | :acceptable | :poor
  def model_quality(r2) when r2 >= 0.9, do: :excellent
  def model_quality(r2) when r2 >= 0.7, do: :good
  def model_quality(r2) when r2 >= 0.5, do: :acceptable
  def model_quality(_), do: :poor
end
```

## Best Practices

1. **Never use R2 alone** -- always pair with residual analysis and domain-specific validation metrics.
2. **Use adjusted R2 for multi-variable models** -- raw R2 always increases with more predictors regardless of their value.
3. **Check residual patterns** -- a high R2 with patterned residuals indicates model misspecification.
4. **Set domain-appropriate thresholds** -- R2 of 0.5 may be excellent for social signal prediction but poor for hardware performance modeling.
5. **Report confidence intervals** -- point estimates of R2 can be misleading with small sample sizes.

## Related Terms

- **Variance** -- the statistical measure R2 partitions into explained and unexplained components
- **Standard Deviation** -- square root of variance, related spread measure
- **Statistics** -- the broader field encompassing R2 and regression analysis
- **Trend** -- directional patterns R2 helps quantify
- **Scatter Plot** -- visualization that reveals the relationship R2 measures

## See Also

- [Data Analysis Livebooks](/capabilities/) -- interactive R2 calculation notebooks
- **Statistical Detection** -- anomaly detection using R2 model validation

---

## Connect & Contribute

**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
