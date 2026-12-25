#include "LayerManager.h"
#include "VideoDecoder.h"
#include <cassert>
#include <iostream>

LayerManager::LayerManager() {
    for (auto& buf : pixels_)
        buf.resize(WORK_W * WORK_H * 4, 0);
    for (int li = 0; li < NUM_LAYERS; li += 2)
        pixelDirty_[li] = true;
}

LayerManager::~LayerManager() = default;

bool LayerManager::loadMedia(int layerIdx, const std::string& path) {
    assert(isSrcLayer(layerIdx));
    states_[layerIdx].mediaPath = path;
    int slot = srcSlot(layerIdx);

    decoders_[slot] = std::make_unique<VideoDecoder>();
    if (!decoders_[slot]->open(path, WORK_W, WORK_H)) {
        std::cerr << "[LayerManager] Failed to open: " << path << "\n";
        decoders_[slot].reset();
        return false;
    }
    // Decode first frame immediately so display shows something right away
    bool frameUpdated = false;
    decoders_[slot]->nextFrame(pixels_[layerIdx], frameUpdated);
    pixelDirty_[layerIdx] = pixelDirty_[layerIdx] || frameUpdated;
    return true;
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
