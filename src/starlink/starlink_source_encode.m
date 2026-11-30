function srcEnc = starlink_source_encode(cfg)
%STARLINK_SOURCE_ENCODE Load and serialize image, sound, text, or video inputs to bits.
%
%   SRCENC = STARLINK_SOURCE_ENCODE(CFG) supports:
%     - 'image': reads RGB/grayscale/indexed image -> uint8 -> 8 bits/channel pixel
%     - 'sound': reads WAV/audio -> mono -> uniform PCM quantized 8 or 16 bits
%     - 'text' : reads text file or cfg.inlineText -> 8 bits/byte
%     - 'video': reads MP4/AVI/MOV frames via VideoReader -> uint8 4D array -> 8 bits/channel pixel

    srcEnc = struct();
    srcEnc.inputType = cfg.inputType;

    switch cfg.inputType
        case 'text'
            if ~isempty(cfg.inlineText)
                rawBytes = uint8(char(cfg.inlineText(:)));
                sourceLabel = 'Inline Text';
            else
                if ~exist(cfg.inputPath, 'file')
                    error('starlink_source_encode:FileNotFound', ...
                        'Text input file not found: %s', cfg.inputPath);
                end
                fid = fopen(cfg.inputPath, 'r');
                if fid < 0
                    error('starlink_source_encode:OpenFailed', ...
                        'Unable to open text file: %s', cfg.inputPath);
                end
                cleaner = onCleanup(@() fclose(fid));
                rawBytes = fread(fid, '*uint8');
                [~, fname, fext] = fileparts(cfg.inputPath);
                sourceLabel = [fname fext];
            end

            if isempty(rawBytes)
                error('starlink_source_encode:EmptyText', 'Text input is empty.');
            end

            bits = double(reshape((dec2bin(rawBytes, 8) - '0').', [], 1));

            srcEnc.sourceLabel = sourceLabel;
            srcEnc.rawBytes    = rawBytes;
            srcEnc.origText    = char(rawBytes.');
            srcEnc.numItems    = numel(rawBytes);
            srcEnc.bitDepth    = 8;
            srcEnc.bits        = bits;

        case 'image'
            if ~exist(cfg.inputPath, 'file')
                error('starlink_source_encode:FileNotFound', ...
                    'Image input file not found: %s', cfg.inputPath);
            end
            [imgRaw, cmap] = imread(cfg.inputPath);
            if ~isempty(cmap)
                imgUint8 = uint8(round(ind2rgb(imgRaw, cmap) * 255));
            elseif islogical(imgRaw)
                imgUint8 = uint8(imgRaw) * 255;
            elseif isa(imgRaw, 'uint16')
                imgUint8 = uint8(round(double(imgRaw) / 65535 * 255));
            elseif isfloat(imgRaw)
                imgUint8 = uint8(round(max(min(imgRaw, 1.0), 0.0) * 255));
            else
                imgUint8 = uint8(imgRaw);
            end

            if ndims(imgUint8) == 3 && size(imgUint8, 3) == 4
                imgUint8 = imgUint8(:, :, 1:3);
            end

            if isfinite(cfg.imageMaxDim) && max(size(imgUint8, 1), size(imgUint8, 2)) > cfg.imageMaxDim
                scale = cfg.imageMaxDim / max(size(imgUint8, 1), size(imgUint8, 2));
                newH = max(1, round(size(imgUint8, 1) * scale));
                newW = max(1, round(size(imgUint8, 2) * scale));
                imgUint8 = imresize(imgUint8, [newH, newW]);
            end

            rawBytes = imgUint8(:);
            bits = double(reshape((dec2bin(rawBytes, 8) - '0').', [], 1));

            [~, fname, fext] = fileparts(cfg.inputPath);
            srcEnc.sourceLabel = [fname fext];
            srcEnc.origImg     = imgUint8;
            srcEnc.imgSize     = size(imgUint8);
            srcEnc.numItems    = numel(rawBytes);
            srcEnc.bitDepth    = 8;
            srcEnc.bits        = bits;

        case 'sound'
            if ~exist(cfg.inputPath, 'file')
                error('starlink_source_encode:FileNotFound', ...
                    'Audio input file not found: %s', cfg.inputPath);
            end
            [audioRaw, fs] = audioread(cfg.inputPath);
            if size(audioRaw, 2) > 1
                audioMono = mean(double(audioRaw), 2);
            else
                audioMono = double(audioRaw(:));
            end
            audioMono = max(min(audioMono, 1.0), -1.0);

            if isfinite(cfg.audioMaxSeconds) && cfg.audioMaxSeconds > 0
                maxSamples = round(cfg.audioMaxSeconds * fs);
                if numel(audioMono) > maxSamples
                    audioMono = audioMono(1:maxSamples);
                end
            end

            B = cfg.audioBits;
            qLevels = 2^B - 1;
            qIdx = round((audioMono + 1.0) / 2.0 * qLevels);
            qIdx = max(min(qIdx, qLevels), 0);
            audioQuant = (qIdx / qLevels) * 2.0 - 1.0;

            bits = double(reshape((dec2bin(qIdx, B) - '0').', [], 1));

            [~, fname, fext] = fileparts(cfg.inputPath);
            srcEnc.sourceLabel = [fname fext];
            srcEnc.sampleRate  = fs;
            srcEnc.origAudio   = audioMono;
            srcEnc.quantAudio  = audioQuant;
            srcEnc.qLevels     = qLevels;
            srcEnc.numItems    = numel(audioMono);
            srcEnc.bitDepth    = B;
            srcEnc.bits        = bits;

        case 'video'
            if ~exist(cfg.inputPath, 'file')
                error('starlink_source_encode:FileNotFound', ...
                    'Video input file not found: %s', cfg.inputPath);
            end
            vr = VideoReader(cfg.inputPath);
            frameRate = vr.FrameRate;
            if ~isfinite(frameRate) || frameRate <= 0
                frameRate = 15;
            end

            frames = {};
            while hasFrame(vr)
                if isfinite(cfg.videoMaxFrames) && numel(frames) >= cfg.videoMaxFrames
                    break;
                end
                fr = readFrame(vr);
                if ~isa(fr, 'uint8')
                    fr = im2uint8(fr);
                end
                if ndims(fr) == 2
                    fr = repmat(fr, [1 1 3]);
                elseif size(fr, 3) == 4
                    fr = fr(:, :, 1:3);
                end
                if isfinite(cfg.videoMaxDim) && max(size(fr, 1), size(fr, 2)) > cfg.videoMaxDim
                    scale = cfg.videoMaxDim / max(size(fr, 1), size(fr, 2));
                    % Keep even dimensions for MPEG-4 VideoWriter compatibility
                    newH = max(2, 2 * round(size(fr, 1) * scale / 2));
                    newW = max(2, 2 * round(size(fr, 2) * scale / 2));
                    fr = imresize(fr, [newH, newW]);
                end
                frames{end+1} = fr; %#ok<AGROW>
            end

            if isempty(frames)
                error('starlink_source_encode:EmptyVideo', 'Video file contains 0 readable frames.');
            end

            vid4D = cat(4, frames{:});
            rawBytes = vid4D(:);
            bits = double(reshape((dec2bin(rawBytes, 8) - '0').', [], 1));

            [~, fname, fext] = fileparts(cfg.inputPath);
            srcEnc.sourceLabel = [fname fext];
            srcEnc.origVideo   = vid4D;
            srcEnc.vidSize     = size(vid4D);
            srcEnc.frameRate   = frameRate;
            srcEnc.numFrames   = size(vid4D, 4);
            srcEnc.numItems    = numel(rawBytes);
            srcEnc.bitDepth    = 8;
            srcEnc.bits        = bits;
    end
end
