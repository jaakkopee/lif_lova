#include "LayerManager.h"
#include "VideoDecoder.h"
#include <algorithm>
#include <cassert>
#include <cstdlib>
#include <iostream>
#include <utility>

namespace {
bool mediaTraceEnabled() {
    const char* value = std::getenv("LIF_MEDIA_TRACE");
    return value && std::string(value) == "1";
}
}

LayerManager::LayerManager() {
    for (auto& buf : pixels_)
        buf.resize(WORK_W * WORK_H * 4, 0);
    for (int li = 0; li < NUM_LAYERS; li += 2)
        pixelDirty_[li] = true;
}

LayerManager::~LayerManager() = default;

bool LayerManager::loadMedia(int layerIdx, const std::string& path, int sceneIndex) {
    assert(isSrcLayer(layerIdx));
    int slot = srcSlot(layerIdx);

    auto decoder = std::make_unique<VideoDecoder>();
    if (!decoder->open(path, WORK_W, WORK_H)) {
        std::cerr << "[LayerManager] Failed to open: " << path << "\n";
        if (mediaTraceEnabled()) {
            std::cerr << "[MediaTrace] first-frame scene=" << sceneIndex
                      << " sourceSlot=" << slot << " layer=" << layerIdx
                      << " path=\"" << path << "\" decoderResult=0"
                      << " frameUpdated=0 bufferBytes=0\n";
        }
        return false;
    }

    std::vector<uint8_t> decodedPixels;
    bool frameUpdated = false;
    const bool firstFrameOk = decoder->nextFrame(decodedPixels, frameUpdated);
    if (mediaTraceEnabled()) {
        std::cerr << "[MediaTrace] first-frame scene=" << sceneIndex
                  << " sourceSlot=" << slot << " layer=" << layerIdx
                  << " path=\"" << path << "\" decoderResult=" << firstFrameOk
                  << " frameUpdated=" << frameUpdated
                  << " bufferBytes=" << decodedPixels.size() << "\n";
    }
    if (!firstFrameOk || !frameUpdated ||
        decodedPixels.size() != static_cast<std::size_t>(WORK_W) * WORK_H * 4) {
        std::cerr << "[LayerManager] No valid first frame: " << path << "\n";
        return false;
    }

    states_[layerIdx].mediaPath = path;
    decoders_[slot] = std::move(decoder);
    pixels_[layerIdx] = std::move(decodedPixels);
    pixelDirty_[layerIdx] = true;
    return true;
}

void LayerManager::clearMedia(int layerIdx) {
    assert(isSrcLayer(layerIdx));
    const int slot = srcSlot(layerIdx);
    decoders_[slot].reset();
    states_[layerIdx].mediaPath.clear();
    std::fill(pixels_[layerIdx].begin(), pixels_[layerIdx].end(), 0);
    pixelDirty_[layerIdx] = true;
}

void LayerManager::update(float deltaTime) {
    for (int li = 0; li < NUM_LAYERS; li += 2) {  // even = source layers
        int slot = srcSlot(li);
        if (decoders_[slot] && decoders_[slot]->isOpen()) {
            bool frameUpdated = false;
            decoders_[slot]->nextFrame(pixels_[li], frameUpdated, deltaTime);
            pixelDirty_[li] = pixelDirty_[li] || frameUpdated;
        }
    }
}

const uint8_t* LayerManager::pixelBuffer(int layerIdx) const {
    if (pixels_[layerIdx].empty()) return nullptr;
    return pixels_[layerIdx].data();
}

bool LayerManager::consumePixelBufferUpdate(int layerIdx) {
    const bool dirty = pixelDirty_[layerIdx];
    pixelDirty_[layerIdx] = false;
    return dirty;
}
