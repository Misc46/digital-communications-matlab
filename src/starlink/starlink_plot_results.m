function figs = starlink_plot_results(results)
%STARLINK_PLOT_RESULTS Generate Eye Diagram, BER & SNR, Modulation Comparison,
%   Constellation/PSD, and Payload Reconstruction figures.

    cfg = results.cfg;
    lb  = results.linkBudget;
    phy = results.phy;
    vis = ternary(cfg.showFigures, 'on', 'off');

    if cfg.saveOutputs && ~exist(cfg.outputDir, 'dir')
        mkdir(cfg.outputDir);
    end

    figs = struct();

    %% 1. Eye Diagram (Communications Toolbox eyediagram + smooth interpolation)
    sps = cfg.samplesPerSymbol;
    interpFactor = 4;
    eyeRaw = phy.eyeSlice(:);
    tOrig = (0:numel(eyeRaw)-1).';
    tFine = (0 : 1/interpFactor : numel(eyeRaw) - 1/interpFactor).';
    eyeSmooth = interp1(tOrig, eyeRaw, tFine, 'spline');
    spsEye = sps * interpFactor;

    nTraces = floor(numel(eyeSmooth) / (2 * spsEye));
    eyePlotSig = eyeSmooth(1 : nTraces * 2 * spsEye);

    figEye = eyediagram(eyePlotSig, 2 * spsEye, 2, 0, 'c-');
    set(figEye, 'Visible', vis, 'Name', sprintf('Starlink %s Eye Diagram', lb.modulation), ...
        'NumberTitle', 'off', 'Color', [0.06 0.08 0.12], 'Position', [70 80 800 620]);
    axEye = findall(figEye, 'Type', 'axes');
    for k = 1:numel(axEye)
        set(axEye(k), 'Color', [0.04 0.05 0.08], 'XColor', [0.85 0.88 0.92], ...
            'YColor', [0.85 0.88 0.92], 'GridColor', [0.35 0.42 0.52], 'GridAlpha', 0.45);
        grid(axEye(k), 'on');
        ylim(axEye(k), [-1.8 1.8]);
        xline(axEye(k), 0, '--w', 'LineWidth', 1.0, 'Alpha', 0.65);
        xlabel(axEye(k), 'Normalized Symbol Time (t / T_s)');
        ylabel(axEye(k), 'Normalized Amplitude');
    end
    if numel(axEye) >= 2
        yPos = arrayfun(@(a) a.Position(2), axEye);
        [~, idxTop] = max(yPos);
        [~, idxBot] = min(yPos);
        title(axEye(idxTop), sprintf('%s In-Phase (I) Eye | d=%.0f km, Noise=%+.1f dB | SNR=%.2f dB', ...
            lb.modulation, lb.distance_km, lb.noiseExcess_dB, lb.esno_dB), 'Color', 'w', 'FontWeight', 'bold');
        title(axEye(idxBot), sprintf('%s Quadrature (Q) Eye | Open=%.1f%% | Coded BER=%.2e, Raw BER=%.2e', ...
            lb.modulation, phy.eyeOpeningPct, phy.infoBER, phy.rawBER), 'Color', 'w', 'FontWeight', 'bold');
    end
    if cfg.saveOutputs
        exportgraphics(figEye, fullfile(cfg.outputDir, 'eye_diagram.png'), ...
            'Resolution', 180, 'BackgroundColor', [0.06 0.08 0.12]);
    end
    figs.eye = figEye;

    %% 2. BER & SNR Dual-Axis Analysis (Distance & Noise Sweeps)
    figBER = figure('Visible', vis, 'Name', 'Starlink BER & SNR Analysis', ...
        'NumberTitle', 'off', 'Color', 'w', 'Position', [100 100 1180 500]);

    berFloor = 1e-6;
    if results.sweep.enabled
        ds = results.sweep.distance;
        ns = results.sweep.noise;

        subplot(1, 2, 1);
        plotDualBerSnr(ds.param, ds.theoreticalBER, ds.rawBER, ds.codedBER, ds.esno_dB, ...
            lb.distance_km, phy.infoBER, lb.esno_dB, berFloor, cfg.channelCoding, ...
            'Satellite Slant Distance d (km)', ...
            sprintf('BER & SNR vs. Distance (Noise=%+.1f dB, %s)', lb.noiseExcess_dB, lb.modulation));

        subplot(1, 2, 2);
        plotDualBerSnr(ns.param, ns.theoreticalBER, ns.rawBER, ns.codedBER, ns.esno_dB, ...
            lb.noiseExcess_dB, phy.infoBER, lb.esno_dB, berFloor, cfg.channelCoding, ...
            'Excess Noise Penalty (dB)', ...
            sprintf('BER & SNR vs. Noise (Distance=%.0f km, %s)', lb.distance_km, lb.modulation));
    else
        yyaxis left;
        cats = categorical({'Theory Uncoded', 'Raw Pre-FEC', sprintf('%s Output', cfg.channelCoding)});
        vals = max([phy.theoreticalBER, phy.rawBER, phy.infoBER], berFloor);
        bar(cats, vals, 0.5);
        set(gca, 'YScale', 'log'); ylim([berFloor 1]);
        ylabel('Bit Error Rate (BER)');

        yyaxis right;
        plot([1 2 3], [lb.esno_dB phy.measuredSNR_dB lb.ebn0_info_dB], 'd-', ...
            'LineWidth', 1.8, 'MarkerSize', 8, 'MarkerFaceColor', [0.95 0.65 0.10]);
        ylabel('SNR / E_b/N_0 (dB)');
        grid on;
        title(sprintf('%s Operating Point: BER=%.2e, E_s/N_0=%.2f dB, Meas SNR=%.2f dB', ...
            lb.modulation, phy.infoBER, lb.esno_dB, phy.measuredSNR_dB));
    end
    sgtitle(sprintf('Starlink LEO BER & SNR Analysis (%s + %s R=%.2f | BER Floor 10^{-6} = 0 errors)', ...
        lb.modulation, cfg.channelCoding, lb.effCodeRate), 'FontWeight', 'bold');

    if cfg.saveOutputs
        exportgraphics(figBER, fullfile(cfg.outputDir, 'ber_analysis.png'), 'Resolution', 180);
    end
    figs.ber = figBER;

    %% 3. All-Modulation Comparison (BER vs SNR + Throughput Tradeoff)
    if results.modComparison.enabled
        mc = results.modComparison;
        figMod = figure('Visible', vis, 'Name', 'Starlink Modulation Order Comparison', ...
            'NumberTitle', 'off', 'Color', 'w', 'Position', [130 110 1200 500]);

        subplot(1, 2, 1);
        cmap = lines(numel(mc.curveMods));
        legEntries = cell(numel(mc.curveMods), 1);
        for c = 1:numel(mc.curveMods)
            semilogy(mc.curveEsNo_dB, max(mc.codedCurves(c, :), berFloor), 'o-', ...
                'Color', cmap(c, :), 'LineWidth', 1.6, 'MarkerSize', 4);
            hold on;
            legEntries{c} = sprintf('%s (%s)', mc.curveMods{c}, cfg.channelCoding);
        end
        xline(mc.operatingEsNo, '--k', 'LineWidth', 1.5, ...
            'Label', sprintf('Link SNR = %.1f dB', mc.operatingEsNo), ...
            'LabelVerticalAlignment', 'top');
        grid on; ylim([berFloor 1]);
        xlabel('Symbol SNR E_s/N_0 (dB)');
        ylabel('Post-FEC Coded BER');
        title(sprintf('Coded BER vs. SNR Across Modulation Orders (%s R=%.2f)', ...
            cfg.channelCoding, lb.effCodeRate));
        legend(legEntries, 'Location', 'southwest', 'NumColumns', 2, 'FontSize', 8);

        subplot(1, 2, 2);
        nMods = numel(mc.modNames);
        xIdx = 1:nMods;
        yyaxis left;
        b = bar(xIdx, mc.bitrate_Mbps, 0.55);
        b.FaceColor = 'flat';
        for m = 1:nMods
            if strcmp(mc.modNames{m}, lb.modulation)
                b.CData(m, :) = [0.10 0.65 0.30]; % Active selection in green
            elseif mc.codedBER(m) == 0
                b.CData(m, :) = [0.18 0.50 0.88]; % Error-free in blue
            else
                b.CData(m, :) = [0.85 0.35 0.25]; % Failing BER in red/orange
            end
        end
        ylabel('Information Throughput (Mbps)');

        yyaxis right;
        semilogy(xIdx, max(mc.codedBER, berFloor), 'ks-', 'LineWidth', 1.5, ...
            'MarkerFaceColor', 'y', 'MarkerSize', 6);
        set(gca, 'YScale', 'log'); ylim([berFloor 1]);
        ylabel('Post-FEC BER at Operating Point');

        xticks(xIdx);
        xticklabels(mc.modNames);
        xtickangle(35);
        grid on;
        title(sprintf('All Modulations @ d=%.0f km, SNR=%.2f dB (ACM Best: %s)', ...
            lb.distance_km, mc.operatingEsNo, mc.acmRecommended));
        legend({'Throughput (Green=Active, Blue=0-Err, Red=Err)', 'Post-FEC BER'}, ...
            'Location', 'northwest', 'FontSize', 8);

        sgtitle('Starlink Adaptive Modulation & Coding (AMC) Freedom Comparison', 'FontWeight', 'bold');
        if cfg.saveOutputs
            exportgraphics(figMod, fullfile(cfg.outputDir, 'modulation_comparison.png'), 'Resolution', 180);
        end
        figs.modulation = figMod;
    end

    %% 4. Constellation, RF Baseband PSD & Link Budget Card
    figConst = figure('Visible', vis, 'Name', 'Starlink Constellation, Spectrum & Link Budget', ...
        'NumberTitle', 'off', 'Color', 'w', 'Position', [150 130 1240 440]);

    subplot(1, 3, 1);
    plot(real(phy.rxSymSample), imag(phy.rxSymSample), '.', 'Color', [0.12 0.45 0.85], 'MarkerSize', 5);
    hold on;
    plot(real(phy.idealConstellation), imag(phy.idealConstellation), 'ro', ...
        'MarkerSize', 7, 'LineWidth', 1.6, 'MarkerFaceColor', 'y');
    xline(0, ':k'); yline(0, ':k');
    axis equal; xlim([-1.8 1.8]); ylim([-1.8 1.8]); grid on;
    xlabel('In-Phase (I)'); ylabel('Quadrature (Q)');
    title(sprintf('%s Constellation | SNR=%.2f dB | EVM=%.1f%%', ...
        lb.modulation, phy.measuredSNR_dB, phy.evmPct));
    legend('Rx Symbols', 'Ideal Reference', 'Location', 'northeast', 'FontSize', 8);

    subplot(1, 3, 2);
    plot(phy.psdFreqNorm, phy.psdTx_dB, 'b-', 'LineWidth', 1.4); hold on;
    plot(phy.psdFreqNorm, phy.psdRx_dB, 'r-', 'LineWidth', 1.1);
    bwEdge = (1 + cfg.rrcRolloff) / 2;
    xline(-bwEdge, '--k'); xline(bwEdge, '--k');
    grid on;
    xlabel('Normalized Frequency (f / R_s)');
    ylabel('PSD (dB / Hz)');
    title(sprintf('RRC Baseband Spectrum (\\alpha=%.2f, BW=%.0f MHz)', ...
        cfg.rrcRolloff, lb.rfBandwidth_MHz));
    legend('Tx Pulse-Shaped', 'Rx + AWGN Channel', 'Location', 'south');

    subplot(1, 3, 3);
    axis off;
    summaryLines = {
        '\bfStarlink LEO Link & FEC Summary\rm'
        sprintf('Input: %s (%s)', upper(results.srcEnc.inputType), escapeTex(results.srcEnc.sourceLabel))
        sprintf('Mod / Coding: %s (%d-ary) + %s R=%.2f', lb.modulation, lb.modOrder, cfg.channelCoding, lb.effCodeRate)
        sprintf('Throughput: %.1f Mbps (%.2f bps/Hz)', lb.infoBitrate_Mbps, lb.spectralEff_bpsHz)
        sprintf('Distance / El: %.0f km / %.1f^\\circ', lb.distance_km, lb.elevation_deg)
        sprintf('FSPL + Atm: %.1f dB + %.2f dB', lb.fspl_dB, lb.atmLoss_dB)
        sprintf('Rx Pwr / Noise: %.1f dBW / %+.1f dB', lb.rxPower_dBW, lb.noiseExcess_dB)
        sprintf('Link SNR (E_s/N_0): %.2f dB (Meas: %.2f dB)', lb.esno_dB, phy.measuredSNR_dB)
        sprintf('Info E_b/N_0: %.2f dB | EVM: %.1f%%', lb.ebn0_info_dB, phy.evmPct)
        sprintf('Raw BER (Pre-FEC): %.3e', phy.rawBER)
        sprintf('Output BER (Post-FEC): %.3e (%d errs)', phy.infoBER, phy.infoBitErrors)
        sprintf('Eye Opening: %.1f%% | %s: %.2f %s', phy.eyeOpeningPct, results.srcDec.metricName, results.srcDec.metricValue, results.srcDec.metricUnit)
    };
    text(0.01, 0.96, summaryLines, 'VerticalAlignment', 'top', 'FontSize', 9.5, ...
        'Interpreter', 'tex', 'FontName', 'Consolas', ...
        'BackgroundColor', [0.96 0.97 0.99], 'EdgeColor', [0.75 0.80 0.88], 'Margin', 8);

    if cfg.saveOutputs
        exportgraphics(figConst, fullfile(cfg.outputDir, 'constellation_and_link_budget.png'), 'Resolution', 180);
    end
    figs.constellation = figConst;

    %% 5. Input vs. Reconstructed Payload Comparison
    figPay = figure('Visible', vis, 'Name', 'Starlink Input vs Reconstructed Payload', ...
        'NumberTitle', 'off', 'Color', 'w', 'Position', [170 150 1040 480]);

    switch results.srcEnc.inputType
        case 'image'
            subplot(1, 2, 1);
            imshow(results.srcEnc.origImg);
            title(sprintf('Transmitted Image (%dx%d)', size(results.srcEnc.origImg, 2), size(results.srcEnc.origImg, 1)));

            subplot(1, 2, 2);
            imshow(results.srcDec.rxImg);
            title(sprintf('Received Image | PSNR = %.2f dB | BER = %.2e', ...
                results.srcDec.psnr_dB, phy.infoBER));

        case 'sound'
            fs = results.srcEnc.sampleRate;
            t = (0:numel(results.srcEnc.origAudio)-1) / fs;
            subplot(2, 1, 1);
            plot(t, results.srcEnc.origAudio, 'Color', [0.15 0.45 0.85]); grid on;
            xlabel('Time (s)'); ylabel('Amplitude');
            title(sprintf('Original Audio (%s, %d Hz, %d-bit PCM)', ...
                results.srcEnc.sourceLabel, fs, results.srcEnc.bitDepth), 'Interpreter', 'none');

            subplot(2, 1, 2);
            plot(t, results.srcDec.rxAudio, 'Color', [0.85 0.32 0.15]); grid on;
            xlabel('Time (s)'); ylabel('Amplitude');
            title(sprintf('Received Audio | SNR = %.2f dB | Post-FEC BER = %.2e', ...
                results.srcDec.endToEndSNR_dB, phy.infoBER));

        case 'text'
            origStr = sanitizeAscii(results.srcEnc.origText);
            rxStr   = sanitizeAscii(results.srcDec.rxText);
            maxShow = 420;
            if numel(origStr) > maxShow
                origStr = [origStr(1:maxShow) ' ...'];
                rxStr   = [rxStr(1:maxShow) ' ...'];
            end

            subplot(1, 2, 1); axis off;
            text(0.02, 0.95, wrapLines(origStr, 48), 'VerticalAlignment', 'top', ...
                'Interpreter', 'none', 'FontName', 'Consolas', 'FontSize', 9.5, ...
                'BackgroundColor', [0.96 0.98 0.96], 'EdgeColor', [0.65 0.80 0.65], 'Margin', 8);
            title('Transmitted Text');

            subplot(1, 2, 2); axis off;
            text(0.02, 0.95, wrapLines(rxStr, 48), 'VerticalAlignment', 'top', ...
                'Interpreter', 'none', 'FontName', 'Consolas', 'FontSize', 9.5, ...
                'BackgroundColor', [0.98 0.96 0.96], 'EdgeColor', [0.82 0.68 0.68], 'Margin', 8);
            title(sprintf('Received Text | CER = %.2f%% | BER = %.2e', ...
                100 * results.srcDec.cer, phy.infoBER));

        case 'video'
            nF = results.srcEnc.numFrames;
            keyIdx = unique([1, max(1, round(nF/2)), nF]);
            nK = numel(keyIdx);
            for k = 1:nK
                fIdx = keyIdx(k);
                subplot(2, nK, k);
                imshow(results.srcEnc.origVideo(:, :, :, fIdx));
                title(sprintf('Tx Frame %d/%d', fIdx, nF));

                subplot(2, nK, nK + k);
                imshow(results.srcDec.rxVideo(:, :, :, fIdx));
                title(sprintf('Rx Frame %d (PSNR=%.1f dB)', fIdx, results.srcDec.framePSNR(fIdx)));
            end
    end
    sgtitle(sprintf('Payload Recovery (%s) @ d=%.0f km, Noise=%+.1f dB | SNR=%.2f dB, BER=%.2e', ...
        lb.modulation, lb.distance_km, lb.noiseExcess_dB, lb.esno_dB, phy.infoBER), 'FontWeight', 'bold');

    if cfg.saveOutputs
        exportgraphics(figPay, fullfile(cfg.outputDir, 'payload_comparison.png'), 'Resolution', 180);
    end
    figs.payload = figPay;
