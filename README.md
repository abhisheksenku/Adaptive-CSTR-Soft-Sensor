# Adaptive Machine Learning-Based Soft Sensor for Nonlinear CSTRs Under Concept Drift and Delayed Laboratory Measurements

A MATLAB/Simulink research project investigating adaptive Gaussian Process Regression (GPR) for online estimation of reactant concentration in a nonlinear Continuous Stirred Tank Reactor (CSTR), under catalyst degradation, measurement noise, and delayed laboratory feedback.

## Overview

Industrial chemical processes often operate under changing conditions. Catalyst deactivation, process disturbances, and equipment degradation can cause the relationship between measured process variables and important process outputs to change over time.

Conventional static soft sensors may lose prediction accuracy when these changes occur.

This project develops and evaluates an adaptive machine learning-based soft sensor that estimates reactant concentration using readily available process measurements and periodically received laboratory measurements.

The central research problem is:

**Can an adaptive soft sensor maintain reliable concentration predictions when catalyst activity changes and laboratory measurements arrive with a delay?**

## Research Objectives

- Develop a nonlinear exothermic CSTR simulation in MATLAB/Simulink.
- Introduce catalyst degradation to simulate changing process characteristics.
- Develop a Gaussian Process Regression (GPR)-based soft sensor.
- Estimate reactant concentration using reactor temperature and feed concentration.
- Simulate sparse laboratory measurements with reporting delays.
- Implement adaptive model updates using delayed historical measurements.
- Compare static and adaptive GPR performance.
- Evaluate robustness under measurement noise, different laboratory delays, and catalyst degradation levels.

## System Architecture

The research workflow consists of five main stages:

1. **Nonlinear CSTR Simulation:** Model the reactor dynamics and generate process measurements.
2. **Concept Drift Generation:** Introduce catalyst activity degradation over the simulation period.
3. **Feature and Label Preparation:** Construct model inputs and simulate delayed laboratory concentration measurements.
4. **Soft Sensor Development:** Train a static GPR model and implement an adaptive GPR model.
5. **Performance Evaluation:** Compare prediction accuracy across different operating and disturbance scenarios.

## Methodology

### 1. Nonlinear CSTR Model

A nonlinear exothermic CSTR is implemented using MATLAB/Simulink.

The simulation represents reactor concentration and temperature dynamics under changing operating conditions.

The main simulation duration is six hours (21,600 seconds).

### 2. Catalyst Degradation and Concept Drift

Catalyst activity is varied to simulate gradual changes in reactor behavior.

The main concept-drift scenario reduces catalyst activity from 100% to 60% over six hours.

Additional degradation scenarios are evaluated:

| Scenario | Catalyst Degradation | Final Activity |
|---|---:|---:|
| D1 — Mild | 10% | 90% |
| D2 — Moderate | 20% | 80% |
| D3 — Severe | 30% | 70% |
| D4 — Existing | 40% | 60% |

### 3. Soft Sensor Development

Gaussian Process Regression is used to estimate reactant concentration.

**Model inputs:**
- Measured reactor temperature (T)
- Measured feed concentration (CAf)

**Prediction target:**
- Reactant concentration (CA)

True concentration is retained as the reference target for training and evaluation through simulated laboratory measurements. It is not supplied as a real-time model input.

### 4. Delayed Laboratory Measurements

Laboratory measurements are simulated as sparse reference labels.

The adaptive learning mechanism associates each received laboratory measurement with its original historical process timestamp and corresponding feature vector.

This prevents the model from incorrectly using the current process measurements as inputs for an older laboratory label.

The evaluation also uses prequential ordering to avoid updating the model with a label before its simulated arrival.

### 5. Static vs Adaptive GPR

Two approaches are compared:

- **Static GPR:** Trained on baseline data and retained without adaptive updates.
- **Adaptive GPR:** Updated as delayed laboratory measurements become available.

The objective is to evaluate whether historical feedback can help the soft sensor adapt to changing process characteristics.

## Experimental Evaluation

The project includes the following simulation studies:

| Experiment | Evaluation |
|---|---|
| Concept Drift | Effect of catalyst degradation on reactor behavior |
| Noise Robustness | Low, normal, and high measurement-noise conditions |
| Delay Sensitivity | Laboratory reporting delays of 0, 10, 20, 40, and 60 minutes |
| Catalyst Sensitivity | Four catalyst degradation scenarios |
| Repeated Experiments | 10 noise replicates across four degradation scenarios |
| Statistical Analysis | Paired statistical comparison of static and adaptive GPR |

The repeated evaluation contains 40 simulation runs: 10 replicates for each of the four degradation scenarios.

## Key Results

### Repeated Catalyst Degradation Experiments

Results are reported as mean RMSE across 10 noise replicates per scenario.

| Scenario | Degradation | Static GPR RMSE | Adaptive GPR RMSE | RMSE Improvement |
|---|---:|---:|---:|---:|
| D1 — Mild | 10% | 0.12316 | 0.10382 | 15.66% |
| D2 — Moderate | 20% | 0.25089 | 0.19459 | 22.42% |
| D3 — Severe | 30% | 0.25766 | 0.17397 | 32.42% |
| D4 — Existing | 40% | 0.27534 | 0.12060 | 56.14% |

