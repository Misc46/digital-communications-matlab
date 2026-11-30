function app = launch_starlink_ui()
%LAUNCH_STARLINK_UI Interactive MATLAB studio for the Starlink LEO learning model.
%
%   APP = LAUNCH_STARLINK_UI() launches an interactive dashboard supporting:
%     - All 4 input modalities: Image, Sound, Text, and Video (+ custom browse)
%     - Complete modulation freedom across 12 PSK / QAM / APSK / PAM orders
%     - Variable Distance (km) and Excess Noise (dB) sliders
%     - Live Eye Diagram, Dual-Axis BER & SNR plots, Constellation, PSD Spectrum,
%       Modulation Order Comparison curves/table, and Starlink ACM recommendation

    thisFile = mfilename('fullpath');
    projectRoot = fileparts(thisFile);
    addpath(fullfile(projectRoot, 'src', 'starlink'));

    state = struct();
    state.customFilePath = '';
    state.lastResults = [];

    modList = starlink_modem('list');

    %% Main Window
    fig = uifigure('Name', 'Starlink LEO Digital Communications Learning Lab', ...
        'Position', [40 30 1420 870], 'Color', [0.96 0.97 0.98]);

    mainGrid = uigridlayout(fig, [1, 2]);
    mainGrid.ColumnWidth = {355, '1x'};
    mainGrid.Padding = [12 12 12 12];
    mainGrid.ColumnSpacing = 14;

    %% Left Control Panel
    ctrlPanel = uipanel(mainGrid, 'Title', 'Link, Modulation & Payload Controls', ...
        'FontWeight', 'bold', 'BackgroundColor', 'w');
    ctrlPanel.Layout.Row = 1;
    ctrlPanel.Layout.Column = 1;

    ctrlGrid = uigridlayout(ctrlPanel, [15, 2]);
    ctrlGrid.RowHeight = {26, 28, 20, 26, 26, 48, 26, 48, 26, 26, 26, 24, 24, 36, '1x'};
    ctrlGrid.ColumnWidth = {'1x', 120};
    ctrlGrid.RowSpacing = 4;
    ctrlGrid.ColumnSpacing = 8;
    ctrlGrid.Padding = [10 10 10 10];

    % Row 1: Input Type
    lblMod = uilabel(ctrlGrid, 'Text', 'Input Modality', 'FontWeight', 'bold');
    lblMod.Layout.Row = 1; lblMod.Layout.Column = 1;
    ddInput = uidropdown(ctrlGrid, 'Items', {'image', 'sound', 'text', 'video'}, ...
        'ItemsData', {'image', 'sound', 'text', 'video'}, 'Value', 'image');
    ddInput.Layout.Row = 1; ddInput.Layout.Column = 2;

    % Row 2: File Picker
    btnBrowse = uibutton(ctrlGrid, 'Text', 'Choose Custom File...', ...
        'ButtonPushedFcn', @onBrowseFile);
    btnBrowse.Layout.Row = 2; btnBrowse.Layout.Column = 1;
    btnResetFile = uibutton(ctrlGrid, 'Text', 'Use Sample', ...
        'ButtonPushedFcn', @onResetSample);
    btnResetFile.Layout.Row = 2; btnResetFile.Layout.Column = 2;

    % Row 3: Selected Source Label
    lblFile = uilabel(ctrlGrid, 'Text', 'Source: sample_image.png', ...
        'FontColor', [0.25 0.35 0.50], 'FontSize', 11);
    lblFile.Layout.Row = 3; lblFile.Layout.Column = [1 2];

    % Row 4: Inline Text input
    lblTxt = uilabel(ctrlGrid, 'Text', 'Custom Text (optional)');
    lblTxt.Layout.Row = 4; lblTxt.Layout.Column = 1;
    edtText = uieditfield(ctrlGrid, 'text', 'Placeholder', 'Leave blank for file');
    edtText.Layout.Row = 4; edtText.Layout.Column = 2;

    % Row 5-6: Variable Distance
    lblDist = uilabel(ctrlGrid, 'Text', 'Satellite Distance (km)', 'FontWeight', 'bold');
    lblDist.Layout.Row = 5; lblDist.Layout.Column = 1;
    spnDist = uispinner(ctrlGrid, 'Limits', [200 3000], 'Step', 50, 'Value', 1100, ...
        'ValueDisplayFormat', '%.0f km');
    spnDist.Layout.Row = 5; spnDist.Layout.Column = 2;
    sldDist = uislider(ctrlGrid, 'Limits', [200 3000], 'Value', 1100, ...
        'MajorTicks', [200 550 1100 1650 2200 3000], 'MinorTicks', []);
    sldDist.Layout.Row = 6; sldDist.Layout.Column = [1 2];

    % Row 7-8: Variable Noise
    lblNoise = uilabel(ctrlGrid, 'Text', 'Excess Noise Penalty (dB)', 'FontWeight', 'bold');
    lblNoise.Layout.Row = 7; lblNoise.Layout.Column = 1;
    spnNoise = uispinner(ctrlGrid, 'Limits', [-5 20], 'Step', 0.5, 'Value', 2.0, ...
        'ValueDisplayFormat', '%+.1f dB');
    spnNoise.Layout.Row = 7; spnNoise.Layout.Column = 2;
    sldNoise = uislider(ctrlGrid, 'Limits', [-5 20], 'Value', 2.0, ...
        'MajorTicks', [-5 0 5 10 15 20], 'MinorTicks', []);
    sldNoise.Layout.Row = 8; sldNoise.Layout.Column = [1 2];

    % Row 9: Modulation Dropdown (Complete Freedom)
    lblModScheme = uilabel(ctrlGrid, 'Text', 'Modulation Scheme', 'FontWeight', 'bold');
    lblModScheme.Layout.Row = 9; lblModScheme.Layout.Column = 1;
    ddMod = uidropdown(ctrlGrid, 'Items', modList, 'Value', 'QPSK');
    ddMod.Layout.Row = 9; ddMod.Layout.Column = 2;

    % Row 10-11: Channel Coding & Rate
    lblCod = uilabel(ctrlGrid, 'Text', 'Channel Coding', 'FontWeight', 'bold');
    lblCod.Layout.Row = 10; lblCod.Layout.Column = 1;
    ddCoding = uidropdown(ctrlGrid, 'Items', {'LDPC', 'Uncoded'}, 'Value', 'LDPC');
    ddCoding.Layout.Row = 10; ddCoding.Layout.Column = 2;

    lblRate = uilabel(ctrlGrid, 'Text', 'DVB-S2 LDPC Code Rate');
    lblRate.Layout.Row = 11; lblRate.Layout.Column = 1;
    ddRate = uidropdown(ctrlGrid, ...
        'Items', {'1/4', '1/3', '2/5', '1/2', '3/5', '2/3', '3/4', '4/5', '5/6'}, ...
        'ItemsData', [1/4, 1/3, 2/5, 1/2, 3/5, 2/3, 3/4, 4/5, 5/6], ...
        'Value', 1/2);
    ddRate.Layout.Row = 11; ddRate.Layout.Column = 2;

    % Row 12: Sweep Checkbox & Play Sound
    chkSweep = uicheckbox(ctrlGrid, 'Text', 'Distance/Noise Sweeps', 'Value', true);
    chkSweep.Layout.Row = 12; chkSweep.Layout.Column = 1;
    btnPlay = uibutton(ctrlGrid, 'Text', 'Play Rx Audio', 'Enable', 'off', ...
        'ButtonPushedFcn', @onPlayAudio);
    btnPlay.Layout.Row = 12; btnPlay.Layout.Column = 2;

    % Row 13: Compare Modulations Checkbox
    chkCompare = uicheckbox(ctrlGrid, 'Text', 'Compare All Modulation Orders', 'Value', true);
    chkCompare.Layout.Row = 13; chkCompare.Layout.Column = [1 2];

    % Row 14: Run Button
    btnRun = uibutton(ctrlGrid, 'Text', 'Run Starlink Simulation', ...
        'BackgroundColor', [0.10 0.45 0.85], 'FontColor', 'w', 'FontWeight', 'bold', ...
        'ButtonPushedFcn', @onRunSimulation);
    btnRun.Layout.Row = 14; btnRun.Layout.Column = [1 2];

    % Row 15: Summary Telemetry Box
    txtSummary = uitextarea(ctrlGrid, 'Editable', 'off', 'FontName', 'Consolas', ...
        'FontSize', 10, 'Value', {'Ready. Click "Run Starlink Simulation".'});
    txtSummary.Layout.Row = 15; txtSummary.Layout.Column = [1 2];

    %% Right Tabbed Workspace
    tabGroup = uitabgroup(mainGrid);
    tabGroup.Layout.Row = 1;
    tabGroup.Layout.Column = 2;

    % --- Tab 1: Live Link Overview ---
    tabOverview = uitab(tabGroup, 'Title', 'Live Link Overview');
    plotGrid = uigridlayout(tabOverview, [2, 2]);
    plotGrid.RowHeight = {'1x', '1x'};
    plotGrid.ColumnWidth = {'1x', '1x'};
    plotGrid.RowSpacing = 12;
    plotGrid.ColumnSpacing = 12;
    plotGrid.Padding = [10 10 10 10];

    axEye   = uiaxes(plotGrid, 'Color', [0.04 0.05 0.08]);
    axEye.Layout.Row = 1; axEye.Layout.Column = 1;

    axBER   = uiaxes(plotGrid);
    axBER.Layout.Row = 1; axBER.Layout.Column = 2;

    axConst = uiaxes(plotGrid);
    axConst.Layout.Row = 2; axConst.Layout.Column = 1;

    axPay   = uiaxes(plotGrid);
    axPay.Layout.Row = 2; axPay.Layout.Column = 2;

    % --- Tab 2: Modulation Order Comparison ---
    tabMod = uitab(tabGroup, 'Title', 'Modulation Order Comparison');
    modGrid = uigridlayout(tabMod, [2, 2]);
    modGrid.RowHeight = {'1.25x', '1x'};
    modGrid.ColumnWidth = {'1x', '1x'};
    modGrid.RowSpacing = 10;
    modGrid.ColumnSpacing = 10;
    modGrid.Padding = [10 10 10 10];

    axModCurves = uiaxes(modGrid);
    axModCurves.Layout.Row = 1; axModCurves.Layout.Column = 1;

    axModTrade = uiaxes(modGrid);
    axModTrade.Layout.Row = 1; axModTrade.Layout.Column = 2;

    tblMods = uitable(modGrid, 'ColumnName', ...
        {'Modulation', 'Order M', 'Bits/Sym', 'Bitrate (Mbps)', 'Spec Eff (bps/Hz)', ...
         'Raw BER', 'Output BER', 'Meas SNR (dB)', 'EVM (%)', 'Status'}, ...
        'ColumnEditable', false);
    tblMods.Layout.Row = 2; tblMods.Layout.Column = [1 2];

    % --- Tab 3: RF Spectrum & Link Budget ---
    tabSpec = uitab(tabGroup, 'Title', 'RF Spectrum & Link Budget');
    specGrid = uigridlayout(tabSpec, [1, 2]);
    specGrid.RowHeight = {'1x'};
    specGrid.ColumnWidth = {'1.2x', '1x'};
    specGrid.ColumnSpacing = 12;
    specGrid.Padding = [12 12 12 12];

    axPSD = uiaxes(specGrid);
    axPSD.Layout.Row = 1; axPSD.Layout.Column = 1;

    txtLinkDetail = uitextarea(specGrid, 'Editable', 'off', 'FontName', 'Consolas', ...
        'FontSize', 11, 'Value', {'Link budget details appear after simulation.'});
    txtLinkDetail.Layout.Row = 1; txtLinkDetail.Layout.Column = 2;

    %% Link slider/spinner callbacks
    sldDist.ValueChangedFcn  = @(s, ~) set(spnDist, 'Value', round(s.Value));
    spnDist.ValueChangedFcn  = @(s, ~) set(sldDist, 'Value', s.Value);
    sldNoise.ValueChangedFcn = @(s, ~) set(spnNoise, 'Value', round(s.Value * 2) / 2);
    spnNoise.ValueChangedFcn = @(s, ~) set(sldNoise, 'Value', s.Value);
    ddInput.ValueChangedFcn  = @onInputChanged;

    %% Run initial simulation after layout initializes
    drawnow;
    onRunSimulation();

    app = struct('figure', fig, 'run', @onRunSimulation, 'getResults', @() state.lastResults, ...
        'setModulation', @(m) setModAndRun(m), 'setInputType', @(t) setInputAndRun(t));

    %% Nested Callbacks
    function setModAndRun(m)
        ddMod.Value = m;
        onRunSimulation();
    end

    function setInputAndRun(t)
        ddInput.Value = t;
        onInputChanged();
        onRunSimulation();
    end

    function onInputChanged(~, ~)
        state.customFilePath = '';
        switch ddInput.Value
            case 'image'
                lblFile.Text = 'Source: sample_image.png';
            case 'sound'
                lblFile.Text = 'Source: soundfile1_lab2.wav';
            case 'text'
                lblFile.Text = 'Source: rice_odd.txt';
            case 'video'
                lblFile.Text = 'Source: sample_video.mp4';
        end
    end

    function onResetSample(~, ~)
        onInputChanged();
    end

    function onBrowseFile(~, ~)
        switch ddInput.Value
            case 'image'
                filter = {'*.png;*.jpg;*.jpeg;*.tif;*.bmp', 'Image Files'};
            case 'sound'
                filter = {'*.wav;*.flac;*.mp3;*.m4a', 'Audio Files'};
            case 'text'
                filter = {'*.txt;*.md;*.csv', 'Text Files'};
            case 'video'
                filter = {'*.mp4;*.avi;*.mov;*.mkv', 'Video Files'};
        end
        [f, p] = uigetfile(filter, 'Select Payload File');
        figure(fig);
        if isequal(f, 0)
            return;
        end
        state.customFilePath = fullfile(p, f);
        lblFile.Text = ['Source: ' f];
    end

    function onPlayAudio(~, ~)
        if ~isempty(state.lastResults) && strcmp(state.lastResults.srcEnc.inputType, 'sound')
            soundsc(state.lastResults.srcDec.rxAudio, state.lastResults.srcDec.sampleRate);
        end
    end

    function onRunSimulation(~, ~)
        btnRun.Enable = 'off';
        btnRun.Text = 'Simulating...';
        drawnow;
        try
            cfg = starlink_default_config( ...
                'inputType',        ddInput.Value, ...
                'inputPath',        state.customFilePath, ...
                'inlineText',       strtrim(edtText.Value), ...
                'distance_km',      spnDist.Value, ...
                'noise_dB',         spnNoise.Value, ...
                'modulation',       ddMod.Value, ...
                'channelCoding',    ddCoding.Value, ...
                'ldpcCodeRate',     ddRate.Value, ...
                'runSweep',         chkSweep.Value, ...
                'runModComparison', chkCompare.Value, ...
                'saveOutputs',      true, ...
                'showFigures',      false);

            res = starlink_simulate(cfg);
            state.lastResults = res;
            updatePlots(res);
            updateSummary(res);

            if strcmp(res.srcEnc.inputType, 'sound')
                btnPlay.Enable = 'on';
            else
                btnPlay.Enable = 'off';
            end
        catch ME
            fprintf(2, 'UI Simulation Error:\n%s\n', getReport(ME, 'extended', 'hyperlinks', 'off'));
            uialert(fig, ME.message, 'Simulation Error');
        end
        btnRun.Text = 'Run Starlink Simulation';
        btnRun.Enable = 'on';
    end

    function updatePlots(res)
        lb  = res.linkBudget;
        phy = res.phy;
        cfg = res.cfg;
        berFloor = 1e-6;

        %% Tab 1 - Plot 1: Eye Diagram (In-Phase Rail)
        cla(axEye);
        sps = cfg.samplesPerSymbol;
        interpFactor = 4;
        eyeI = real(phy.eyeSlice(:));
        tOrig = (0:numel(eyeI)-1).';
        tFine = (0 : 1/interpFactor : numel(eyeI) - 1/interpFactor).';
        eyeSmooth = interp1(tOrig, eyeI, tFine, 'spline');
        spsEye = sps * interpFactor;
        nTr = floor(numel(eyeSmooth) / (2 * spsEye));
        eyeMat = reshape(eyeSmooth(1 : nTr * 2 * spsEye), 2 * spsEye, nTr);
        tAxis = linspace(-1, 1 - 2/(2*spsEye), 2 * spsEye);

        plot(axEye, tAxis, eyeMat, 'Color', [0.15 0.90 0.95 0.45], 'LineWidth', 0.9);
        hold(axEye, 'on');
        xline(axEye, 0, '--w', 'LineWidth', 1.0, 'Alpha', 0.65);
        hold(axEye, 'off');
        set(axEye, 'Color', [0.04 0.05 0.08], 'XColor', [0.2 0.2 0.2], 'YColor', [0.2 0.2 0.2], ...
            'GridColor', [0.35 0.42 0.52], 'GridAlpha', 0.45);
        grid(axEye, 'on');
        ylim(axEye, [-1.8 1.8]); xlim(axEye, [-1 1]);
        xlabel(axEye, 'Normalized Symbol Time (t / T_s)');
        ylabel(axEye, 'In-Phase Amplitude');
        title(axEye, sprintf('%s Eye Diagram (I) | Open=%.1f%% | SNR=%.2f dB', ...
            lb.modulation, phy.eyeOpeningPct, lb.esno_dB));

        %% Tab 1 - Plot 2: Dual-Axis BER & SNR vs Distance
        cla(axBER, 'reset');
        if res.sweep.enabled
            ds = res.sweep.distance;
            yyaxis(axBER, 'left');
            plot(axBER, ds.param, max(ds.theoreticalBER, berFloor), 'k--', 'LineWidth', 1.4);
            hold(axBER, 'on');
            plot(axBER, ds.param, max(ds.rawBER, berFloor), 'ro-', 'LineWidth', 1.3, 'MarkerSize', 4);
            plot(axBER, ds.param, max(ds.codedBER, berFloor), 'bs-', 'LineWidth', 1.6, 'MarkerSize', 5);
            plot(axBER, lb.distance_km, max(phy.infoBER, berFloor), 'gp', ...
                'MarkerSize', 12, 'MarkerFaceColor', 'g', 'MarkerEdgeColor', 'k');
            hold(axBER, 'off');
            set(axBER, 'YScale', 'log');
            ylim(axBER, [berFloor 1]);
            ylabel(axBER, 'Bit Error Rate (BER)');

            yyaxis(axBER, 'right');
            plot(axBER, ds.param, ds.esno_dB, 'd-.', 'Color', [0.88 0.48 0.05], 'LineWidth', 1.4, 'MarkerSize', 4);
            hold(axBER, 'on');
            plot(axBER, lb.distance_km, lb.esno_dB, 'd', 'Color', [0.65 0.30 0], ...
                'MarkerSize', 8, 'MarkerFaceColor', [0.95 0.65 0.10]);
            hold(axBER, 'off');
            ylabel(axBER, 'SNR E_s/N_0 (dB)');

            grid(axBER, 'on');
            xlabel(axBER, 'Distance (km)');
            title(axBER, sprintf('BER & SNR vs Distance (Noise=%+.1f dB, Floor 10^{-6}=0 err)', lb.noiseExcess_dB));
            legend(axBER, {'Theory BER', 'Raw BER', cfg.channelCoding, 'BER Pt', 'SNR (dB)', 'SNR Pt'}, ...
                'Location', 'best', 'FontSize', 7.5);
        else
            yyaxis(axBER, 'left');
            cats = categorical({'Theory', 'Raw', cfg.channelCoding});
            vals = max([phy.theoreticalBER, phy.rawBER, phy.infoBER], berFloor);
            bar(axBER, cats, vals, 0.5);
            set(axBER, 'YScale', 'log'); ylim(axBER, [berFloor 1]);
            ylabel(axBER, 'BER');
            yyaxis(axBER, 'right');
            plot(axBER, [1 2 3], [lb.esno_dB phy.measuredSNR_dB lb.ebn0_info_dB], 'd-', 'LineWidth', 1.5);
            ylabel(axBER, 'SNR / E_b/N_0 (dB)');
            grid(axBER, 'on');
            title(axBER, 'BER & SNR Operating Point');
        end

        %% Tab 1 - Plot 3: Constellation
        cla(axConst);
        plot(axConst, real(phy.rxSymSample), imag(phy.rxSymSample), '.', ...
            'Color', [0.12 0.45 0.85], 'MarkerSize', 5);
        hold(axConst, 'on');
        plot(axConst, real(phy.idealConstellation), imag(phy.idealConstellation), 'ro', ...
            'MarkerSize', 7, 'LineWidth', 1.6, 'MarkerFaceColor', 'y');
        xline(axConst, 0, ':k'); yline(axConst, 0, ':k');
        hold(axConst, 'off');
        axis(axConst, [-1.8 1.8 -1.8 1.8]);
        pbaspect(axConst, [1 1 1]);
        grid(axConst, 'on');
        xlabel(axConst, 'In-Phase (I)'); ylabel(axConst, 'Quadrature (Q)');
        title(axConst, sprintf('%s Constellation | Meas SNR=%.2f dB | EVM=%.1f%% | BER=%.2e', ...
            lb.modulation, phy.measuredSNR_dB, phy.evmPct, phy.infoBER));

        %% Tab 1 - Plot 4: Payload Reconstruction Preview
        cla(axPay);
        axis(axPay, 'normal');
        switch res.srcEnc.inputType
            case 'image'
                combo = [res.srcEnc.origImg, res.srcDec.rxImg];
                imshow(combo, 'Parent', axPay);
                title(axPay, sprintf('Original (L) vs Received (R) | PSNR = %.2f dB', res.srcDec.psnr_dB));
            case 'sound'
                fs = res.srcEnc.sampleRate;
                t = (0:numel(res.srcEnc.origAudio)-1) / fs;
                plot(axPay, t, res.srcEnc.origAudio, 'Color', [0.15 0.45 0.85]);
                hold(axPay, 'on');
                plot(axPay, t, res.srcDec.rxAudio, 'Color', [0.85 0.30 0.15]);
                hold(axPay, 'off');
                grid(axPay, 'on');
                xlabel(axPay, 'Time (s)'); ylabel(axPay, 'Amplitude');
                legend(axPay, {'Original', 'Received'}, 'Location', 'northeast');
                title(axPay, sprintf('Audio Waveform | End-to-End SNR = %.2f dB', res.srcDec.endToEndSNR_dB));
            case 'text'
                rxS = char(double(res.srcDec.rxBytes(:).'));
                rxS(rxS < 32 | rxS > 126) = '.';
                if numel(rxS) > 260
                    rxS = [rxS(1:260) ' ...'];
                end
                nW = 42; nL = ceil(numel(rxS) / nW);
                textLines = cell(nL, 1);
                for k = 1:nL
                    textLines{k} = rxS((k-1)*nW + 1 : min(k*nW, numel(rxS)));
                end
                axis(axPay, 'off');
                text(axPay, 0.03, 0.94, textLines, 'VerticalAlignment', 'top', ...
                    'Interpreter', 'none', 'FontName', 'Consolas', 'FontSize', 9.5);
                title(axPay, sprintf('Decoded Text Preview | CER = %.2f%%', 100 * res.srcDec.cer));
            case 'video'
                nF = res.srcEnc.numFrames;
                fMid = max(1, round(nF / 2));
                topRow = [res.srcEnc.origVideo(:, :, :, 1), res.srcEnc.origVideo(:, :, :, fMid), res.srcEnc.origVideo(:, :, :, nF)];
                botRow = [res.srcDec.rxVideo(:, :, :, 1), res.srcDec.rxVideo(:, :, :, fMid), res.srcDec.rxVideo(:, :, :, nF)];
                montageImg = [topRow; botRow];
                imshow(montageImg, 'Parent', axPay);
                title(axPay, sprintf('Video Keyframes (Top=Tx, Bot=Rx, %d frames) | PSNR=%.2f dB', ...
                    nF, res.srcDec.psnr_dB));
        end

        %% Tab 2: Modulation Order Comparison
        cla(axModCurves, 'reset'); cla(axModTrade, 'reset');
        if res.modComparison.enabled
            mc = res.modComparison;
            cmap = lines(numel(mc.curveMods));
            legC = cell(numel(mc.curveMods), 1);
            for c = 1:numel(mc.curveMods)
                plot(axModCurves, mc.curveEsNo_dB, max(mc.codedCurves(c, :), berFloor), 'o-', ...
                    'Color', cmap(c, :), 'LineWidth', 1.5, 'MarkerSize', 4);
                hold(axModCurves, 'on');
                legC{c} = mc.curveMods{c};
            end
            xline(axModCurves, mc.operatingEsNo, '--k', 'LineWidth', 1.4);
            hold(axModCurves, 'off');
            set(axModCurves, 'YScale', 'log');
            grid(axModCurves, 'on'); ylim(axModCurves, [berFloor 1]);
            xlabel(axModCurves, 'Symbol SNR E_s/N_0 (dB)');
            ylabel(axModCurves, 'Coded BER');
            title(axModCurves, sprintf('Coded BER vs SNR (%s R=%.2f)', cfg.channelCoding, lb.effCodeRate));
            legend(axModCurves, legC, 'Location', 'southwest', 'NumColumns', 2, 'FontSize', 8);

            nM = numel(mc.modNames);
            xIdx = 1:nM;
            yyaxis(axModTrade, 'left');
            b = bar(axModTrade, xIdx, mc.bitrate_Mbps, 0.55);
            b.FaceColor = 'flat';
            for m = 1:nM
                if strcmp(mc.modNames{m}, lb.modulation)
                    b.CData(m, :) = [0.10 0.65 0.30];
                elseif mc.codedBER(m) == 0
                    b.CData(m, :) = [0.18 0.50 0.88];
                else
                    b.CData(m, :) = [0.85 0.35 0.25];
                end
            end
            ylabel(axModTrade, 'Throughput (Mbps)');

            yyaxis(axModTrade, 'right');
            plot(axModTrade, xIdx, max(mc.codedBER, berFloor), 'ks-', 'LineWidth', 1.4, ...
                'MarkerFaceColor', 'y', 'MarkerSize', 5);
            set(axModTrade, 'YScale', 'log');
            ylim(axModTrade, [berFloor 1]);
            ylabel(axModTrade, 'Output BER');
            xticks(axModTrade, xIdx);
            xticklabels(axModTrade, mc.modNames);
            xtickangle(axModTrade, 35);
            grid(axModTrade, 'on');
            title(axModTrade, sprintf('All Orders @ SNR=%.1f dB | ACM Best: %s', ...
                mc.operatingEsNo, mc.acmRecommended));

            % Populate table
            tableData = cell(nM, 10);
            for m = 1:nM
                if mc.codedBER(m) == 0
                    statusStr = 'Error-Free';
                else
                    statusStr = 'Degraded';
                end
                if strcmp(mc.modNames{m}, lb.modulation)
                    statusStr = [statusStr ' (Active)']; %#ok<AGROW>
                end
                tableData{m, 1}  = mc.modNames{m};
                tableData{m, 2}  = mc.modOrder(m);
                tableData{m, 3}  = mc.bitsPerSym(m);
                tableData{m, 4}  = round(mc.bitrate_Mbps(m), 1);
                tableData{m, 5}  = round(mc.spectralEff(m), 2);
                tableData{m, 6}  = sprintf('%.3e', mc.rawBER(m));
                tableData{m, 7}  = sprintf('%.3e', mc.codedBER(m));
                tableData{m, 8}  = round(mc.measuredSNR_dB(m), 2);
                tableData{m, 9}  = round(mc.evmPct(m), 1);
                tableData{m, 10} = statusStr;
            end
            tblMods.Data = tableData;
        else
            title(axModCurves, 'Enable "Compare All Modulation Orders" and Run');
            tblMods.Data = {};
        end

        %% Tab 3: RF Spectrum (PSD) & Link Budget Detail
        cla(axPSD);
        plot(axPSD, phy.psdFreqNorm, phy.psdTx_dB, 'b-', 'LineWidth', 1.5);
        hold(axPSD, 'on');
        plot(axPSD, phy.psdFreqNorm, phy.psdRx_dB, 'r-', 'LineWidth', 1.1);
        bwEdge = (1 + cfg.rrcRolloff) / 2;
        xline(axPSD, -bwEdge, '--k');
        xline(axPSD, bwEdge, '--k');
        hold(axPSD, 'off');
        grid(axPSD, 'on');
        xlabel(axPSD, 'Normalized Frequency (f / R_s)');
        ylabel(axPSD, 'Power Spectral Density (dB/Hz)');
        title(axPSD, sprintf('RRC Baseband Spectrum (\\alpha=%.2f, RF BW=%.0f MHz)', ...
            cfg.rrcRolloff, lb.rfBandwidth_MHz));
        legend(axPSD, {'Tx Pulse-Shaped Signal', 'Rx Signal + Channel Noise'}, 'Location', 'south');

        acmStr = 'N/A (comparison disabled)';
        if res.modComparison.enabled
            acmStr = sprintf('%s (%.1f Mbps)', res.modComparison.acmRecommended, res.modComparison.acmBitrate_Mbps);
        end
        txtLinkDetail.Value = {
            '=== STARLINK LEO LINK BUDGET & MODEM TELEMETRY ==='
            sprintf('Input Modality       : %s (%s)', upper(res.srcEnc.inputType), res.srcEnc.sourceLabel)
            sprintf('Payload Info Bits    : %d bits', phy.numInfoBits)
            sprintf('Channel Coding       : %s (Rate %.3f, %d frames)', cfg.channelCoding, lb.effCodeRate, phy.numFrames)
            sprintf('Active Modulation    : %s (%d-ary, %d bits/sym)', lb.modulation, lb.modOrder, lb.bitsPerSymbol)
            sprintf('Info Bitrate         : %.1f Mbps (%.2f bps/Hz)', lb.infoBitrate_Mbps, lb.spectralEff_bpsHz)
            sprintf('Shannon Capacity     : %.1f Mbps (Min Eb/N0 %.2f dB)', lb.shannonCap_Mbps, lb.shannonMinEbNo_dB)
            '--------------------------------------------------'
            sprintf('Slant Distance       : %.1f km (El = %.1f deg)', lb.distance_km, lb.elevation_deg)
            sprintf('Carrier / RF BW      : %.2f GHz / %.1f MHz', lb.carrierFreq_GHz, lb.rfBandwidth_MHz)
            sprintf('Satellite EIRP       : %+.2f dBW', lb.satEIRP_dBW)
            sprintf('Free-Space Path Loss : -%.2f dB', lb.fspl_dB)
            sprintf('Atmospheric Loss     : -%.2f dB', lb.atmLoss_dB)
            sprintf('Impl & Pointing Loss : -%.2f dB', lb.implLoss_dB)
            sprintf('Terminal Rx Gain     : +%.2f dBi', lb.rxGain_dBi)
            sprintf('Received Power (Prx) : %.2f dBW', lb.rxPower_dBW)
            sprintf('Thermal + Excess N   : %.2f dBW (Excess %+.1f dB)', lb.noisePower_dBW, lb.noiseExcess_dB)
            '--------------------------------------------------'
            sprintf('Link SNR (Es/N0)     : %.2f dB', lb.esno_dB)
            sprintf('Measured Rx SNR      : %.2f dB (EVM = %.2f%%)', phy.measuredSNR_dB, phy.evmPct)
            sprintf('Info Bit Eb/N0       : %.2f dB', lb.ebn0_info_dB)
            sprintf('Pre-FEC Raw BER      : %.6e (%d errs)', phy.rawBER, phy.rawBitErrors)
            sprintf('Theory Uncoded BER   : %.6e', phy.theoreticalBER)
            sprintf('Post-FEC Output BER  : %.6e (%d errs)', phy.infoBER, phy.infoBitErrors)
            sprintf('Eye Opening (I-Rail) : %.1f%%', phy.eyeOpeningPct)
            sprintf('Fidelity Metric      : %s = %.4f %s', res.srcDec.metricName, res.srcDec.metricValue, res.srcDec.metricUnit)
            sprintf('Starlink ACM Best    : %s', acmStr)
        };
    end

    function updateSummary(res)
        lb  = res.linkBudget;
        phy = res.phy;
        acmLine = '';
        if res.modComparison.enabled
            acmLine = sprintf('ACM Best   : %s', res.modComparison.acmRecommended);
        end
        txtSummary.Value = {
            sprintf('Source     : %s (%s)', upper(res.srcEnc.inputType), res.srcEnc.sourceLabel)
            sprintf('Mod/Code   : %s + %s R=%.2f', lb.modulation, res.cfg.channelCoding, lb.effCodeRate)
            sprintf('Throughput : %.1f Mbps', lb.infoBitrate_Mbps)
            sprintf('Distance   : %.0f km (El=%.1f deg)', lb.distance_km, lb.elevation_deg)
            sprintf('SNR(Es/N0) : %.2f dB (Meas %.2f)', lb.esno_dB, phy.measuredSNR_dB)
            sprintf('Raw BER    : %.3e (%d errs)', phy.rawBER, phy.rawBitErrors)
            sprintf('Out BER    : %.3e (%d errs)', phy.infoBER, phy.infoBitErrors)
            sprintf('Eye / EVM  : %.1f%% / %.1f%%', phy.eyeOpeningPct, phy.evmPct)
            sprintf('Quality    : %.3f %s', res.srcDec.metricValue, res.srcDec.metricUnit)
            acmLine
        };
    end
end
