#include "AudioAnalyzer.h"
#import  <AVFoundation/AVFoundation.h>
#include <Accelerate/Accelerate.h>
#include <cmath>
#include <algorithm>
#include <cstring>
#include <iostream>
#include <chrono>

// ── helpers ───────────────────────────────────────────────────────────────────

// Band frequency edges (Hz), 9 values → 8 intervals
static constexpr float kBandEdges[AudioAnalyzer::NUM_BANDS + 1] = {
    20.f, 60.f, 250.f, 500.f, 2000.f, 4000.f, 6000.f, 12000.f, 20000.f
};

static int freqToBin(float hz, float sampleRate) {
    return static_cast<int>(std::ceil(hz / (sampleRate / AudioAnalyzer::FFT_SIZE)));
}

// ── AudioAnalyzer ─────────────────────────────────────────────────────────────

AudioAnalyzer::AudioAnalyzer() {
    ring_.resize(FFT_SIZE * 4, 0.0f);
    fftReal_.resize(FFT_SIZE, 0.0f);
    fftImag_.resize(FFT_SIZE, 0.0f);
    magnitude_.resize(FFT_SIZE / 2, 0.0f);
    window_.resize(FFT_SIZE);

    // Hann window
    vDSP_hann_window(window_.data(), FFT_SIZE, vDSP_HANN_NORM);

    // vDSP FFT setup (log2(2048) = 11)
    fftSetup_ = vDSP_create_fftsetup(11, FFT_RADIX2);
}

AudioAnalyzer::~AudioAnalyzer() {
    stop();
    if (fftSetup_) vDSP_destroy_fftsetup(static_cast<FFTSetup>(fftSetup_));
}

// ── Core Audio AUHAL setup ────────────────────────────────────────────────────

bool AudioAnalyzer::start() {
    if (running_) return true;

    AVAudioEngine*    engine    = [[AVAudioEngine alloc] init];
    AVAudioInputNode* inputNode = engine.inputNode;
    AVAudioFormat*    fmt       = [inputNode outputFormatForBus:0];

    sampleRate_ = static_cast<float>(fmt.sampleRate);

    // Store engine – manual retain so it survives beyond ARC scope
    auUnit_ = (__bridge_retained void*)engine;

    // ── Tap: mix down to mono for FFT analysis ───────────────────────────────
    AudioAnalyzer* selfPtr = this;
    [inputNode installTapOnBus:0
                    bufferSize:FFT_SIZE
                        format:fmt
                         block:^(AVAudioPCMBuffer* buf, AVAudioTime* when) {
        if (!buf.floatChannelData || buf.frameLength == 0) return;
        UInt32 nChannels = buf.format.channelCount;
        if (nChannels == 0) return;

        const uint64_t write = selfPtr->queueWrite_.load(std::memory_order_relaxed);
        const uint64_t read = selfPtr->queueRead_.load(std::memory_order_acquire);
        if (write - read < AudioAnalyzer::kQueueCapacity) {
            AudioBlock& block = selfPtr->pendingBlocks_[write % AudioAnalyzer::kQueueCapacity];
            const UInt32 count = std::min(buf.frameLength,
                                          static_cast<UInt32>(AudioAnalyzer::FFT_SIZE));
            const UInt32 offset = buf.frameLength - count;
            const float invChannels = 1.0f / static_cast<float>(nChannels);
            for (UInt32 f = 0; f < count; ++f) {
                float mono = 0.0f;
                for (UInt32 c = 0; c < nChannels; ++c)
                    mono += buf.floatChannelData[c][offset + f];
                block.samples[f] = mono * invChannels;
            }
            block.count = count;
            selfPtr->queueWrite_.store(write + 1, std::memory_order_release);
        }

    }];

    processorRunning_.store(true, std::memory_order_release);
    processorThread_ = std::thread(&AudioAnalyzer::processQueuedBlocks, this);

    NSError* err = nil;
    if (![engine startAndReturnError:&err]) {
        std::cerr << "[Audio] AVAudioEngine start failed: "
                  << (err ? err.localizedDescription.UTF8String : "unknown") << "\n";
        stop();
        return false;
    }

    running_ = true;
    std::cout << "[Audio] Capture + analysis started ("
              << static_cast<int>(sampleRate_) << " Hz, "
              << fmt.channelCount << "ch)\n";
    return true;
}

void AudioAnalyzer::stop() {
    running_ = false;

    AVAudioEngine* engine = (__bridge AVAudioEngine*)auUnit_;
    if (engine) {
        [engine.inputNode removeTapOnBus:0];
        [engine stop];
    }

    processorRunning_.store(false, std::memory_order_release);
    if (processorThread_.joinable())
        processorThread_.join();

    if (auUnit_) {
        AVAudioEngine* retainedEngine = (__bridge_transfer AVAudioEngine*)auUnit_;
        auUnit_ = nullptr;
        (void)retainedEngine;
    }
}

