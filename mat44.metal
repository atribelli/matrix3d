// mat44.metal
//
// Implements an Apple Metal compute kernel

#include <metal_stdlib>

using namespace metal;

// 4x4 matrix element calculation
kernel void mat_elem(device       float *dest [[buffer(0)]],
                     device const float *a    [[buffer(1)]],
                     device const float *b    [[buffer(2)]],
                     uint         index       [[thread_position_in_grid]]) {
    uint r = index & 0xc,
         c = index % 4;

    dest[index] =   a[r]     * b[c]
                  + a[r + 1] * b[c + 4]
                  + a[r + 2] * b[c + 8]
                  + a[r + 3] * b[c + 12];
}

// Vector matrix multiplication
kernel void vec_mat(device       float  *dest [[buffer(0)]],
                    device const float  *v    [[buffer(1)]],
                    device const float  *m    [[buffer(2)]],
                    uint         index        [[thread_position_in_grid]]) {
    uint i = index * 4;

    dest[i]     =   v[i]     * m[0]
                  + v[i + 1] * m[4]
                  + v[i + 2] * m[8]
                  + v[i + 3] * m[12];
    dest[i + 1] =   v[i]     * m[1]
                  + v[i + 1] * m[5]
                  + v[i + 2] * m[9]
                  + v[i + 3] * m[13];
    dest[i + 2] =   v[i]     * m[2]
                  + v[i + 1] * m[6]
                  + v[i + 2] * m[10]
                  + v[i + 3] * m[14];
    dest[i + 3] =   v[i]     * m[3]
                  + v[i + 1] * m[7]
                  + v[i + 2] * m[11]
                  + v[i + 3] * m[15];
}
