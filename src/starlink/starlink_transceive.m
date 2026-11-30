function res = starlink_transceive(txInfoBits, linkBudget, cfg, varargin)
%STARLINK_TRANSCEIVE End-to-end LDPC + Multi-Order Modulation + RRC simulation.
%
%   RES = STARLINK_TRANSCEIVE(TXINFOBITS, LINKBUDGET, CFG) executes:
%     1) DVB-S2 LDPC encoding (or uncoded framing)
%     2) Configurable modulation via starlink_modem (PSK, QAM, APSK, PAM)
%     3) Root-Raised Cosine (RRC) pulse shaping
%     4) Complex AWGN channel matched to LINKBUDGET.esno_dB
%     5) RX RRC matched filtering, timing sampling, eye capture & PSD capture
%     6) Pre-FEC hard demodulation (raw BER) + soft LLR LDPC decoding (post-FEC BER)
%     7) Empirical symbol SNR & EVM (%) measurement

    captureWaveforms = true;
    if numel(varargin) >= 2 && strcmpi(varargin{1}, 'CaptureWaveforms')
        captureWaveforms = logical(varargin{2});
    end

    txInfoBits = double(txInfoBits(:));
    nInfoOrig = numel(txInfoBits);
    modSpec = starlink_modem('info', cfg.modulation);
    kMod = modSpec.k;

    % 1. Channel Coding (DVB-S2 LDPC or Uncoded)
    useLDPC = strcmpi(cfg.channelCoding, 'LDPC');
    if useLDPC
        ldpc = starlink_ldpc_init(cfg.ldpcCodeRate);
        K = ldpc.NumInfoBits;
        N = ldpc.BlockLength;
        numFrames = ceil(nInfoOrig / K);
        nPadInfo = numFrames * K - nInfoOrig;
        txInfoPadded = [txInfoBits; zeros(nPadInfo, 1)];
        infoMat = reshape(txInfoPadded, K, numFrames);
        codedMat = ldpcEncode(infoMat, ldpc.encCfg);
        txCodedBits = double(codedMat(:));
        nPadMod = mod(-numel(txCodedBits), kMod);
        txChannelBits = [txCodedBits; zeros(nPadMod, 1)];
    else
        numFrames = 1;
        nPadInfo = mod(-nInfoOrig, kMod);
        txInfoPadded = [txInfoBits; zeros(nPadInfo, 1)];
        txChannelBits = txInfoPadded;
        nPadMod = 0;
        K = numel(txInfoPadded);
        N = K;
    end

    % 2. Modulation (Unit Average Symbol Energy Es = 1)
    txSym = starlink_modem('modulate', txChannelBits, modSpec.name);
    numSymbols = numel(txSym);

    % 3. RRC Pulse Shaping
    sps = cfg.samplesPerSymbol;
    span = cfg.rrcSpanSymbols;
    rrc = rcosdesign(cfg.rrcRolloff, span, sps, 'sqrt');
    txWave = upfirdn(txSym, rrc, sps);

    % 4. Satellite Channel AWGN (matched to Es/N0 from Starlink link budget)
    esnoLin = 10^(linkBudget.esno_dB / 10);
    N0 = 1.0 / max(esnoLin, 1e-12);
    noiseSigma = sqrt(N0 / 2.0);
    noiseWave = noiseSigma * (randn(size(txWave)) + 1j * randn(size(txWave)));
    rxWave = txWave + noiseWave;

    % 5. RX Matched Filtering & Symbol Timing Recovery
    groupDelay = span * sps;
    startIdx = groupDelay + 1;

    if captureWaveforms
        rxWaveMF = upfirdn(rxWave, rrc, 1, 1);
        sampleIndices = startIdx : sps : startIdx + (numSymbols - 1) * sps;
        rxSym = rxWaveMF(sampleIndices);
    else
        rxDecim = upfirdn(rxWave, rrc, 1, sps);
        rxSym = rxDecim(span + 1 : span + numSymbols);
        rxWaveMF = [];
    end
    rxSym = rxSym(:);

    % 6. Pre-FEC Hard Demodulation (Raw Channel BER) & Empirical SNR / EVM
    rxChannelBitsHard = starlink_modem('demod_hard', rxSym, modSpec.name);
    rawBitErrors = sum(double(rxChannelBitsHard) ~= txChannelBits);
    rawBER = rawBitErrors / numel(txChannelBits);

    symErrVec = rxSym - txSym;
    sigPwr = mean(abs(txSym).^2);
    errPwr = mean(abs(symErrVec).^2);
    measuredSNR_dB = 10 * log10(sigPwr / max(errPwr, 1e-12));
    evmPct = 100 * sqrt(errPwr / sigPwr);

    % Theoretical coherent uncoded BER at channel-bit Eb/N0
    theoreticalUncodedBER = starlink_modem('theory_ber', linkBudget.ebn0_uncoded_dB, modSpec.name);

    % 7. Post-FEC LDPC Decoding
    if useLDPC
        rxLLR = starlink_modem('demod_llr', rxSym, modSpec.name, N0);
        if nPadMod > 0
            rxLLR = rxLLR(1:end-nPadMod);
        end
        llrMat = reshape(rxLLR, N, numFrames);
        [decodedMat, actualIter, finalParity] = ldpcDecode(llrMat, ldpc.decCfg, cfg.ldpcMaxIter);
        decodedFull = double(decodedMat(:));
        rxInfoBits = decodedFull(1:nInfoOrig);
        meanLdpcIter = mean(actualIter);
        failedParityChecks = sum(any(finalParity ~= 0, 1));
    else
        rxInfoBits = double(rxChannelBitsHard(1:nInfoOrig));
        meanLdpcIter = 0;
        failedParityChecks = 0;
    end

    infoBitErrors = sum(rxInfoBits ~= txInfoBits);
    infoBER = infoBitErrors / nInfoOrig;

    % 8. Eye Diagram, Constellation & PSD Capture
    res = struct();
    res.modulation          = modSpec.name;
    res.modOrder            = modSpec.M;
    res.bitsPerSymbol       = modSpec.k;
    res.numInfoBits         = nInfoOrig;
    res.numCodedBits        = numel(txChannelBits);
    res.numFrames           = numFrames;
    res.numSymbols          = numSymbols;
    res.rawBitErrors        = rawBitErrors;
    res.rawBER              = rawBER;
    res.infoBitErrors       = infoBitErrors;
    res.infoBER             = infoBER;
    res.theoreticalQpskBER  = theoreticalUncodedBER; % Backward-compatible alias
    res.theoreticalBER      = theoreticalUncodedBER;
    res.measuredSNR_dB      = measuredSNR_dB;
    res.evmPct              = evmPct;
    res.meanLdpcIter        = meanLdpcIter;
    res.failedParityFrames  = failedParityChecks;
    res.rxInfoBits          = rxInfoBits;

    if captureWaveforms
        nEyeSyms = min(cfg.eyeMaxSymbols, numSymbols - 2);
        nEyePairs = max(1, floor(nEyeSyms / 2));
        eyeNumSamples = nEyePairs * 2 * sps;
        eyeEndIdx = min(numel(rxWaveMF), startIdx + eyeNumSamples - 1);
        res.eyeSlice = rxWaveMF(startIdx : eyeEndIdx);

        nConst = min(2500, numSymbols);
        res.txSymSample = txSym(1:nConst);
        res.rxSymSample = rxSym(1:nConst);
        res.idealConstellation = modSpec.constellation;

        % Capture normalized Welch PSD for TX & RX signals (educational spectrum view)
        nPsdSamples = min(numel(txWave), 32768);
        [pxxTx, fPsd] = pwelch(txWave(1:nPsdSamples), hann(512), 256, 512, sps, 'centered');
        [pxxRx, ~]    = pwelch(rxWave(1:nPsdSamples), hann(512), 256, 512, sps, 'centered');
        res.psdFreqNorm = fPsd; % Normalized to symbol rate Rs ([-sps/2, +sps/2])
        res.psdTx_dB    = 10 * log10(max(pxxTx, 1e-12));
        res.psdRx_dB    = 10 * log10(max(pxxRx, 1e-12));

        % Generalized multi-level eye opening metric on In-Phase rail
        iLevels = uniquetol(real(modSpec.constellation), 1e-3);
        noiseStdI = std(real(symErrVec));
        if numel(iLevels) >= 2
            dI = min(diff(iLevels));
            eyeHeight1Sigma = max(0, dI - 2 * noiseStdI);
            eyeMinMargin = dI - 2 * max(abs(real(symErrVec(1:min(500, numel(symErrVec))))));
            eyeOpeningPct = max(0, min(100, 100 * (1 - 2 * noiseStdI / dI)));
        else
            dI = 1.0;
            eyeHeight1Sigma = 0;
            eyeMinMargin = 0;
            eyeOpeningPct = 0;
        end

        res.eyeLevelStep      = dI;
        res.eyeMeanSeparation = dI;
        res.eyeHeight1Sigma   = eyeHeight1Sigma;
        res.eyeMinMargin      = eyeMinMargin;
        res.eyeOpeningPct     = eyeOpeningPct;
    else
        res.eyeSlice           = [];
        res.txSymSample        = [];
        res.rxSymSample        = [];
        res.idealConstellation = modSpec.constellation;
        res.psdFreqNorm        = [];
        res.psdTx_dB           = [];
        res.psdRx_dB           = [];
        res.eyeLevelStep       = NaN;
        res.eyeMeanSeparation  = NaN;
        res.eyeHeight1Sigma    = NaN;
        res.eyeMinMargin       = NaN;
        res.eyeOpeningPct      = NaN;
    end
end