**Key observation:** Adaptive GPR achieved lower RMSE than static GPR in all 40 paired simulation runs.

### Statistical Evaluation

Paired statistical tests were performed to compare static and adaptive GPR prediction errors across the repeated simulation runs.

The adaptive model showed lower RMSE in all four degradation scenarios, with statistically significant paired differences.

### Delay Sensitivity

The adaptive model maintained lower RMSE than static GPR across all evaluated laboratory reporting delays.

| Laboratory Delay | Static GPR RMSE | Adaptive GPR RMSE | Improvement |
|---|---:|---:|---:|
| 0 minutes | 0.27607 | 0.10858 | 60.67% |
| 10 minutes | 0.27607 | 0.11523 | 58.26% |
| 20 minutes | 0.27607 | 0.12118 | 56.10% |
| 40 minutes | 0.27607 | 0.13763 | 50.15% |
| 60 minutes | 0.27607 | 0.16271 | 41.06% |

### Measurement Noise Robustness

| Noise Condition | Static GPR RMSE | Adaptive GPR RMSE | Improvement |
|---|---:|---:|---:|
| Low | 0.1702 | 0.1367 | 19.67% |
| Normal | 0.1719 | 0.1171 | 31.92% |
| High | 0.1997 | 0.1630 | 18.36% |

These results indicate improved prediction performance from adaptive updates under the evaluated simulation conditions.

## Research Visualizations

The `results/figures/` directory contains seven principal research figures:

| Figure | Description |
|---|---|
| Figure 01 | CSTR concept drift and catalyst activity |
| Figure 02 | Static and adaptive soft sensor predictions |
| Figure 03 | Measurement noise robustness |
| Figure 04 | Laboratory delay sensitivity |
| Figure 05 | Catalyst degradation comparison |
| Figure 06 | Repeated simulation performance |
| Figure 07 | Paired statistical comparison |

PNG versions are provided for convenient viewing. Editable MATLAB `.fig` versions are also included.

## Repository Structure

```text
Adaptive-CSTR-Soft-Sensor/
│
├── data/
│   ├── CSTR_Concept_Drift.mat
│   ├── CSTR_Feature_Datasets.mat
│   ├── CSTR_Adaptive_GPR_Results.mat
│   ├── CSTR_Static_GPR_Results.mat
│   └── repeated_catalyst_runs/
│
├── documentation/
│
├── results/
│   ├── figures/
│   └── metrics/
│
├── simulink/
│   ├── Adaptive_CSTR_SoftSensor.slx
│   ├── Adaptive_CSTR_SoftSensor_Drift.slx
│   ├── Adaptive_CSTR_SoftSensor_Robustness.slx
│   └── mpc_cstr_nonlinear.slx
│
├── src/
│   ├── initialize_project.m
│   ├── run_baseline.m
│   ├── implement_catalyst_drift.m
│   ├── run_drift_simulation.m
│   ├── prepare_features.m
│   ├── simulate_lab_measurements.m
│   ├── train_static_soft_sensor.m
│   ├── run_adaptive_soft_sensor.m
│   ├── run_noise_robustness.m
│   ├── run_repeated_catalyst_experiments.m
│   └── evaluation scripts
│
├── .gitignore
└── README.md
```

## Requirements

- MATLAB R2025b
- Simulink
- Model Predictive Control Toolbox
- Statistics and Machine Learning Toolbox

Toolbox availability may depend on the specific scripts and models being executed.

## Getting Started

### 1. Clone the repository

```bash
git clone https://github.com/abhisheksenku/Adaptive-CSTR-Soft-Sensor.git
```

### 2. Open MATLAB

Navigate to the cloned project directory.

### 3. Initialize the project

```matlab
clear;
clc;

run('src/initialize_project.m');
```

### 4. Execute the simulation and evaluation workflow

The source directory contains separate scripts for:

- Baseline CSTR simulation
- Catalyst degradation
- Feature preparation
- Delayed laboratory measurements
- Static GPR training
- Adaptive GPR evaluation
- Noise robustness
- Delay sensitivity
- Catalyst sensitivity
- Repeated simulation experiments
- Research figure generation

Use the scripts in `src/` and their corresponding saved datasets in `data/` to reproduce individual experiments.

The saved result files allow inspection of the reported evaluations without rerunning every simulation.

## Limitations

- The current results are based on MATLAB/Simulink simulations.
- Experimental validation using an industrial or laboratory CSTR has not yet been performed.
- Repeated runs represent different measurement-noise realizations, not independent physical reactor experiments.
- The conclusions are limited to the modeled operating conditions, degradation profiles, and evaluation scenarios.

## Future Work

- Benchmark adaptive GPR against additional online learning algorithms.
- Investigate abrupt and nonlinear concept-drift patterns.
- Evaluate combined process disturbances and catalyst degradation.
- Improve predictive uncertainty calibration.
- Validate the methodology using experimental reactor data.

## Author

**Abhishek**

GitHub: https://github.com/abhisheksenku

## Disclaimer

This repository is intended for research and educational purposes. The reported results represent simulation-based evaluations and should not be interpreted as validated industrial process performance.