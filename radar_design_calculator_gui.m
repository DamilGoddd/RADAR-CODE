function radar_design_calculator_gui()
%RADAR_DESIGN_CALCULATOR_GUI MATLAB GUI for radar overall design trade studies.
%   Run RADAR_DESIGN_CALCULATOR_GUI from the MATLAB command window to open a
%   uifigure-based calculator. The interface accepts common customer
%   requirements and displays feasible first-pass radar design parameter
%   intervals in a table.

fig = uifigure('Name', '雷达总体设计参数计算器', 'Position', [100 100 1180 720]);
mainGrid = uigridlayout(fig, [1 2]);
mainGrid.ColumnWidth = {330, '1x'};
mainGrid.RowHeight = {'1x'};

inputPanel = uipanel(mainGrid, 'Title', '输入参数 / Customer Requirements');
inputGrid = uigridlayout(inputPanel, [17 2]);
inputGrid.RowHeight = repmat({30}, 1, 17);
inputGrid.ColumnWidth = {145, '1x'};
inputGrid.Padding = [10 10 10 10];
inputGrid.RowSpacing = 7;

uilabel(inputGrid, 'Text', '频段 Band');
bandDropDown = uidropdown(inputGrid, 'Items', {'HF', 'VHF', 'UHF', 'L', 'S', 'C', 'X', 'Ku', 'K', 'Ka', 'W', 'Custom'}, 'Value', 'X');

uilabel(inputGrid, 'Text', '自定义最低 GHz');
freqMinField = uieditfield(inputGrid, 'numeric', 'Value', NaN, 'Enable', 'off');

uilabel(inputGrid, 'Text', '自定义最高 GHz');
freqMaxField = uieditfield(inputGrid, 'numeric', 'Value', NaN, 'Enable', 'off');

uilabel(inputGrid, 'Text', '探测距离 km');
rangeField = uieditfield(inputGrid, 'numeric', 'Value', 100, 'Limits', [eps Inf]);

uilabel(inputGrid, 'Text', '距离精度 m');
rangeAccuracyField = uieditfield(inputGrid, 'numeric', 'Value', 10, 'Limits', [eps Inf]);

uilabel(inputGrid, 'Text', '角度精度 deg');
angleAccuracyField = uieditfield(inputGrid, 'numeric', 'Value', 1, 'Limits', [eps Inf]);

uilabel(inputGrid, 'Text', '速度精度 m/s');
velocityAccuracyField = uieditfield(inputGrid, 'numeric', 'Value', 2, 'Limits', [eps Inf]);

uilabel(inputGrid, 'Text', '最大目标速度 m/s');
maxSpeedField = uieditfield(inputGrid, 'numeric', 'Value', 300);

uilabel(inputGrid, 'Text', '所需 SNR dB（可选）');
snrField = uieditfield(inputGrid, 'numeric', 'Value', NaN);

uilabel(inputGrid, 'Text', '目标 RCS m^2（可选）');
rcsField = uieditfield(inputGrid, 'numeric', 'Value', NaN);

uilabel(inputGrid, 'Text', '天线增益 dB（可选）');
gainField = uieditfield(inputGrid, 'numeric', 'Value', NaN);

uilabel(inputGrid, 'Text', '噪声系数 dB');
noiseFigureField = uieditfield(inputGrid, 'numeric', 'Value', 4);

uilabel(inputGrid, 'Text', '系统损耗 dB');
systemLossField = uieditfield(inputGrid, 'numeric', 'Value', 6);

uilabel(inputGrid, 'Text', '噪声温度 K');
temperatureField = uieditfield(inputGrid, 'numeric', 'Value', 290, 'Limits', [eps Inf]);

calculateButton = uibutton(inputGrid, 'push', 'Text', '计算设计参数区间', 'ButtonPushedFcn', @calculateCallback);
calculateButton.Layout.Column = [1 2];

resetButton = uibutton(inputGrid, 'push', 'Text', '恢复示例参数', 'ButtonPushedFcn', @resetCallback);
resetButton.Layout.Column = [1 2];

statusLabel = uilabel(inputGrid, 'Text', '填写参数后点击计算。', 'WordWrap', 'on');
statusLabel.Layout.Column = [1 2];

resultPanel = uipanel(mainGrid, 'Title', '输出结果 / Candidate Design Parameter Intervals');
resultGrid = uigridlayout(resultPanel, [3 1]);
resultGrid.RowHeight = {36, '1x', 120};

