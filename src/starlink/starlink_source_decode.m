function srcDec = starlink_source_decode(rxInfoBits, srcEnc, cfg)
%STARLINK_SOURCE_DECODE Reconstruct image, sound, text, or video payload and compute quality metrics.
%
%   SRCDEC = STARLINK_SOURCE_DECODE(RXINFOBITS, SRCENC, CFG) converts the
%   decoded bit stream back to the original modality and evaluates fidelity.

    B = srcEnc.bitDepth;
    nExpectedBits = srcEnc.numItems * B;
    rxBitsTrim = double(rxInfoBits(1:nExpectedBits));
    bitMat = reshape(rxBitsTrim, B, srcEnc.numItems);
    weights = 2 .^ (B - 1 : -1 : 0);
    vals = weights * bitMat;

    srcDec = struct();
    srcDec.inputType = srcEnc.inputType;

    switch srcEnc.inputType
        case 'text'
            rxBytes = uint8(vals(:));
            rxText = char(rxBytes.');
            cer = mean(rxBytes ~= srcEnc.rawBytes);

            srcDec.rxBytes     = rxBytes;
            srcDec.rxText      = rxText;
            srcDec.cer         = cer;
            srcDec.metricName  = 'Character Error Rate (CER)';
            srcDec.metricValue = cer;
            srcDec.metricUnit  = '';

        case 'image'
            rxBytes = uint8(vals(:));
            rxImg = reshape(rxBytes, srcEnc.imgSize);
            mse = mean((double(rxImg(:)) - double(srcEnc.origImg(:))).^2);
            if mse == 0
                psnr_dB = Inf;
            else
                psnr_dB = 10 * log10((255^2) / mse);
            end
            try
                ssimVal = ssim(rxImg, srcEnc.origImg);
            catch
                ssimVal = NaN;
            end

            srcDec.rxImg       = rxImg;
            srcDec.mse         = mse;
            srcDec.psnr_dB     = psnr_dB;
            srcDec.ssim        = ssimVal;
            srcDec.metricName  = 'PSNR';
            srcDec.metricValue = psnr_dB;
            srcDec.metricUnit  = 'dB';

        case 'sound'
            rxAudio = (vals(:) / srcEnc.qLevels) * 2.0 - 1.0;
            rxAudio = max(min(rxAudio, 1.0), -1.0);

            quantErrPower = sum((srcEnc.origAudio - srcEnc.quantAudio).^2);
            sigPower = sum(srcEnc.origAudio.^2);
            if quantErrPower == 0
                quantSNR_dB = Inf;
            else
                quantSNR_dB = 10 * log10(max(sigPower, eps) / quantErrPower);
            end

            chanErrPower = sum((srcEnc.quantAudio - rxAudio).^2);
            qSigPower = sum(srcEnc.quantAudio.^2);
            if chanErrPower == 0
                channelAudioSNR_dB = Inf;
            else
                channelAudioSNR_dB = 10 * log10(max(qSigPower, eps) / chanErrPower);
            end

            e2eErrPower = sum((srcEnc.origAudio - rxAudio).^2);
            if e2eErrPower == 0
                endToEndSNR_dB = Inf;
            else
                endToEndSNR_dB = 10 * log10(max(sigPower, eps) / e2eErrPower);
            end

            srcDec.rxAudio            = rxAudio;
            srcDec.sampleRate         = srcEnc.sampleRate;
            srcDec.quantSNR_dB        = quantSNR_dB;
            srcDec.channelAudioSNR_dB = channelAudioSNR_dB;
            srcDec.endToEndSNR_dB     = endToEndSNR_dB;
            srcDec.metricName         = 'End-to-End Audio SNR';
            srcDec.metricValue        = endToEndSNR_dB;
            srcDec.metricUnit         = 'dB';

        case 'video'
            rxBytes = uint8(vals(:));
            rxVideo = reshape(rxBytes, srcEnc.vidSize);
            nF = srcEnc.numFrames;
            framePSNR = zeros(1, nF);
            for f = 1:nF
                diffF = double(rxVideo(:, :, :, f)) - double(srcEnc.origVideo(:, :, :, f));
                mseF = mean(diffF(:).^2);
                if mseF == 0
                    framePSNR(f) = Inf;
                else
                    framePSNR(f) = 10 * log10((255^2) / mseF);
                end
            end

            mseAll = mean((double(rxVideo(:)) - double(srcEnc.origVideo(:))).^2);
            if mseAll == 0
                psnr_dB = Inf;
            else
                psnr_dB = 10 * log10((255^2) / mseAll);
            end

            srcDec.rxVideo     = rxVideo;
            srcDec.frameRate   = srcEnc.frameRate;
            srcDec.numFrames   = nF;
            srcDec.framePSNR   = framePSNR;
            srcDec.mse         = mseAll;
            srcDec.psnr_dB     = psnr_dB;
            srcDec.metricName  = 'Video PSNR';
            srcDec.metricValue = psnr_dB;
            srcDec.metricUnit  = 'dB';
    end

    if nargin < 3 || isempty(cfg)
        return;
    end
end
