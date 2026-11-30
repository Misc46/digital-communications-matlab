function varargout = starlink_modem(action, varargin)
%STARLINK_MODEM Unified multi-order modulation, demodulation, LLR, and theory engine.
%
%   Supported modulation schemes (complete modulation freedom):
%     PSK  : 'BPSK', 'QPSK', '8-PSK', '16-PSK'
%     QAM  : '16-QAM', '64-QAM', '256-QAM'
%     APSK : '16-APSK', '32-APSK'   (DVB-S2 / Starlink ring constellations)
%     PAM  : '2-PAM', '4-PAM', '8-PAM'
%
%   Actions:
%     list = starlink_modem('list')
%     spec = starlink_modem('info', modName)
%     sym  = starlink_modem('modulate', bits, modName)
%     bits = starlink_modem('demod_hard', rxSym, modName)
%     llr  = starlink_modem('demod_llr', rxSym, modName, noiseVar)
%     ber  = starlink_modem('theory_ber', ebno_dB, modName)

    switch lower(char(action))
        case 'list'
            varargout{1} = {'BPSK', 'QPSK', '8-PSK', '16-PSK', ...
                            '16-QAM', '64-QAM', '256-QAM', ...
                            '16-APSK', '32-APSK', ...
                            '2-PAM', '4-PAM', '8-PAM'};

        case 'info'
            varargout{1} = getModSpec(varargin{1});

        case 'modulate'
            bits = double(varargin{1}(:));
            spec = getModSpec(varargin{2});
            varargout{1} = modulateBits(bits, spec);

        case 'demod_hard'
            rxSym = varargin{1}(:);
            spec = getModSpec(varargin{2});
            varargout{1} = demodHard(rxSym, spec);

        case 'demod_llr'
            rxSym = varargin{1}(:);
            spec = getModSpec(varargin{2});
            noiseVar = max(double(varargin{3}), 1e-12);
            varargout{1} = demodLLR(rxSym, spec, noiseVar);

        case 'theory_ber'
            ebno_dB = double(varargin{1});
            spec = getModSpec(varargin{2});
            varargout{1} = theoryBER(ebno_dB, spec);

        otherwise
            error('starlink_modem:UnknownAction', 'Unknown action: %s', char(action));
    end
end

