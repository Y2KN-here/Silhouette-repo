#include "../src/AudioEngine/SILRingBuffer.h"
#include <assert.h>
#include <stdio.h>
#include <math.h>

int main(void) {
    SILRingBuffer rb;
    assert(SILRingBufferInit(&rb, 16) == true);
    assert(SILRingBufferAvailableRead(&rb) == 0);
    assert(SILRingBufferAvailableWrite(&rb) == 16);

    float inL[10], inR[10], outL[16], outR[16];
    for (int i = 0; i < 10; i++) {
        inL[i] = (float)(i + 1);
        inR[i] = (float)(-(i + 1));
    }

    assert(SILRingBufferWrite(&rb, inL, inR, 10) == 10);
    assert(SILRingBufferAvailableRead(&rb) == 10);
    assert(SILRingBufferAvailableWrite(&rb) == 6);

    // Read 6 frames so readIndex advances and forces wrap-around on next write
    assert(SILRingBufferRead(&rb, outL, outR, 6) == 6);
    for (int i = 0; i < 6; i++) {
        assert(fabsf(outL[i] - (float)(i + 1)) < 1e-6f);
        assert(fabsf(outR[i] + (float)(i + 1)) < 1e-6f);
    }

    // Write 10 more frames wrapping across capacity=16
    assert(SILRingBufferWrite(&rb, inL, inR, 10) == 10);
    assert(SILRingBufferAvailableRead(&rb) == 14);
    assert(SILRingBufferRead(&rb, outL, outR, 14) == 14);

    // First 4 are 7..10, next 10 are 1..10
    for (int i = 0; i < 4; i++) {
        assert(fabsf(outL[i] - (float)(i + 7)) < 1e-6f);
    }
    for (int i = 0; i < 10; i++) {
        assert(fabsf(outL[4 + i] - (float)(i + 1)) < 1e-6f);
        assert(fabsf(outR[4 + i] + (float)(i + 1)) < 1e-6f);
    }

    SILRingBufferReset(&rb);
    assert(SILRingBufferAvailableRead(&rb) == 0);
    SILRingBufferFree(&rb);

    printf("ALL SILRingBuffer host tests passed.\n");
    return 0;
}
