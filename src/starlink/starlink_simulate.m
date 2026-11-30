function results = starlink_simulate(cfg)
%STARLINK_SIMULATE Run end-to-end Starlink LEO learning simulation, sweeps & mod comparison.
%
%   RESULTS = STARLINK_SIMULATE() runs with starlink_default_config().
%   RESULTS = STARLINK_SIMULATE(CFG) executes:
%     - Link budget from variable distance_km, noise_dB, modulation, and LDPC rate
%     - Source serialization for image, sound, text, or video
%     - DVB-S2 LDPC + chosen modulation + RRC pulse shaping + AWGN
%     - Eye diagram, constellation, PSD, measured SNR, EVM, pre-FEC & post-FEC BER
%     - Dual BER & SNR sweeps across variable distance and noise
%     - Multi-modulation / multi-order comparison & ACM recommendation

    if nargin < 1 || isempty(cfg)
        cfg = starlink_default_config();
    end

    if isfield(cfg, 'randomSeed') && ~isempty(cfg.randomSeed) && isfinite(cfg.randomSeed)
        rng(cfg.randomSeed, 'twister');
    end

    tStart = tic;

    % 1. Link Budget
    linkBudget = starlink_link_budget(cfg);

    % 2. Source Encoding (Image / Sound / Text / Video)
    srcEnc = starlink_source_encode(cfg);

    % 3. Physical-Layer Transceiver
    phy = starlink_transceive(srcEnc.bits, linkBudget, cfg, 'CaptureWaveforms', true);

    % 4. Source Decoding & Fidelity Metrics
    srcDec = starlink_source_decode(phy.rxInfoBits, srcEnc, cfg);

    % 5. Distance & Noise Sweeps (BER + SNR curves)
    sweep = struct();
    sweep.enabled = logical(cfg.runSweep);

    if cfg.runSweep
        sweepCfg = cfg;
        sweepCfg.ebn0Override_dB = NaN;
        if strcmpi(cfg.channelCoding, 'LDPC')
            ldpc = starlink_ldpc_init(cfg.ldpcCodeRate);
            nSweepBits = cfg.sweepFrames * ldpc.NumInfoBits;
        else
            nSweepBits = 100000;
        end
        sweepBits = randi([0 1], nSweepBits, 1);

        % Sweep A: Variable Distance (at current cfg.noise_dB)
        dVec = cfg.sweepDistance_km(:).';
        nD = numel(dVec);
        distSweep = initSweepStruct(nD, dVec);
        for ii = 1:nD
            tmpCfg = sweepCfg;
            tmpCfg.distance_km = dVec(ii);
            lb_i = starlink_link_budget(tmpCfg);
            r_i = starlink_transceive(sweepBits, lb_i, tmpCfg, 'CaptureWaveforms', false);
            distSweep.esno_dB(ii)          = lb_i.esno_dB;
            distSweep.ebn0_info_dB(ii)     = lb_i.ebn0_info_dB;
            distSweep.ebn0_uncoded_dB(ii)  = lb_i.ebn0_uncoded_dB;
            distSweep.measuredSNR_dB(ii)   = r_i.measuredSNR_dB;
            distSweep.fspl_dB(ii)          = lb_i.fspl_dB;
            distSweep.rawBER(ii)           = r_i.rawBER;
            distSweep.codedBER(ii)         = r_i.infoBER;
            distSweep.theoreticalBER(ii)   = r_i.theoreticalBER;
        end

        % Sweep B: Variable Excess Noise (at current cfg.distance_km)
        nVec = cfg.sweepNoise_dB(:).';
        nN = numel(nVec);
        noiseSweep = initSweepStruct(nN, nVec);
        for ii = 1:nN
            tmpCfg = sweepCfg;
            tmpCfg.noise_dB = nVec(ii);
            lb_i = starlink_link_budget(tmpCfg);
            r_i = starlink_transceive(sweepBits, lb_i, tmpCfg, 'CaptureWaveforms', false);
            noiseSweep.esno_dB(ii)          = lb_i.esno_dB;
            noiseSweep.ebn0_info_dB(ii)     = lb_i.ebn0_info_dB;
            noiseSweep.ebn0_uncoded_dB(ii)  = lb_i.ebn0_uncoded_dB;
            noiseSweep.measuredSNR_dB(ii)   = r_i.measuredSNR_dB;
            noiseSweep.fspl_dB(ii)          = lb_i.fspl_dB;
            noiseSweep.rawBER(ii)           = r_i.rawBER;
            noiseSweep.codedBER(ii)         = r_i.infoBER;
            noiseSweep.theoreticalBER(ii)   = r_i.theoreticalBER;
        end

        sweep.distance = distSweep;
        sweep.noise    = noiseSweep;
        sweep.nSweepInfoBits = nSweepBits;
    end

    % 6. Complete Multi-Modulation / Multi-Order Comparison
    modComparison = struct();
    modComparison.enabled = logical(cfg.runModComparison);
    if cfg.runModComparison
        modComparison = runModulationComparison(cfg, linkBudget);
    end

    elapsedSec = toc(tStart);

    results = struct();
    results.cfg           = cfg;
    results.linkBudget    = linkBudget;
    results.srcEnc        = srcEnc;
    results.phy           = phy;
    results.srcDec        = srcDec;
    results.sweep         = sweep;
    results.modComparison = modComparison;
    results.elapsedSec    = elapsedSec;

    if cfg.saveOutputs
        if ~exist(cfg.outputDir, 'dir')
            mkdir(cfg.outputDir);
        end
        results.savedFiles = saveArtifacts(results);
    else
        results.savedFiles = struct();
    end

    printSummary(results);