end

function plotDualBerSnr(xVec, thBER, rawBER, codedBER, snrVec, xOp, berOp, snrOp, berFloor, codingName, xLab, ttl)
    yyaxis left;
    semilogy(xVec, max(thBER, berFloor), 'k--', 'LineWidth', 1.4); hold on;
    semilogy(xVec, max(rawBER, berFloor), 'ro-', 'LineWidth', 1.4, 'MarkerSize', 4);
    semilogy(xVec, max(codedBER, berFloor), 'bs-', 'LineWidth', 1.8, 'MarkerSize', 5, 'MarkerFaceColor', [0.2 0.5 0.95]);
    semilogy(xOp, max(berOp, berFloor), 'gp', 'MarkerSize', 13, 'MarkerFaceColor', 'g', 'MarkerEdgeColor', 'k');
    ylim([berFloor 1]);
    ylabel('Bit Error Rate (BER)');

    yyaxis right;
    plot(xVec, snrVec, 'd-.', 'Color', [0.88 0.48 0.05], 'LineWidth', 1.5, 'MarkerSize', 4); hold on;
    plot(xOp, snrOp, 'd', 'Color', [0.65 0.30 0.0], 'MarkerSize', 9, 'MarkerFaceColor', [0.95 0.65 0.10]);
    ylabel('Effective SNR E_s/N_0 (dB)');

    grid on;
    xlabel(xLab);
    title(ttl);
    legend({'Theory Uncoded BER', 'Sim Raw BER', ['Sim ' codingName ' BER'], ...
        'Current BER Pt', 'Link SNR (E_s/N_0 dB)', 'Current SNR Pt'}, ...
        'Location', 'best', 'FontSize', 7.5);
end

function out = ternary(cond, a, b)
    if cond, out = a; else, out = b; end
end

function s = escapeTex(str)
    s = strrep(char(str), '_', '\_');
end

function s = sanitizeAscii(rawStr)
    vals = double(rawStr);
    vals(vals < 32 | vals > 126) = double('.');
    s = char(vals);
end

function lines = wrapLines(str, width)
    n = numel(str);
    if n == 0
        lines = {''};
        return;
    end
    nLines = ceil(n / width);
    lines = cell(nLines, 1);
    for k = 1:nLines
        i1 = (k - 1) * width + 1;
        i2 = min(k * width, n);
        lines{k} = str(i1:i2);
    end
end
