function lb = starlink_link_budget(cfg)
%STARLINK_LINK_BUDGET Compute LEO satellite downlink budget, SNR, Eb/N0 & throughput.
%
%   LB = STARLINK_LINK_BUDGET(CFG) models a Starlink-style Ku-band LEO downlink
%   from slant distance CFG.distance_km, excess noise CFG.noise_dB, modulation
%   CFG.modulation, and coding rate CFG.ldpcCodeRate.

    c = 299792458;          % Speed of light (m/s)
    kB = 1.380649e-23;      % Boltzmann constant (J/K)
    earthRadius_km = 6371;  % Mean spherical Earth radius (km)

    modSpec = starlink_modem('info', cfg.modulation);
    bitsPerSym = modSpec.k;
    if strcmpi(cfg.channelCoding, 'LDPC')
        effCodeRate = cfg.ldpcCodeRate;
    else
        effCodeRate = 1.0;
    end

    d_km = double(cfg.distance_km);
    d_m = d_km * 1e3;
    lambda_m = c / cfg.carrierFreq_Hz;

    % Free-space path loss
    fspl_dB = fspl(d_m, lambda_m);

    % Geometric elevation angle from circular LEO orbit shell
    h_km = cfg.orbitAltitude_km;
    horizon_km = sqrt((earthRadius_km + h_km)^2 - earthRadius_km^2);
    belowHorizon = false;

    if d_km <= h_km
        sinEl = 1.0;
        elevation_deg = 90.0;
    else
        sinEl = ((earthRadius_km + h_km)^2 - earthRadius_km^2 - d_km^2) / (2 * earthRadius_km * d_km);
        if sinEl <= 0
            belowHorizon = true;
            sinEl = max(sinEl, sind(5));
            elevation_deg = max(asind(((earthRadius_km + h_km)^2 - earthRadius_km^2 - horizon_km^2) / (2 * earthRadius_km * horizon_km)), 0);
        else
            elevation_deg = asind(min(sinEl, 1.0));
        end
    end

    % Slant-path atmospheric loss
    airmass = 1.0 / max(sinEl, sind(5));
    atmLoss_dB = cfg.clearSkyLoss_dB * airmass;

    % Received power at user terminal
    rxPower_dBW = cfg.satEIRP_dBW - fspl_dB - atmLoss_dB - cfg.implLoss_dB + cfg.rxAntennaGain_dBi;

    % Thermal noise + user excess noise parameter
    n0_dBW_Hz = 10 * log10(kB * cfg.rxNoiseTemp_K);
    noiseBase_dBW = n0_dBW_Hz + 10 * log10(cfg.symbolRate_Hz);
    noiseTotal_dBW = noiseBase_dBW + cfg.noise_dB;

    if isfinite(cfg.ebn0Override_dB)
        mode = 'Manual Eb/N0 Override';
        ebn0_info_dB = double(cfg.ebn0Override_dB);
        esno_dB = ebn0_info_dB + 10 * log10(bitsPerSym * effCodeRate);
        ebn0_uncoded_dB = esno_dB - 10 * log10(bitsPerSym);
    else
        mode = 'Physical Link Budget';
        esno_dB = rxPower_dBW - noiseTotal_dBW;
        ebn0_uncoded_dB = esno_dB - 10 * log10(bitsPerSym);
        ebn0_info_dB = esno_dB - 10 * log10(bitsPerSym * effCodeRate);
    end

    % Throughput, spectral efficiency, and Shannon limit metrics
    rfBandwidth_Hz = cfg.symbolRate_Hz * (1 + cfg.rrcRolloff);
    spectralEff_bpsHz = (bitsPerSym * effCodeRate) / (1 + cfg.rrcRolloff);
    infoBitrate_Mbps = cfg.symbolRate_Hz * bitsPerSym * effCodeRate / 1e6;
    shannonCap_Mbps = (rfBandwidth_Hz / 1e6) * log2(1 + 10^(esno_dB / 10));
    shannonMinEbNo_dB = 10 * log10((2^spectralEff_bpsHz - 1) / max(spectralEff_bpsHz, eps));

    lb = struct();
    lb.mode               = mode;
    lb.modulation         = modSpec.name;
    lb.modOrder           = modSpec.M;
    lb.bitsPerSymbol      = bitsPerSym;
    lb.distance_km        = d_km;
    lb.horizon_km         = horizon_km;
    lb.elevation_deg      = elevation_deg;
    lb.belowHorizon       = belowHorizon;
    lb.carrierFreq_GHz    = cfg.carrierFreq_Hz / 1e9;
    lb.rfBandwidth_MHz    = rfBandwidth_Hz / 1e6;
    lb.fspl_dB            = fspl_dB;
    lb.atmLoss_dB         = atmLoss_dB;
    lb.implLoss_dB        = cfg.implLoss_dB;
    lb.satEIRP_dBW        = cfg.satEIRP_dBW;
    lb.rxGain_dBi         = cfg.rxAntennaGain_dBi;
    lb.rxPower_dBW        = rxPower_dBW;
    lb.noiseBase_dBW      = noiseBase_dBW;
    lb.noiseExcess_dB     = cfg.noise_dB;
    lb.noisePower_dBW     = noiseTotal_dBW;
    lb.effCodeRate        = effCodeRate;
    lb.snr_dB             = esno_dB;           % Symbol-bandwidth SNR = Es/N0
    lb.esno_dB            = esno_dB;
    lb.ebn0_uncoded_dB    = ebn0_uncoded_dB;
    lb.ebn0_info_dB       = ebn0_info_dB;
    lb.spectralEff_bpsHz  = spectralEff_bpsHz;
    lb.infoBitrate_Mbps   = infoBitrate_Mbps;
    lb.shannonCap_Mbps    = shannonCap_Mbps;
    lb.shannonMinEbNo_dB  = shannonMinEbNo_dB;
end