end

function s = initSweepStruct(nPts, paramVec)
    s = struct();
    s.param           = paramVec;
    s.esno_dB         = zeros(1, nPts);
    s.ebn0_info_dB    = zeros(1, nPts);
    s.ebn0_uncoded_dB = zeros(1, nPts);
    s.measuredSNR_dB  = zeros(1, nPts);
    s.fspl_dB         = zeros(1, nPts);
    s.rawBER          = zeros(1, nPts);
    s.codedBER        = zeros(1, nPts);
    s.theoreticalBER  = zeros(1, nPts);
end

function mc = runModulationComparison(cfg, baseLB)
    mods = cfg.compareModulations;
    nM = numel(mods);

    if strcmpi(cfg.channelCoding, 'LDPC')
        ldpc = starlink_ldpc_init(cfg.ldpcCodeRate);
        nCompBits = ldpc.NumInfoBits; % 1 DVB-S2 frame for fast, fair comparison
    else
        nCompBits = 60000;
    end
    compBits = randi([0 1], nCompBits, 1);

    % Part A: Compare all 12 modulation orders at the exact current link Es/N0
    opNames      = cell(nM, 1);
    opOrder      = zeros(nM, 1);
    opBitsPerSym = zeros(nM, 1);
    opBitrate    = zeros(nM, 1);
    opSpecEff    = zeros(nM, 1);
    opRawBER     = zeros(nM, 1);
    opCodedBER   = zeros(nM, 1);
    opTheoryBER  = zeros(nM, 1);
    opMeasSNR    = zeros(nM, 1);
    opEVM        = zeros(nM, 1);

    for m = 1:nM
        mCfg = cfg;
        mCfg.modulation = mods{m};
        lb_m = starlink_link_budget(mCfg);
        r_m  = starlink_transceive(compBits, lb_m, mCfg, 'CaptureWaveforms', false);

        opNames{m}      = lb_m.modulation;
        opOrder(m)      = lb_m.modOrder;
        opBitsPerSym(m) = lb_m.bitsPerSymbol;
        opBitrate(m)    = lb_m.infoBitrate_Mbps;
        opSpecEff(m)    = lb_m.spectralEff_bpsHz;
        opRawBER(m)     = r_m.rawBER;
        opCodedBER(m)   = r_m.infoBER;
        opTheoryBER(m)  = r_m.theoreticalBER;
        opMeasSNR(m)    = r_m.measuredSNR_dB;
        opEVM(m)        = r_m.evmPct;
    end

    % ACM Recommendation: highest throughput scheme achieving 0 coded errors
    cleanIdx = find(opCodedBER == 0);
    if ~isempty(cleanIdx)
        [~, bestRel] = max(opBitrate(cleanIdx));
        acmIdx = cleanIdx(bestRel);
        acmMod = opNames{acmIdx};
        acmMbps = opBitrate(acmIdx);
    else
        [~, acmIdx] = min(opCodedBER);
        acmMod = [opNames{acmIdx} ' (Lowest BER)'];
        acmMbps = opBitrate(acmIdx);
    end

    % Part B: BER vs Es/N0 curves across representative families & orders
    curveMods = intersect(mods, {'BPSK', 'QPSK', '8-PSK', '16-PSK', ...
        '16-APSK', '32-APSK', '16-QAM', '64-QAM', '256-QAM', '4-PAM'}, 'stable');
    esnoVec = cfg.modCurveEsNo_dB(:).';
    nS = numel(esnoVec);
    nC = numel(curveMods);

    codedCurves  = zeros(nC, nS);
    theoryCurves = zeros(nC, nS);

    for cIdx = 1:nC
        cCfg = cfg;
        cCfg.modulation = curveMods{cIdx};
        cSpec = starlink_modem('info', cCfg.modulation);
        for sIdx = 1:nS
            ebnoUnc_dB = esnoVec(sIdx) - 10 * log10(cSpec.k);
            theoryCurves(cIdx, sIdx) = starlink_modem('theory_ber', ebnoUnc_dB, cSpec.name);

            lb_s = starlink_link_budget(cCfg);
            lb_s.esno_dB = esnoVec(sIdx);
            lb_s.ebn0_uncoded_dB = ebnoUnc_dB;
            lb_s.ebn0_info_dB = esnoVec(sIdx) - 10 * log10(cSpec.k * lb_s.effCodeRate);
            r_s = starlink_transceive(compBits, lb_s, cCfg, 'CaptureWaveforms', false);
            codedCurves(cIdx, sIdx) = r_s.infoBER;
        end
    end

    mc = struct();
    mc.enabled         = true;
    mc.operatingEsNo   = baseLB.esno_dB;
    mc.modNames        = opNames;
    mc.modOrder        = opOrder;
    mc.bitsPerSym      = opBitsPerSym;
    mc.bitrate_Mbps    = opBitrate;
    mc.spectralEff     = opSpecEff;
    mc.rawBER          = opRawBER;
    mc.codedBER        = opCodedBER;
    mc.theoryBER       = opTheoryBER;
    mc.measuredSNR_dB  = opMeasSNR;
    mc.evmPct          = opEVM;
    mc.acmRecommended  = acmMod;
    mc.acmBitrate_Mbps = acmMbps;
    mc.curveMods       = curveMods;
    mc.curveEsNo_dB    = esnoVec;
    mc.codedCurves     = codedCurves;
    mc.theoryCurves    = theoryCurves;
