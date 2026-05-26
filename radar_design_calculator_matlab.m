function result = radar_design_calculator_matlab(options)
%RADAR_DESIGN_CALCULATOR_MATLAB First-pass radar design parameter calculator.
%   RESULT = RADAR_DESIGN_CALCULATOR_MATLAB(OPTIONS) converts common
%   customer requirements (band, detection range, range/angle/velocity
%   accuracy, optional maximum speed and link-budget assumptions) into
%   first-order radar design parameter intervals.
%
%   If called without OPTIONS, this function opens the GUI. This makes the
%   common command RADAR_DESIGN_CALCULATOR_MATLAB work as an app launcher.
%
%   Required OPTIONS fields:
%     RangeKm             maximum detection range, km
%     RangeAccuracyM      range accuracy/resolution, m
%     AngleAccuracyDeg    angle accuracy/beamwidth limit, deg
%     VelocityAccuracyMps velocity accuracy/resolution, m/s
%
%   Optional OPTIONS fields:
%     Band                named band: HF,VHF,UHF,L,S,C,X,Ku,K,Ka,W
%     FreqMinGHz          custom minimum frequency, GHz
%     FreqMaxGHz          custom maximum frequency, GHz
%     MaxSpeedMps         maximum radial target speed, m/s
%     SnrDb               required output SNR, dB
%     RcsSqm              target RCS, square meters
%     AntennaGainDb       antenna gain, dB
%     NoiseFigureDb       receiver noise figure, dB (default 4)
%     SystemLossesDb      system losses, dB (default 6)
%     TemperatureK        system noise temperature, K (default 290)

if nargin == 0
    radar_design_calculator_gui();
    result = [];
    return;
end

if ~isstruct(options)
    error('OPTIONS must be a struct. Run radar_design_calculator_matlab with no input to open the GUI.');
end

c = 299792458;
k = 1.380649e-23;

band = getOption(options, 'Band', 'X');
freqMinGHz = getOption(options, 'FreqMinGHz', NaN);
freqMaxGHz = getOption(options, 'FreqMaxGHz', NaN);
rangeKm = getRequired(options, 'RangeKm');
rangeAccuracyM = getRequired(options, 'RangeAccuracyM');
angleAccuracyDeg = getRequired(options, 'AngleAccuracyDeg');
velocityAccuracyMps = getRequired(options, 'VelocityAccuracyMps');
maxSpeedMps = getOption(options, 'MaxSpeedMps', NaN);
snrDb = getOption(options, 'SnrDb', NaN);
rcsSqm = getOption(options, 'RcsSqm', NaN);
antennaGainDb = getOption(options, 'AntennaGainDb', NaN);
noiseFigureDb = getOption(options, 'NoiseFigureDb', 4);
systemLossesDb = getOption(options, 'SystemLossesDb', 6);
temperatureK = getOption(options, 'TemperatureK', 290);

validatePositive(rangeKm, 'RangeKm');
validatePositive(rangeAccuracyM, 'RangeAccuracyM');
validatePositive(angleAccuracyDeg, 'AngleAccuracyDeg');
validatePositive(velocityAccuracyMps, 'VelocityAccuracyMps');
validatePositive(temperatureK, 'TemperatureK');
if ~isnan(maxSpeedMps)
    validatePositive(maxSpeedMps, 'MaxSpeedMps');
end

frequency = parseFrequencyBand(band, freqMinGHz, freqMaxGHz, c);
rangeM = rangeKm * 1000;
angleRad = angleAccuracyDeg * pi / 180;

bandwidthMinHz = c / (2 * rangeAccuracyM);
sampleRateMinHz = 2 * bandwidthMinHz;
cpiMinS = frequency.WavelengthRecommendedM / (2 * velocityAccuracyMps);
apertureMinM = frequency.WavelengthRecommendedM / angleRad;
prfMaxHz = c / (2 * rangeM);

intervals = [
    makeInterval('Operating frequency', 'GHz', frequency.MinGHz, frequency.MaxGHz, frequency.RecommendedGHz, ...
        'Use geometric center as the default trade-study point.')
    makeInterval('Wavelength', 'm', frequency.WavelengthMinM, frequency.WavelengthMaxM, frequency.WavelengthRecommendedM, ...
        'Shorter wavelength reduces aperture size but tightens Doppler ambiguity.')
    makeInterval('Instantaneous bandwidth', 'Hz', bandwidthMinHz, NaN, NaN, ...
        'B >= c/(2*rangeAccuracy). Add estimator and implementation margin.')
    makeInterval('ADC/sample rate', 'sample/s', sampleRateMinHz, NaN, NaN, ...
        'Real-sampling Nyquist lower bound; complex IF sampling may differ.')
    makeInterval('Coherent processing interval', 's', cpiMinS, NaN, NaN, ...
        'T_CPI >= lambda/(2*velocityAccuracy) at recommended frequency.')
    makeInterval('Antenna/equivalent aperture', 'm', apertureMinM, NaN, NaN, ...
        'D >= lambda/theta at recommended frequency for first-pass beamwidth sizing.')
    makeInterval('PRF for unambiguous range', 'Hz', NaN, prfMaxHz, NaN, ...
        'PRF <= c/(2*Rmax) for single-PRF unambiguous range.')
];