summaryLabel = uilabel(resultGrid, 'Text', '尚未计算', 'FontWeight', 'bold');
resultTable = uitable(resultGrid);
resultTable.ColumnName = {'参数', '下限', '上限', '建议值', '单位', '说明'};
resultTable.ColumnWidth = {190, 105, 105, 105, 80, 360};
warningArea = uitextarea(resultGrid, 'Editable', 'off', 'Value', {'告警/提示将在这里显示。'});

bandDropDown.ValueChangedFcn = @bandChangedCallback;
calculateCallback([], []);

    function bandChangedCallback(~, ~)
        isCustom = strcmp(bandDropDown.Value, 'Custom');
        if isCustom
            freqMinField.Enable = 'on';
            freqMaxField.Enable = 'on';
            if isnan(freqMinField.Value)
                freqMinField.Value = 8;
            end
            if isnan(freqMaxField.Value)
                freqMaxField.Value = 12;
            end
        else
            freqMinField.Enable = 'off';
            freqMaxField.Enable = 'off';
            freqMinField.Value = NaN;
            freqMaxField.Value = NaN;
        end
    end

    function resetCallback(~, ~)
        bandDropDown.Value = 'X';
        rangeField.Value = 100;
        rangeAccuracyField.Value = 10;
        angleAccuracyField.Value = 1;
        velocityAccuracyField.Value = 2;
        maxSpeedField.Value = 300;
        snrField.Value = NaN;
        rcsField.Value = NaN;
        gainField.Value = NaN;
        noiseFigureField.Value = 4;
        systemLossField.Value = 6;
        temperatureField.Value = 290;
        bandChangedCallback([], []);
        calculateCallback([], []);
    end

    function calculateCallback(~, ~)
        try
            options = collectOptions();
            result = radar_design_calculator_matlab(options);
            resultTable.Data = intervalsToCell(result.Intervals);
            summaryLabel.Text = sprintf('%s 频段，探测距离 %.4g km，距离/角度/速度精度 %.4g m / %.4g deg / %.4g m/s', ...
                result.Frequency.Band, result.MaxDetectionRangeKm, result.RangeResolutionM, ...
                result.AngleAccuracyDeg, result.VelocityAccuracyMps);
            if isempty(result.Warnings)
                warningArea.Value = {'无告警。当前一阶约束未发现明显冲突。'};
            else
                warningArea.Value = result.Warnings;
            end
            statusLabel.Text = '计算完成。';
        catch exception
            statusLabel.Text = '输入有误，请检查弹窗信息。';
            uialert(fig, exception.message, '计算失败');
        end
    end

    function options = collectOptions()
        options = struct();
        if strcmp(bandDropDown.Value, 'Custom')
            options.Band = 'Custom';
            options.FreqMinGHz = freqMinField.Value;
            options.FreqMaxGHz = freqMaxField.Value;
        else
            options.Band = bandDropDown.Value;
        end
        options.RangeKm = rangeField.Value;
        options.RangeAccuracyM = rangeAccuracyField.Value;
        options.AngleAccuracyDeg = angleAccuracyField.Value;
        options.VelocityAccuracyMps = velocityAccuracyField.Value;
        options.MaxSpeedMps = nanIfZero(maxSpeedField.Value);
        options.SnrDb = snrField.Value;
        options.RcsSqm = rcsField.Value;
        options.AntennaGainDb = gainField.Value;
        options.NoiseFigureDb = noiseFigureField.Value;
        options.SystemLossesDb = systemLossField.Value;
        options.TemperatureK = temperatureField.Value;
    end
end

function data = intervalsToCell(intervals)
count = numel(intervals);
data = cell(count, 6);
for idx = 1:count
    data{idx, 1} = intervals(idx).Parameter;
    data{idx, 2} = formatValue(intervals(idx).Minimum);
    data{idx, 3} = formatValue(intervals(idx).Maximum);
    data{idx, 4} = formatValue(intervals(idx).Recommended);
    data{idx, 5} = intervals(idx).Unit;
    data{idx, 6} = intervals(idx).Note;
end
end

function text = formatValue(value)
if isnan(value)
    text = '-';
elseif value == 0
    text = '0';
elseif abs(value) >= 1e4 || abs(value) < 1e-2
    text = sprintf('%.4e', value);
else
    text = sprintf('%.4g', value);
end
end

function value = nanIfZero(value)
if value == 0
    value = NaN;
end
end
