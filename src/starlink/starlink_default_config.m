function cfg = starlink_default_config(varargin)
%STARLINK_DEFAULT_CONFIG Create default configuration for the Starlink LEO learning model.
%
%   CFG = STARLINK_DEFAULT_CONFIG() returns a struct containing all link budget,
%   channel coding (DVB-S2 LDPC), multi-order modulation, RRC pulse-shaping,
%   multi-modal payload (image, sound, text, video), and sweep/plotting defaults.
%
%   CFG = STARLINK_DEFAULT_CONFIG('Name', Value, ...) overrides any field.
%
%   Key learning parameters:
%     inputType          - 'image', 'sound', 'text', or 'video' (default: 'image')
%     inputPath          - Path to input file (empty = bundled sample in Input/)
%     inlineText         - Optional string literal when inputType = 'text'
%     distance_km        - Satellite-to-terminal slant distance in km (default: 1100)
%     noise_dB           - Excess channel/receiver noise penalty in dB (default: 2.0)
%     ebn0Override_dB    - If finite, bypasses link budget and sets Eb/N0 directly
%     modulation         - Any scheme from starlink_modem('list'), e.g. 'QPSK', '16-APSK', '64-QAM'
%     ldpcCodeRate       - DVB-S2 LDPC rate (1/4,1/3,2/5,1/2,3/5,2/3,3/4,4/5,5/6,8/9,9/10)
%     channelCoding      - 'LDPC' (default) or 'Uncoded'
%     runModComparison   - Compare all modulation families & orders (default: true)

    thisFile = mfilename('fullpath');
    starlinkDir = fileparts(thisFile);
    srcDir = fileparts(starlinkDir);
    projectRoot = fileparts(srcDir);

    cfg = struct();
    cfg.projectRoot        = projectRoot;

    % --- Source Input Settings ---
    cfg.inputType          = 'image';          % 'image' | 'sound' | 'text' | 'video'
    cfg.inputPath          = '';               % Empty uses bundled Input/ sample
    cfg.inlineText         = '';               % Optional text literal when inputType == 'text'
    cfg.audioBits          = 8;                % Uniform signed PCM bit depth (8 or 16)
    cfg.audioMaxSeconds    = 3.0;              % Limit audio seconds for fast interactive runs (inf = full)
    cfg.imageMaxDim        = 256;              % Cap image max dimension (inf = original)
    cfg.videoMaxFrames     = 18;               % Max video frames to transmit (inf = all frames)
    cfg.videoMaxDim        = 128;              % Cap video frame max dimension for fast simulation

    % --- Variable Distance & Noise Learning Controls ---
    cfg.distance_km        = 1100;             % Slant distance from LEO satellite to terminal (km)
    cfg.noise_dB           = 2.0;              % Excess noise / rain / interference penalty (dB)
    cfg.ebn0Override_dB    = NaN;              % Set finite dB to override physical link budget

    % --- Starlink-Inspired LEO Link Budget (Ku-Band Downlink) ---
    cfg.orbitAltitude_km   = 550;              % Reference LEO shell altitude (km)
    cfg.carrierFreq_Hz     = 11.7e9;           % Ku-band downlink center frequency (11.7 GHz)
    cfg.satEIRP_dBW        = 31.0;             % Satellite effective isotropic radiated power per carrier (dBW)
    cfg.rxAntennaGain_dBi  = 33.5;             % Phased-array user terminal antenna gain (dBi)
    cfg.clearSkyLoss_dB    = 0.5;              % Zenith gaseous attenuation (dB)
    cfg.implLoss_dB        = 2.5;              % Pointing + polarization + modem implementation loss (dB)
    cfg.symbolRate_Hz      = 200e6;            % Carrier symbol rate (200 MSym/s)
    cfg.rxNoiseTemp_K      = 290;              % Baseline system noise temperature (K)

    % --- Channel Coding & Modulation Freedom ---
    cfg.channelCoding      = 'LDPC';           % 'LDPC' | 'Uncoded'
    cfg.ldpcCodeRate       = 1/2;              % DVB-S2 LDPC code rate
    cfg.ldpcMaxIter        = 25;               % Belief-propagation max iterations
    cfg.modulation         = 'QPSK';           % Select any scheme from starlink_modem('list')

    % --- Pulse Shaping & Eye Diagram ---
    cfg.rrcRolloff         = 0.25;             % Root-raised cosine roll-off factor
    cfg.rrcSpanSymbols     = 10;               % RRC filter span in symbol periods
    cfg.samplesPerSymbol   = 8;                % Oversampling factor (even integer >= 4)
    cfg.eyeMaxSymbols      = 300;              % Number of symbols used to draw eye diagram

    % --- Sweeps, Modulation Comparison & Output ---
    cfg.runSweep           = true;             % Run BER & SNR vs Distance and Noise sweeps
    cfg.sweepDistance_km   = [400 550 800 1000 1200 1400 1600 1800 2000 2200];
    cfg.sweepNoise_dB      = [-4 -2 0 2 4 6 8 10 12 14];
    cfg.sweepFrames        = 2;                % DVB-S2 LDPC frames per sweep point
    cfg.runModComparison   = true;             % Compare all modulation methods & orders
    cfg.compareModulations = {'BPSK', 'QPSK', '8-PSK', '16-PSK', ...
                              '16-APSK', '32-APSK', '16-QAM', '64-QAM', ...
                              '256-QAM', '2-PAM', '4-PAM', '8-PAM'};
    cfg.modCurveEsNo_dB    = -2:2:24;          % Es/N0 grid (dB) for multi-modulation BER curves
    cfg.saveOutputs        = true;             % Save plots and reconstructed files to outputDir
    cfg.showFigures        = true;             % Display MATLAB figure windows
    cfg.outputDir          = fullfile(projectRoot, 'Output', 'Starlink');
    cfg.randomSeed         = 42;               % Deterministic seed for reproducible runs

    % Parse Name-Value overrides
    if mod(numel(varargin), 2) ~= 0
        error('starlink_default_config:InvalidArgs', 'Overrides must be Name-Value pairs.');
    end
    for k = 1:2:numel(varargin)
        name = char(varargin{k});
        val = varargin{k+1};
        if ~isfield(cfg, name)
            error('starlink_default_config:UnknownOption', 'Unknown configuration option: %s', name);
        end
        cfg.(name) = val;
    end

    % Normalize and validate key parameters
    cfg.inputType = lower(char(cfg.inputType));
    if ~ismember(cfg.inputType, {'image', 'sound', 'text', 'video'})
        error('starlink_default_config:InvalidInputType', ...
            'inputType must be ''image'', ''sound'', ''text'', or ''video''.');
    end

    cfg.channelCoding = upper(char(cfg.channelCoding));
    if ~ismember(cfg.channelCoding, {'LDPC', 'UNCODED'})
        error('starlink_default_config:InvalidCoding', ...
            'channelCoding must be ''LDPC'' or ''Uncoded''.');
    end
    if strcmp(cfg.channelCoding, 'UNCODED')
        cfg.channelCoding = 'Uncoded';
    end

    % Validate and canonicalize modulation scheme
    modSpec = starlink_modem('info', cfg.modulation);
    cfg.modulation = modSpec.name;

    if ~isscalar(cfg.distance_km) || ~isnumeric(cfg.distance_km) || cfg.distance_km <= 0
        error('starlink_default_config:InvalidDistance', 'distance_km must be a positive scalar.');
    end

    if ~isscalar(cfg.noise_dB) || ~isnumeric(cfg.noise_dB) || isnan(cfg.noise_dB)
        error('starlink_default_config:InvalidNoise', 'noise_dB must be a finite numeric scalar.');
    end

    if mod(cfg.samplesPerSymbol, 2) ~= 0 || cfg.samplesPerSymbol < 4
        error('starlink_default_config:InvalidSPS', 'samplesPerSymbol must be an even integer >= 4.');
    end

    if ~ismember(cfg.audioBits, [8, 16])
        error('starlink_default_config:InvalidAudioBits', 'audioBits must be 8 or 16.');
    end

    % Resolve default bundled sample input path if none specified
    if isempty(cfg.inputPath) && (isempty(cfg.inlineText) || ~strcmp(cfg.inputType, 'text'))
        switch cfg.inputType
            case 'image'
                cfg.inputPath = fullfile(projectRoot, 'Input', 'sample_image.png');
            case 'sound'
                cfg.inputPath = fullfile(projectRoot, 'Input', 'soundfile1_lab2.wav');
            case 'text'
                cfg.inputPath = fullfile(projectRoot, 'Input', 'rice_odd.txt');
            case 'video'
                cfg.inputPath = fullfile(projectRoot, 'Input', 'sample_video.mp4');
        end
    end
end
