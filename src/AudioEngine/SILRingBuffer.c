#include "SILRingBuffer.h"
#include <stdlib.h>
#include <string.h>
#ifdef __APPLE__
#include <libkern/OSAtomic.h>
#define SIL_MEM_BARRIER() OSMemoryBarrier()
#else
#define SIL_MEM_BARRIER() __sync_synchronize()
#endif

bool SILRingBufferInit(SILRingBuffer *rb, uint32_t capacityPowerOfTwo) {
    if (!rb || capacityPowerOfTwo == 0 || (capacityPowerOfTwo & (capacityPowerOfTwo - 1)) != 0) {
        return false;
    }
    memset(rb, 0, sizeof(*rb));
    rb->left = (float *)calloc(capacityPowerOfTwo, sizeof(float));
    rb->right = (float *)calloc(capacityPowerOfTwo, sizeof(float));
    if (!rb->left || !rb->right) {
        SILRingBufferFree(rb);
        return false;
    }
    rb->capacity = capacityPowerOfTwo;
    rb->mask = capacityPowerOfTwo - 1;
    rb->writeIndex = 0;
    rb->readIndex = 0;
    return true;
}

void SILRingBufferFree(SILRingBuffer *rb) {
    if (!rb) return;
    free(rb->left);
    free(rb->right);
    rb->left = NULL;
    rb->right = NULL;
    rb->capacity = 0;
    rb->mask = 0;
}

void SILRingBufferReset(SILRingBuffer *rb) {
    if (!rb) return;
    rb->readIndex = 0;
    rb->writeIndex = 0;
    SIL_MEM_BARRIER();
}

uint32_t SILRingBufferAvailableRead(const SILRingBuffer *rb) {
    uint32_t w = rb->writeIndex;
    uint32_t r = rb->readIndex;
    SIL_MEM_BARRIER();
    return w - r;
}

uint32_t SILRingBufferAvailableWrite(const SILRingBuffer *rb) {
    return rb->capacity - SILRingBufferAvailableRead(rb);
}

uint32_t SILRingBufferWrite(SILRingBuffer *rb, const float *leftIn, const float *rightIn, uint32_t frames) {
    uint32_t avail = SILRingBufferAvailableWrite(rb);
    if (frames > avail) frames = avail;
    if (frames == 0) return 0;

    uint32_t w = rb->writeIndex & rb->mask;
    uint32_t firstPart = rb->capacity - w;
    if (firstPart > frames) firstPart = frames;
    uint32_t secondPart = frames - firstPart;

    memcpy(rb->left + w, leftIn, firstPart * sizeof(float));
    memcpy(rb->right + w, rightIn, firstPart * sizeof(float));
    if (secondPart > 0) {
        memcpy(rb->left, leftIn + firstPart, secondPart * sizeof(float));
        memcpy(rb->right, rightIn + firstPart, secondPart * sizeof(float));
    }

    SIL_MEM_BARRIER();
    rb->writeIndex += frames;
    return frames;
}

uint32_t SILRingBufferRead(SILRingBuffer *rb, float *leftOut, float *rightOut, uint32_t frames) {
    uint32_t avail = SILRingBufferAvailableRead(rb);
    if (frames > avail) frames = avail;
    if (frames == 0) return 0;

    uint32_t r = rb->readIndex & rb->mask;
    uint32_t firstPart = rb->capacity - r;
    if (firstPart > frames) firstPart = frames;
    uint32_t secondPart = frames - firstPart;

    memcpy(leftOut, rb->left + r, firstPart * sizeof(float));
    memcpy(rightOut, rb->right + r, firstPart * sizeof(float));
    if (secondPart > 0) {
        memcpy(leftOut + firstPart, rb->left, secondPart * sizeof(float));
        memcpy(rightOut + firstPart, rb->right, secondPart * sizeof(float));
    }

    SIL_MEM_BARRIER();
    rb->readIndex += frames;
    return frames;
}
