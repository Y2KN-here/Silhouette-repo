#ifndef SIL_RING_BUFFER_H
#define SIL_RING_BUFFER_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

// Lock-free Single-Producer Single-Consumer ring buffer for non-interleaved stereo Float32 PCM.
typedef struct {
    float *left;
    float *right;
    uint32_t capacity; // Power of 2
    uint32_t mask;
    volatile uint32_t writeIndex;
    volatile uint32_t readIndex;
} SILRingBuffer;

bool SILRingBufferInit(SILRingBuffer *rb, uint32_t capacityPowerOfTwo);
void SILRingBufferFree(SILRingBuffer *rb);
void SILRingBufferReset(SILRingBuffer *rb);

uint32_t SILRingBufferAvailableRead(const SILRingBuffer *rb);
uint32_t SILRingBufferAvailableWrite(const SILRingBuffer *rb);

uint32_t SILRingBufferWrite(SILRingBuffer *rb, const float *leftIn, const float *rightIn, uint32_t frames);
uint32_t SILRingBufferRead(SILRingBuffer *rb, float *leftOut, float *rightOut, uint32_t frames);

#ifdef __cplusplus
}
#endif

#endif
