function ldpc = starlink_ldpc_init(codeRate)
%STARLINK_LDPC_INIT Initialize and cache DVB-S2 LDPC encoder/decoder configs.
%
%   LDPC = STARLINK_LDPC_INIT(CODERATE) returns cached ldpcEncoderConfig and
%   ldpcDecoderConfig objects for standard DVB-S2 block length N = 64800.
%
%   Supported DVB-S2 code rates:
%     1/4, 1/3, 2/5, 1/2, 3/5, 2/3, 3/4, 4/5, 5/6, 8/9, 9/10.

    persistent cache
    if isempty(cache)
        cache = struct();
    end

    validRates = [1/4, 1/3, 2/5, 1/2, 3/5, 2/3, 3/4, 4/5, 5/6, 8/9, 9/10];
    [minDiff, idx] = min(abs(validRates - codeRate));
    if minDiff > 1e-4
        error('starlink_ldpc_init:InvalidRate', ...
            'Unsupported DVB-S2 LDPC code rate %.4f. Choose from 1/4, 1/3, 2/5, 1/2, 3/5, 2/3, 3/4, 4/5, 5/6, 8/9, 9/10.', ...
            codeRate);
    end
    snappedRate = validRates(idx);
    key = sprintf('r_%06d', round(snappedRate * 1e6));

    if ~isfield(cache, key)
        H = dvbs2ldpc(snappedRate);
        encCfg = ldpcEncoderConfig(H);
        decCfg = ldpcDecoderConfig(H);

        entry = struct();
        entry.codeRate    = snappedRate;
        entry.H           = H;
        entry.encCfg      = encCfg;
        entry.decCfg      = decCfg;
        entry.BlockLength = encCfg.BlockLength;
        entry.NumInfoBits = encCfg.NumInformationBits;
        entry.NumParity   = encCfg.NumParityCheckBits;
        cache.(key) = entry;
    end

    ldpc = cache.(key);
end