function spec = getModSpec(modName)
    key = upper(strtrim(char(modName)));
    % Allow convenient aliases
    key = strrep(key, ' ', '');
    if strcmp(key, 'BPAM') || strcmp(key, 'B-PAM')
        key = '2-PAM';
    elseif strcmp(key, '8PSK')
        key = '8-PSK';
    elseif strcmp(key, '16PSK')
        key = '16-PSK';
    elseif strcmp(key, '16QAM')
        key = '16-QAM';
    elseif strcmp(key, '64QAM')
        key = '64-QAM';
    elseif strcmp(key, '256QAM')
        key = '256-QAM';
    elseif strcmp(key, '16APSK')
        key = '16-APSK';
    elseif strcmp(key, '32APSK')
        key = '32-APSK';
    elseif strcmp(key, '2PAM')
        key = '2-PAM';
    elseif strcmp(key, '4PAM')
        key = '4-PAM';
    elseif strcmp(key, '8PAM')
        key = '8-PAM';
    end

    spec = struct();
    spec.name = key;
    spec.phaseOffset = 0;
    spec.apskM = [];
    spec.apskRadii = [];
    spec.pamScale = 1.0;

    switch key
        case 'BPSK'
            spec.family = 'PSK'; spec.M = 2;   spec.k = 1; spec.phaseOffset = 0;
            spec.isReal = true;
            spec.constellation = pskmod((0:1).', 2, 0);
        case 'QPSK'
            spec.family = 'PSK'; spec.M = 4;   spec.k = 2; spec.phaseOffset = pi/4;
            spec.isReal = false;
            spec.constellation = pskmod((0:3).', 4, pi/4);
        case '8-PSK'
            spec.family = 'PSK'; spec.M = 8;   spec.k = 3; spec.phaseOffset = pi/8;
            spec.isReal = false;
            spec.constellation = pskmod((0:7).', 8, pi/8);
        case '16-PSK'
            spec.family = 'PSK'; spec.M = 16;  spec.k = 4; spec.phaseOffset = pi/16;
            spec.isReal = false;
            spec.constellation = pskmod((0:15).', 16, pi/16);
        case '16-QAM'
            spec.family = 'QAM'; spec.M = 16;  spec.k = 4;
            spec.isReal = false;
            spec.constellation = qammod((0:15).', 16, 'UnitAveragePower', true);
        case '64-QAM'
            spec.family = 'QAM'; spec.M = 64;  spec.k = 6;
            spec.isReal = false;
            spec.constellation = qammod((0:63).', 64, 'UnitAveragePower', true);
        case '256-QAM'
            spec.family = 'QAM'; spec.M = 256; spec.k = 8;
            spec.isReal = false;
            spec.constellation = qammod((0:255).', 256, 'UnitAveragePower', true);
        case '16-APSK'
            spec.family = 'APSK'; spec.M = 16; spec.k = 4;
            spec.apskM = [4 12];
            rRaw = [1 2.85];
            spec.apskRadii = rRaw / sqrt(sum(spec.apskM .* (rRaw.^2)) / sum(spec.apskM));
            spec.isReal = false;
            spec.constellation = apskmod((0:15).', spec.apskM, spec.apskRadii);
        case '32-APSK'
            spec.family = 'APSK'; spec.M = 32; spec.k = 5;
            spec.apskM = [4 12 16];
            rRaw = [1 2.72 4.87];
            spec.apskRadii = rRaw / sqrt(sum(spec.apskM .* (rRaw.^2)) / sum(spec.apskM));
            spec.isReal = false;
            spec.constellation = apskmod((0:31).', spec.apskM, spec.apskRadii);
        case '2-PAM'
            spec.family = 'PAM'; spec.M = 2;   spec.k = 1;
            spec.isReal = true;
            rawC = pammod((0:1).', 2, 0, 'gray');
            spec.pamScale = sqrt(mean(abs(rawC).^2));
            spec.constellation = rawC / spec.pamScale;
        case '4-PAM'
            spec.family = 'PAM'; spec.M = 4;   spec.k = 2;
            spec.isReal = true;
            rawC = pammod((0:3).', 4, 0, 'gray');
            spec.pamScale = sqrt(mean(abs(rawC).^2));
            spec.constellation = rawC / spec.pamScale;
        case '8-PAM'
            spec.family = 'PAM'; spec.M = 8;   spec.k = 3;
            spec.isReal = true;
            rawC = pammod((0:7).', 8, 0, 'gray');
            spec.pamScale = sqrt(mean(abs(rawC).^2));
            spec.constellation = rawC / spec.pamScale;
        otherwise
            error('starlink_modem:UnsupportedModulation', ...
                'Unsupported modulation "%s". Supported: %s', ...
                char(modName), strjoin(starlink_modem('list'), ', '));
    end
end

function sym = modulateBits(bits, spec)
    switch spec.family
        case 'PSK'
            sym = pskmod(bits, spec.M, spec.phaseOffset, 'InputType', 'bit');
        case 'QAM'
            sym = qammod(bits, spec.M, 'InputType', 'bit', 'UnitAveragePower', true);
        case 'APSK'
            sym = apskmod(bits, spec.apskM, spec.apskRadii, 'InputType', 'bit');
        case 'PAM'
            k = spec.k;
            bitMat = reshape(bits, k, []);
            weights = 2 .^ (k - 1 : -1 : 0);
            intSym = (weights * bitMat).';
            sym = pammod(intSym, spec.M, 0, 'gray') / spec.pamScale;
    end
    sym = complex(sym(:));
end

function bits = demodHard(rxSym, spec)
    switch spec.family
        case 'PSK'
            bits = double(pskdemod(rxSym, spec.M, spec.phaseOffset, 'OutputType', 'bit'));
        case 'QAM'
            bits = double(qamdemod(rxSym, spec.M, 'OutputType', 'bit', 'UnitAveragePower', true));
        case 'APSK'
            bits = double(apskdemod(rxSym, spec.apskM, spec.apskRadii, 'OutputType', 'bit'));
        case 'PAM'
            intSym = pamdemod(real(rxSym) * spec.pamScale, spec.M, 0, 'gray');
            bits = double(reshape((dec2bin(intSym, spec.k) - '0').', [], 1));
    end
    bits = bits(:);
end

function llr = demodLLR(rxSym, spec, noiseVar)
    switch spec.family
        case 'PSK'
            llr = pskdemod(rxSym, spec.M, spec.phaseOffset, 'OutputType', 'approxllr', 'NoiseVariance', noiseVar);
        case 'QAM'
            llr = qamdemod(rxSym, spec.M, 'OutputType', 'approxllr', 'UnitAveragePower', true, 'NoiseVariance', noiseVar);
        case 'APSK'
            llr = apskdemod(rxSym, spec.apskM, spec.apskRadii, 'OutputType', 'approxllr', 'NoiseVariance', noiseVar);
        case 'PAM'
            % Exact max-log bitwise LLR for real Gray-coded M-PAM in complex AWGN (N0/2 per axis)
            yI = real(rxSym(:));
            M = spec.M;
            k = spec.k;
            cPts = real(spec.constellation(:)).'; % 1 x M
            bitLabels = dec2bin(0:M-1, k) - '0';  % M x k
            dist2 = (yI - cPts).^2;               % Nsym x M
            llrMat = zeros(k, numel(yI));
            for j = 1:k
                idx0 = (bitLabels(:, j) == 0);
                idx1 = (bitLabels(:, j) == 1);
                d0 = min(dist2(:, idx0), [], 2);
                d1 = min(dist2(:, idx1), [], 2);
                % Real-axis noise variance is noiseVar/2 => factor 1/(2*sigma^2) = 1/noiseVar
                llrMat(j, :) = ((d1 - d0) / noiseVar).';
            end
            llr = llrMat(:);
    end
    llr = double(max(min(llr(:), 50), -50));
end

function ber = theoryBER(ebno_dB, spec)
    % Compute coherent theoretical uncoded BER vs channel-bit Eb/N0 (dB)
    ebno_dB = double(ebno_dB);
    ebnoLin = 10.^(ebno_dB / 10);
    switch spec.family
        case 'PSK'
            if spec.M <= 4
                ber = qfunc(sqrt(2 * ebnoLin));
            else
                ber = berawgn(ebno_dB, 'psk', spec.M, 'nondiff');
            end
        case 'QAM'
            ber = berawgn(ebno_dB, 'qam', spec.M);
        case 'PAM'
            ber = berawgn(ebno_dB, 'pam', spec.M);
        case 'APSK'
            % Nearest-neighbor union-bound approximation using minimum Euclidean distance
            cPts = spec.constellation(:);
            D = abs(cPts - cPts.');
            D(D == 0) = inf;
            dMin = min(D(:));
            % Average nearest neighbors on outer/inner rings ~2.5
            esnoLin = ebnoLin * spec.k;
            ber = min(0.5, (2.5 / spec.k) * qfunc(dMin * sqrt(esnoLin / 2)));
    end
    ber = max(min(ber, 0.5), 0);
end
