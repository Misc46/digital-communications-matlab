%% Starlink LEO Digital Communications Learning Model
% Interactive configurable entry script replacing the legacy monolithic lab.
%
% Architecture:
%   Input (Image / Sound / Text / Video)
%     -> Source Serialization (pixels, PCM audio, UTF-8 text, or video frames)
%     -> Channel Coding (DVB-S2 LDPC, N = 64800)
%     -> Complete Modulation Freedom (PSK, QAM, APSK, PAM across orders)
%     -> Pulse Shaping (Root-Raised Cosine, alpha = 0.25)
%     -> LEO Ku-Band Channel (Variable Distance FSPL + Variable Excess Noise AWGN)
%     -> RX Matched Filter -> Eye Diagram, Constellation, PSD, EVM & Soft LLRs
%     -> Belief-Propagation LDPC Decoder -> BER, SNR & Reconstructed Payload
%     -> All-Modulation Comparison & Starlink ACM Recommendation
%
% Adjust the parameters below and press Run (or run launch_starlink_ui for GUI).

clear; close all; clc;

projectRoot = fileparts(mfilename('fullpath'));
addpath(fullfile(projectRoot, 'src', 'starlink'));

%% ===================== USER LEARNING PARAMETERS =========================
inputType        = 'image';   % Options: 'image', 'sound', 'text', 'video'
inputPath        = '';        % Leave '' for bundled Input/ sample, or specify any file path
inlineText       = '';        % Optional text string when inputType = 'text'

distance_km      = 1100;      % Variable satellite slant distance in km (550=zenith, 1100=26deg, 1850=10deg)
noise_dB         = 2.0;       % Variable excess noise / rain fade penalty in dB (0=clear sky, 6+=storm)
ebn0Override     = NaN;       % Set finite dB to bypass physical link budget, or NaN for LEO link

modulation       = 'QPSK';    % Complete freedom: 'BPSK','QPSK','8-PSK','16-PSK',
                              %   '16-APSK','32-APSK','16-QAM','64-QAM','256-QAM','2-PAM','4-PAM','8-PAM'
channelCoding    = 'LDPC';    % Options: 'LDPC' (Starlink/DVB-S2 style) or 'Uncoded'
ldpcCodeRate     = 1/2;       % DVB-S2 LDPC rates: 1/4, 1/3, 2/5, 1/2, 3/5, 2/3, 3/4, 4/5, 5/6, 8/9, 9/10

runSweep         = true;      % Plot dual BER & SNR vs Distance and Noise sweeps
runModComparison = true;      % Compare all 12 modulation schemes & compute Starlink ACM recommendation
%% ========================================================================

cfg = starlink_default_config( ...
    'inputType',        inputType, ...
    'inputPath',        inputPath, ...
    'inlineText',       inlineText, ...
    'distance_km',      distance_km, ...
    'noise_dB',         noise_dB, ...
    'ebn0Override_dB',  ebn0Override, ...
    'modulation',       modulation, ...
    'channelCoding',    channelCoding, ...
    'ldpcCodeRate',     ldpcCodeRate, ...
    'runSweep',         runSweep, ...
    'runModComparison', runModComparison, ...
    'saveOutputs',      true, ...
    'showFigures',      true);

results = starlink_simulate(cfg);
figs    = starlink_plot_results(results);

fprintf('Outputs saved to: %s\n', cfg.outputDir);
fprintf('Tip: Run "launch_starlink_ui" in MATLAB for interactive sliders, modulation dropdown, and tables.\n');
