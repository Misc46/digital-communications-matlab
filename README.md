# Digital Communications — MATLAB

MATLAB simulations of fundamental digital communication systems, including signal sampling, quantization, line coding, digital modulation, AWGN channels, BER analysis, and end-to-end text/audio transmission.

This project was developed for the **Introduction to Telecommunications** course at the **School of Electrical and Computer Engineering, National Technical University of Athens (NTUA)** during the 2021–22 academic year.

> **Collaborative coursework:** this repository is a portfolio fork of the original team repository, [emsquared2/Telecommunications-NTUA](https://github.com/emsquared2/Telecommunications-NTUA).

## Project Overview

The coursework follows a basic digital-communications pipeline from source signals to noisy-channel transmission and reconstruction.

### Part 1 — Sampling and spectral analysis
- Sampling of triangular and sinusoidal signals at different sampling frequencies
- Comparison of sampling rates
- Fourier-domain analysis using the FFT

### Part 2 — Quantization and line coding
- Uniform mid-riser quantization
- Gray-code representation
- Quantization-error statistics
- Quantization SNR
- Polar RZ line coding

### Part 3 — Digital modulation and AWGN
- BPSK
- QPSK
- 8-PSK
- B-PAM
- Constellation diagrams
- Additive white Gaussian noise (AWGN)
- Theoretical and empirical bit-error-rate (BER) analysis using Monte Carlo simulation

### Part 4 — Text transmission
A text file is converted to a bit stream, quantized, modulated using QPSK, transmitted through an AWGN channel, demodulated, and reconstructed.

The experiments compare reconstruction at **5 dB** and **15 dB**, demonstrating the effect of channel noise on the recovered text.

### Part 5 — Audio transmission
A 44.1 kHz audio signal is quantized and transmitted using QPSK through an AWGN channel. The reconstructed audio is compared at **4 dB** and **14 dB**.

## Team and Attribution

This project was developed collaboratively by:

- [Ioannis Litsos (@johnskop7)](https://github.com/johnskop7)
- [Emmanouil Emmanouilidis (@emsquared2)](https://github.com/emsquared2)

The course required a **single shared source-code submission** but a **separate technical report for each student**, because several experiment parameters depended on each student's assigned values.

The original combined MATLAB submission is preserved as [telecom_final.m](telecom_final.m). Inside that file, the two implementations are explicitly separated by author.

For easier portfolio review and execution, Ioannis Litsos's section has also been extracted into:

[src/ioannis_litsos_implementation.m](src/ioannis_litsos_implementation.m)

This extraction preserves the original numerical methods and experiment logic while only adjusting repository-relative input/output paths.

## Reports

- **Ioannis Litsos:** [Docs/ioannis-litsos-report.pdf](Docs/ioannis-litsos-report.pdf)
- **Emmanouil Emmanouilidis:** [Docs/telecom - report.pdf](Docs/telecom%20-%20report.pdf)
- **Original course assignment:** [Docs/Intro_Telco_Lab_2022.pdf](Docs/Intro_Telco_Lab_2022.pdf)

The two reports correspond to the two individual student submissions and therefore contain parameter-specific results and discussion.

## Ioannis Litsos — Implementation Highlights

The portfolio-friendly script includes my parameter-specific implementation of all five project sections:

- sampling and FFT analysis
- uniform quantization and Gray coding
- Polar RZ line coding
- BPSK, QPSK, 8-PSK, and B-PAM modulation
- AWGN simulation
- theoretical and empirical BER evaluation
- QPSK text transmission and reconstruction
- QPSK audio transmission and reconstruction

My reconstructed outputs are stored separately under [Output/Ioannis/](Output/Ioannis/).

## Repository Structure

~~~text
digital-communications-matlab/
├── README.md
├── telecom_final.m
├── src/
│   └── ioannis_litsos_implementation.m
├── Docs/
│   ├── Intro_Telco_Lab_2022.pdf
│   ├── ioannis-litsos-report.pdf
│   └── telecom - report.pdf
├── Input/
│   ├── rice_odd.txt
│   └── soundfile1_lab2.wav
└── Output/
    ├── ... original collaborator outputs ...
    └── Ioannis/
        ├── demod_text_5db.txt
        ├── demod_text_15db.txt
        ├── demod_sound_4dB.wav
        └── demod_sound_14dB.wav
~~~

## Running My Implementation

### Requirements

- MATLAB
- Communications Toolbox
- Signal Processing Toolbox

From the repository root, run:

~~~matlab
run('src/ioannis_litsos_implementation.m')
~~~

The script reads the provided source files from Input/ and writes Ioannis's reconstructed text/audio outputs to Output/Ioannis/.

## Notes

This repository intentionally preserves the relationship to the original collaborative project. The portfolio-specific additions are documentation, privacy cleanup, Ioannis's individual report and outputs, and an extracted runnable copy of Ioannis's implementation.

## Authors

**Ioannis Litsos** — Electrical and Computer Engineering, NTUA  
**Emmanouil Emmanouilidis** — Electrical and Computer Engineering, NTUA