warnings = {};
if ~isnan(maxSpeedMps)
    prfMinHz = 4 * maxSpeedMps / frequency.WavelengthRecommendedM;
    feasible = prfMinHz <= prfMaxHz;
    recommendedPrf = NaN;
    note = 'No overlap; consider staggered/multiple PRF, FMCW, lower carrier, or ambiguity resolution.';
    if feasible
        recommendedPrf = sqrt(prfMinHz * prfMaxHz);
        note = 'Feasible for simultaneous single-PRF unambiguous range and speed.';
    else
        warnings{end + 1, 1} = 'Single-PRF range/velocity ambiguity constraints do not overlap for the supplied range and speed.';
    end
    intervals(end + 1, 1) = makeInterval('Single-PRF feasible interval', 'Hz', prfMinHz, prfMaxHz, recommendedPrf, note);
end

powerInputCount = sum(~isnan([snrDb, rcsSqm, antennaGainDb]));
if powerInputCount > 0 && powerInputCount < 3
    error('Peak power estimate requires SnrDb, RcsSqm, and AntennaGainDb together.');
elseif powerInputCount == 3
    validatePositive(rcsSqm, 'RcsSqm');
    requiredSnr = db2powLocal(snrDb);
    gain = db2powLocal(antennaGainDb);
    noiseFigure = db2powLocal(noiseFigureDb);
    losses = db2powLocal(systemLossesDb);
    noisePowerW = k * temperatureK * bandwidthMinHz * noiseFigure;
    peakPowerMinW = requiredSnr * noisePowerW * (4 * pi)^3 * rangeM^4 * losses / ...
        (gain^2 * frequency.WavelengthRecommendedM^2 * rcsSqm);
    intervals(end + 1, 1) = makeInterval('Peak transmit power', 'W', peakPowerMinW, NaN, NaN, ...
        'Monostatic radar equation lower bound using minimum bandwidth and supplied SNR/RCS/gain.');
end

if bandwidthMinHz > (frequency.MaxGHz - frequency.MinGHz) * 1e9
    warnings{end + 1, 1} = 'Required instantaneous bandwidth exceeds the selected band''s nominal width.';
end
if angleAccuracyDeg > 5
    warnings{end + 1, 1} = 'Angle requirement is broad; aperture estimate may be dominated by sidelobe/coverage requirements instead.';
end

result = struct();
result.Frequency = frequency;
result.RangeResolutionM = rangeAccuracyM;
result.AngleAccuracyDeg = angleAccuracyDeg;
result.VelocityAccuracyMps = velocityAccuracyMps;
result.MaxDetectionRangeKm = rangeKm;
result.MaxTargetSpeedMps = maxSpeedMps;
result.Intervals = intervals;
result.Warnings = warnings;
end

function frequency = parseFrequencyBand(band, freqMinGHz, freqMaxGHz, c)
if ~ischar(band)
    band = char(band);
end
customMinProvided = ~isnan(freqMinGHz);
customMaxProvided = ~isnan(freqMaxGHz);
if customMinProvided || customMaxProvided
    if ~(customMinProvided && customMaxProvided)
        error('Custom frequency range requires both FreqMinGHz and FreqMaxGHz.');
    end
    if freqMinGHz <= 0 || freqMaxGHz <= 0 || freqMinGHz > freqMaxGHz
        error('Frequency range must be positive and min must be <= max.');
    end
    label = band;
    minGHz = freqMinGHz;
    maxGHz = freqMaxGHz;
else
    labels = {'HF', 'VHF', 'UHF', 'L', 'S', 'C', 'X', 'Ku', 'K', 'Ka', 'W'};
    ranges = [0.003 0.03; 0.03 0.3; 0.3 1.0; 1.0 2.0; 2.0 4.0; 4.0 8.0; ...
        8.0 12.0; 12.0 18.0; 18.0 27.0; 27.0 40.0; 75.0 110.0];
    index = find(strcmpi(band, labels), 1);
    if isempty(index)
        error('Unsupported band ''%s''. Use HF,VHF,UHF,L,S,C,X,Ku,K,Ka,W or pass a custom frequency range.', band);
    end
    label = labels{index};
    minGHz = ranges(index, 1);
    maxGHz = ranges(index, 2);
end

recommendedGHz = sqrt(minGHz * maxGHz);
frequency = struct();
frequency.Band = label;
frequency.MinGHz = minGHz;
frequency.MaxGHz = maxGHz;
frequency.RecommendedGHz = recommendedGHz;
frequency.WavelengthMinM = c / (maxGHz * 1e9);
frequency.WavelengthMaxM = c / (minGHz * 1e9);
frequency.WavelengthRecommendedM = c / (recommendedGHz * 1e9);
end

function value = getRequired(options, name)
if ~isfield(options, name)
    error('Missing required option: %s', name);
end
value = options.(name);
end

function value = getOption(options, name, defaultValue)
if isfield(options, name) && ~isempty(options.(name))
    value = options.(name);
else
    value = defaultValue;
end
end

function validatePositive(value, name)
if ~(isscalar(value) && isnumeric(value) && isfinite(value) && value > 0)
    error('%s must be a positive finite number.', name);
end
end

function interval = makeInterval(name, unit, minimum, maximum, recommended, note)
interval = struct();
interval.Parameter = name;
interval.Unit = unit;
interval.Minimum = minimum;
interval.Maximum = maximum;
interval.Recommended = recommended;
interval.Note = note;
end

function value = db2powLocal(dbValue)
value = 10.^(dbValue ./ 10);
end