// ── DSP (called from the analysis worker) ────────────────────────────────────

void AudioAnalyzer::processBlock(const float* samples, int count) {
    for (int i = 0; i < count; ++i) {
        ring_[ringWrite_] = samples[i];
        ringWrite_ = (ringWrite_ + 1) % static_cast<int>(ring_.size());
    }

    samplesSinceFFT_ += count;
    if (samplesSinceFFT_ < 512) return;
    samplesSinceFFT_ %= 512;

    // Grab the most recent FFT_SIZE samples from ring
    std::array<float, FFT_SIZE> block;
    int start = (ringWrite_ - FFT_SIZE + static_cast<int>(ring_.size()))
                % static_cast<int>(ring_.size());
    for (int i = 0; i < FFT_SIZE; ++i)
        block[i] = ring_[(start + i) % static_cast<int>(ring_.size())];
    computeFFT(block.data());
}

void AudioAnalyzer::processQueuedBlocks() {
    while (processorRunning_.load(std::memory_order_acquire) ||
           queueRead_.load(std::memory_order_relaxed) !=
               queueWrite_.load(std::memory_order_acquire)) {
        const uint64_t read = queueRead_.load(std::memory_order_relaxed);
        if (read == queueWrite_.load(std::memory_order_acquire)) {
            std::this_thread::sleep_for(std::chrono::milliseconds(1));
            continue;
        }

        const AudioBlock& block = pendingBlocks_[read % kQueueCapacity];
        processBlock(block.samples.data(), static_cast<int>(block.count));
        queueRead_.store(read + 1, std::memory_order_release);
    }
}

void AudioAnalyzer::computeFFT(const float* samples) {
    // Apply Hann window
    std::array<float, FFT_SIZE> windowed;
    vDSP_vmul(samples, 1, window_.data(), 1, windowed.data(), 1, FFT_SIZE);

    // Deinterleave to split-complex
    DSPSplitComplex spc{ fftReal_.data(), fftImag_.data() };
    vDSP_ctoz(reinterpret_cast<const DSPComplex*>(windowed.data()), 2, &spc, 1, FFT_SIZE / 2);

    vDSP_fft_zrip(static_cast<FFTSetup>(fftSetup_), &spc, 1, 11, kFFTDirection_Forward);

    // Compute magnitudes
    vDSP_zvmags(&spc, 1, magnitude_.data(), 1, FFT_SIZE / 2);
    magnitude_[0] = 0.0f;

    // Normalise magnitudes
    float scale = 1.0f / static_cast<float>(FFT_SIZE);
    vDSP_vsmul(magnitude_.data(), 1, &scale, magnitude_.data(), 1, FFT_SIZE / 2);

    // RMS
    float rms = 0.0f;
    vDSP_rmsqv(samples, 1, &rms, FFT_SIZE);
    rms_.store(std::min(rms * 4.0f, 1.0f), std::memory_order_relaxed);

    // Peak with slow decay
    float newPeak = std::max(rms_.load(), peak_.load() * 0.995f);
    peak_.store(newPeak, std::memory_order_relaxed);

    // Compute 8 band averages
    std::array<float, NUM_BANDS> newBands{};
    const float sm = smoothing;
    {
        std::lock_guard<std::mutex> lock(outMutex_);
        for (int b = 0; b < NUM_BANDS; ++b) {
            int lo = std::max(freqToBin(kBandEdges[b], sampleRate_), 1);
            int hi = std::min(freqToBin(kBandEdges[b + 1], sampleRate_), FFT_SIZE / 2);
            if (lo >= hi) hi = lo + 1;
            newBands[b] = bandMagnitude(lo, hi);
        }
        for (int b = 0; b < NUM_BANDS; ++b)
            bands_[b] = bands_[b] * sm + newBands[b] * (1.0f - sm);
    }
}

float AudioAnalyzer::bandMagnitude(int binLo, int binHi) const {
    float sum = 0.0f;
    for (int i = binLo; i < binHi && i < static_cast<int>(magnitude_.size()); ++i)
        sum += magnitude_[i];
    float avg = sum / static_cast<float>(std::max(binHi - binLo, 1));
    // Convert to dB-ish log scale and clamp 0-1
    float db = 10.0f * std::log10(avg + 1e-9f);
    return std::clamp((db + 60.0f) / 60.0f, 0.0f, 1.0f);
}

std::array<float, AudioAnalyzer::NUM_BANDS> AudioAnalyzer::bands() const {
    std::lock_guard<std::mutex> lock(outMutex_);
    return bands_;
}
