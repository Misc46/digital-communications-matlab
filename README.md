# Starlink LEO Digital Communications Learning Model (MATLAB)

An upgraded, modular MATLAB learning model built from [johnskop7/digital-communications-matlab](https://github.com/johnskop7/digital-communications-matlab) and redesigned as a **Starlink-inspired Ku-band LEO satellite downlink laboratory**.

## Key Features & Upgrades

| Subsystem | Original Coursework Repo | Starlink Learning Model (`src/starlink/`) |
|---|---|---|
| **Architecture** | Monolithic 726-line script with hardcoded paths/SNRs | Modular pipeline (`config -> link_budget -> source_encode -> transceive -> source_decode -> plot`) + 3-tab Interactive UI |
| **Input Modalities** | Text (`rice_odd.txt`) and Audio (`soundfile1_lab2.wav`) | **Images** (`.png`/`.jpg`/`.tif`), **Sound** (`.wav` bipolar PCM), **Text** (`.txt` / inline), and **Video** (`.mp4`/`.avi`/`.mov`) |
| **Modulation Freedom** | Fixed symbol-rate QPSK / basic plots | **12 Modulation Schemes & Orders**: `BPSK`, `QPSK`, `8-PSK`, `16-PSK`, `16-APSK`, `32-APSK`, `16-QAM`, `64-QAM`, `256-QAM`, `2-PAM`, `4-PAM`, `8-PAM` |
| **Channel Coding** | None (uncoded) | **DVB-S2 LDPC** (`dvbs2ldpc`, $N = 64{,}800$, rates $1/4$ to $9/10$) with soft-LLR belief-propagation decoding + Uncoded mode |
| **Pulse Shaping** | None (1 sample/symbol) | **Root-Raised Cosine (RRC)** TX pulse shaping & RX matched filtering ($\alpha = 0.25$) |
| **Satellite Channel** | Fixed `awgn(..., 5)` / `15` | Variable **Distance (`distance_km`)** with LEO geometry, FSPL (`fspl`), slant-path atmospheric loss, and variable **Excess Noise (`noise_dB`)** |
| **Graphs & Telemetry** | Scatterplots & static dumps | **I/Q Eye Diagram** + Eye Opening %, **Dual-Axis BER & SNR** Distance/Noise sweeps, **All-Modulation BER vs SNR & Throughput Tradeoff**, **Constellation + EVM + Measured SNR**, **RRC PSD Spectrum**, **Starlink ACM Recommendation**, and reconstructed payloads |

> The original coursework files (`telecom_final.m`, `src/ioannis_litsos_implementation.m`, `Docs/`, and `Output/Ioannis/`) are preserved intact for reference.

---

## Project Structure

```text
digital-communications-matlab/
├── run_starlink_sim.m                 % Configurable learning script (edit parameters & Run)
├── launch_starlink_ui.m               % 3-Tab Interactive MATLAB Studio (dropdowns, sliders, tables)
├── src/
│   ├── ioannis_litsos_implementation.m
│   └── starlink/
│       ├── starlink_default_config.m  % Configuration & validation
│       ├── starlink_modem.m           % 12-scheme PSK/QAM/APSK/PAM modulator, LLR & theory engine
│       ├── starlink_link_budget.m     % LEO elevation, FSPL, atmospheric loss, SNR, throughput & Shannon limit
│       ├── starlink_ldpc_init.m       % Cached DVB-S2 LDPC encoder/decoder setup
│       ├── starlink_source_encode.m   % Image / Sound / Text / Video -> bit stream
│       ├── starlink_source_decode.m   % Bit stream -> reconstructed payload + PSNR / Audio SNR / CER
│       ├── starlink_transceive.m      % LDPC -> Modulation -> RRC TX -> Channel -> RRC RX -> Eye, PSD, EVM & LLRs
│       ├── starlink_simulate.m        % Single run + Distance/Noise sweeps + All-Modulation comparison + ACM
│       └── starlink_plot_results.m    % Generates Eye Diagram, BER+SNR, Modulation Comparison, Spectrum & Payload figures
├── Input/
│   ├── sample_image.png               % Default 160x120 RGB sample image
│   ├── soundfile1_lab2.wav            % Default 44.1 kHz audio clip
│   ├── rice_odd.txt                   % Default ASCII text file
│   └── sample_video.mp4               % Default 18-frame LEO satellite video clip
├── Output/
│   └── Starlink/                      % Saved PNG plots, simulation report, and reconstructed outputs
└── tests/
    └── verify_starlink_model.m        % Automated verification suite
```

---

## Quick Start (MATLAB R2024a)

Requires **MATLAB** with **Communications Toolbox**, **Signal Processing Toolbox**, and **Image Processing Toolbox**.

### Option 1: Interactive Learning Dashboard (Recommended)
```matlab
launch_starlink_ui
```
Use the dropdowns to choose **Input Modality** (`image`, `sound`, `text`, `video`) and **Modulation Scheme** (all 12 PSK/QAM/APSK/PAM orders), slide **Satellite Distance (km)** and **Excess Noise Penalty (dB)**, and switch tabs across:
1. **Live Link Overview**: Eye Diagram, Dual-Axis BER & SNR vs Distance, Constellation, and Reconstructed Payload.
2. **Modulation Order Comparison**: Coded BER vs SNR curves, Throughput vs BER bars, and a sortable comparison table with the **Starlink ACM Recommendation**.
3. **RF Spectrum & Link Budget**: TX/RX RRC Power Spectral Density and complete dBW/dB link budget breakdown.

### Option 2: Parameterized Script
Open `run_starlink_sim.m`, configure `inputType`, `modulation`, `distance_km`, `noise_dB`, and `ldpcCodeRate`, then run:
```matlab
run_starlink_sim
```

### Option 3: Automated Test Suite
```matlab
run('tests/verify_starlink_model.m')
```