end

function saved = saveArtifacts(results)
    outDir = results.cfg.outputDir;
    saved = struct();

    switch results.srcEnc.inputType
        case 'text'
            txtPath = fullfile(outDir, 'reconstructed_text.txt');
            fid = fopen(txtPath, 'w');
            if fid >= 0
                fwrite(fid, results.srcDec.rxBytes, 'uint8');
                fclose(fid);
            end
            saved.payloadFile = txtPath;

        case 'image'
            imgPath = fullfile(outDir, 'reconstructed_image.png');
            imwrite(results.srcDec.rxImg, imgPath);
            saved.payloadFile = imgPath;

        case 'sound'
            wavPath = fullfile(outDir, 'reconstructed_audio.wav');
            audiowrite(wavPath, results.srcDec.rxAudio, results.srcDec.sampleRate);
            saved.payloadFile = wavPath;

        case 'video'
            vidPath = fullfile(outDir, 'reconstructed_video.mp4');
            try
                vw = VideoWriter(vidPath, 'MPEG-4');
            catch
                vidPath = fullfile(outDir, 'reconstructed_video.avi');
                vw = VideoWriter(vidPath, 'Motion JPEG AVI');
            end
            vw.FrameRate = results.srcDec.frameRate;
            open(vw);
            for f = 1:results.srcDec.numFrames
                writeVideo(vw, results.srcDec.rxVideo(:, :, :, f));
            end
            close(vw);
            saved.payloadFile = vidPath;
    end

    reportPath = fullfile(outDir, 'simulation_report.txt');
    fidR = fopen(reportPath, 'w');
    if fidR >= 0
        cleaner = onCleanup(@() fclose(fidR));
        lb = results.linkBudget;
        phy = results.phy;
        fprintf(fidR, '=== Starlink LEO Digital Communications Learning Model Report ===\n');
        fprintf(fidR, 'Timestamp           : %s\n', char(datetime('now')));
        fprintf(fidR, 'Input Type / Source : %s (%s)\n', results.srcEnc.inputType, results.srcEnc.sourceLabel);
        fprintf(fidR, 'Channel Coding      : %s (Rate %.4f, %d DVB-S2 frames)\n', ...
            results.cfg.channelCoding, lb.effCodeRate, phy.numFrames);
        fprintf(fidR, 'Modulation / Filter : %s (M=%d, k=%d) + RRC (alpha=%.2f, sps=%d)\n', ...
            lb.modulation, lb.modOrder, lb.bitsPerSymbol, results.cfg.rrcRolloff, results.cfg.samplesPerSymbol);
        fprintf(fidR, 'Throughput / Eff.   : %.1f Mbps (%.2f bps/Hz, Shannon Cap %.1f Mbps)\n', ...
            lb.infoBitrate_Mbps, lb.spectralEff_bpsHz, lb.shannonCap_Mbps);
        fprintf(fidR, 'Slant Distance      : %.1f km (Elevation %.1f deg, BelowHorizon=%d)\n', ...
            lb.distance_km, lb.elevation_deg, lb.belowHorizon);
        fprintf(fidR, 'Carrier / RF BW     : %.2f GHz / %.1f MHz (FSPL = %.2f dB, Atm = %.2f dB)\n', ...
            lb.carrierFreq_GHz, lb.rfBandwidth_MHz, lb.fspl_dB, lb.atmLoss_dB);
        fprintf(fidR, 'Rx Power / Noise    : %.2f dBW / %+.2f dB excess (N = %.2f dBW)\n', ...
            lb.rxPower_dBW, lb.noiseExcess_dB, lb.noisePower_dBW);
        fprintf(fidR, 'Link SNR (Es/N0)    : %.2f dB | Measured Rx SNR : %.2f dB | EVM : %.2f%%\n', ...
            lb.esno_dB, phy.measuredSNR_dB, phy.evmPct);
        fprintf(fidR, 'Info Bit Eb/N0      : %.2f dB | Channel Bit Eb/N0 : %.2f dB\n', ...
            lb.ebn0_info_dB, lb.ebn0_uncoded_dB);
        fprintf(fidR, 'Pre-FEC Raw BER     : %.6e (%d / %d bit errors)\n', ...
            phy.rawBER, phy.rawBitErrors, phy.numCodedBits);
        fprintf(fidR, 'Theory Uncoded BER  : %.6e\n', phy.theoreticalBER);
        fprintf(fidR, 'Post-FEC Output BER : %.6e (%d / %d bit errors, avg %.1f iters)\n', ...
            phy.infoBER, phy.infoBitErrors, phy.numInfoBits, phy.meanLdpcIter);
        fprintf(fidR, 'Eye Opening (1-sig) : %.1f%% (Min Margin = %.3f)\n', ...
            phy.eyeOpeningPct, phy.eyeMinMargin);
        fprintf(fidR, 'Source Fidelity     : %s = %.4f %s\n', ...
            results.srcDec.metricName, results.srcDec.metricValue, results.srcDec.metricUnit);
        if results.modComparison.enabled
            fprintf(fidR, 'ACM Recommendation  : %s (%.1f Mbps error-free target)\n', ...
                results.modComparison.acmRecommended, results.modComparison.acmBitrate_Mbps);
        end
    end
    saved.reportFile = reportPath;
