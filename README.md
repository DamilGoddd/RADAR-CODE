# RADAR-CODE

RADAR-CODE provides a first-pass **radar overall design parameter calculator**. It converts common customer requirements—operating frequency band, maximum detection range, range accuracy, angle accuracy, and velocity accuracy—into practical design-parameter intervals for early radar architecture trade studies.

> 说明：本仓库现在提供 **MATLAB 界面版**（`radar_design_calculator_gui.m`）作为主要入口；原 Python CLI/库仍保留，便于自动化测试和脚本集成。

## MATLAB GUI quick start

在 MATLAB 命令行中进入本仓库目录，然后运行：

```matlab
radar_design_calculator_gui
```

也可以直接运行下面这个命令；不传入参数时它会自动打开同一个 GUI：

```matlab
radar_design_calculator_matlab
```

界面会打开“雷达总体设计参数计算器”，左侧输入甲方常见指标，右侧输出可选设计参数区间和工程告警：

- 频段或自定义频率范围
- 最大探测距离
- 距离精度 / 距离分辨率
- 角度精度 / 波束宽度约束
- 速度精度 / 多普勒速度分辨率
- 可选最大目标速度，用于 PRF 距离/速度模糊检查
- 可选 SNR、RCS、天线增益，用于峰值发射功率下界估算

## MATLAB function usage

如果不需要图形界面，也可以在 MATLAB 脚本中直接调用计算函数：

```matlab
options = struct();
options.Band = 'X';
options.RangeKm = 100;
options.RangeAccuracyM = 10;
options.AngleAccuracyDeg = 1;
options.VelocityAccuracyMps = 2;
options.MaxSpeedMps = 300;

result = radar_design_calculator_matlab(options);
struct2table(result.Intervals)
```

自定义频率范围示例：

```matlab
options = struct();
options.Band = 'Customer';
options.FreqMinGHz = 2.7;
options.FreqMaxGHz = 3.1;
options.RangeKm = 60;
options.RangeAccuracyM = 5;
options.AngleAccuracyDeg = 0.8;
options.VelocityAccuracyMps = 1.5;

result = radar_design_calculator_matlab(options);
```

## What it calculates

The calculator currently derives these first-order constraints:

| Requirement or assumption | Derived design interval |
| --- | --- |
| Frequency band | Operating frequency and wavelength range |
| Range accuracy / resolution | Minimum instantaneous bandwidth, `B >= c / (2 ΔR)` |
| Receiver sampling | Minimum real Nyquist sample rate, `fs >= 2B` |
| Velocity accuracy / resolution | Minimum coherent processing interval, `T_CPI >= λ / (2 Δv)` |
| Angle accuracy / beamwidth | Minimum equivalent aperture, `D >= λ / θ` |
| Maximum detection range | Maximum single-PRF value for unambiguous range, `PRF <= c / (2 Rmax)` |
| Optional maximum target speed | Minimum PRF for unambiguous Doppler speed, `PRF >= 4 vmax / λ`, plus overlap feasibility |
| Optional SNR/RCS/gain | Minimum peak transmit power from the monostatic radar equation |

These equations are intentionally transparent and conservative. They are suitable for requirement review and trade-space screening, but they do not replace detailed waveform design, array synthesis, detection theory, clutter modelling, EMC analysis, or hardware budgeting.

## Named frequency bands

The MATLAB GUI/function and Python CLI support these named bands by default: `HF`, `VHF`, `UHF`, `L`, `S`, `C`, `X`, `Ku`, `K`, `Ka`, and `W`.

## Optional peak-power estimate

Supplying SNR, RCS, and antenna gain together enables a monostatic radar-equation lower bound for peak transmit power.

MATLAB example:

```matlab
options = struct();
options.Band = 'S';
options.RangeKm = 80;
options.RangeAccuracyM = 15;
options.AngleAccuracyDeg = 1.2;
options.VelocityAccuracyMps = 1;
options.SnrDb = 13;
options.RcsSqm = 1;
options.AntennaGainDb = 35;

result = radar_design_calculator_matlab(options);
```

Use `NoiseFigureDb`, `SystemLossesDb`, and `TemperatureK` to adjust the link-budget assumptions.

## Python CLI quick start

Run the Python calculator directly with Python 3.10+:

```bash
python radar_design_calculator.py \
  --band X \
  --range-km 100 \
  --range-accuracy-m 10 \
  --angle-accuracy-deg 1 \
  --velocity-accuracy-mps 2 \
  --max-speed-mps 300
```

For machine-readable output, add `--json`.

## Development

Install test dependencies and run the Python test suite:

```bash
python -m pip install pytest
pytest
```