end

function printSummary(results)
    lb = results.linkBudget;
    phy = results.phy;
    fprintf('\n====================================================================\n');
    fprintf(' STARLINK LEO DIGITAL COMMUNICATIONS LEARNING MODEL\n');
    fprintf('====================================================================\n');
    fprintf(' Input       : %-8s (%s) | %d info bits\n', ...
        upper(results.srcEnc.inputType), results.srcEnc.sourceLabel, phy.numInfoBits);
    fprintf(' Coding/Mod  : %s (R=%.3f, %d frames) + %s (%d-ary, %.1f Mbps)\n', ...
        results.cfg.channelCoding, lb.effCodeRate, phy.numFrames, lb.modulation, lb.modOrder, lb.infoBitrate_Mbps);
    fprintf(' Distance    : %.1f km (El=%.1f deg) | Excess Noise: %+.2f dB\n', ...
        lb.distance_km, lb.elevation_deg, lb.noiseExcess_dB);
    fprintf(' Link/SNR    : FSPL=%.2f dB | Es/N0=%.2f dB | MeasSNR=%.2f dB | EVM=%.1f%%\n', ...
        lb.fspl_dB, lb.esno_dB, phy.measuredSNR_dB, phy.evmPct);
    fprintf('--------------------------------------------------------------------\n');
    fprintf(' Raw BER (Pre-FEC)       : %.6e (%d errors)\n', phy.rawBER, phy.rawBitErrors);
    fprintf(' Theoretical Uncoded BER : %.6e\n', phy.theoreticalBER);
    fprintf(' Output BER (%-4s)       : %.6e (%d errors, %.1f avg iters)\n', ...
        results.cfg.channelCoding, phy.infoBER, phy.infoBitErrors, phy.meanLdpcIter);
    fprintf(' Eye Opening (I-Rail)    : %.1f%% (1-sigma height=%.3f)\n', ...
        phy.eyeOpeningPct, phy.eyeHeight1Sigma);
    fprintf(' %-24s: %.4f %s\n', results.srcDec.metricName, results.srcDec.metricValue, results.srcDec.metricUnit);
    if results.modComparison.enabled
        fprintf(' ACM Recommended Mod     : %s (%.1f Mbps)\n', ...
            results.modComparison.acmRecommended, results.modComparison.acmBitrate_Mbps);
    end
    fprintf(' Runtime                 : %.2f s\n', results.elapsedSec);
    fprintf('====================================================================\n\n');
end
