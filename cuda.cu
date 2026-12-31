// cuda.cu
//
// Implements NVidia GPU CUDA code.
//     mat_x_mat_f       Matrix 4x4 multiplication
//     mat_x_mat_d
//     vecarr_x_mat_f    Matrix and vector multiplication
//     vecarr_x_mat_d

#include <stdio.h>

#include <cuda_runtime.h>

#include "matrix3d.h"
#include "matrix3d44.h"

using namespace matrix3d;



//------------------------------------------------------------------------------
// Device side code

// 4x4 matrix element calculation
template <typename T>
__global__ void mat_elem(T *dest, const T *a, const T *b) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;

    if (idx < 16) {
        int r = idx & 0x0c,
            c = idx % 4;

        dest[idx] =   a[r]     * b[c] 
                    + a[r + 1] * b[c + 4]
                    + a[r + 2] * b[c + 8]
                    + a[r + 3] * b[c + 12];
    }
}

// Vector matrix multiplication
template <typename T>
__global__ void vec_mat_mul(T *dest, const T *v, const T *m, const size_t n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;

    if (idx < n) {
        int i = idx * 4;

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
}



//------------------------------------------------------------------------------
// Host side code
//------------------------------------------------------------------------------



//------------------------------------------------------------------------------
// Allocate and free device side memory

float  *dev_mat_f = nullptr,
       *dev_a_f   = nullptr,
       *dev_b_f   = nullptr,
       *dev_vec_f = nullptr,
       *dev_v_f   = nullptr;
double *dev_mat_d = nullptr,
       *dev_a_d   = nullptr,
       *dev_b_d   = nullptr,
       *dev_vec_d = nullptr,
       *dev_v_d   = nullptr;

extern "C"
void cuda_malloc(size_t elements) {
    size_t size_mat_f = 16 * sizeof(float),
           size_mat_d = 16 * sizeof(double),
           size_vec_f =  4 * sizeof(float)  * elements,
           size_vec_d =  4 * sizeof(double) * elements;

    cudaMalloc(&dev_mat_f, size_mat_f);
    cudaMalloc(&dev_a_f,   size_mat_f);
    cudaMalloc(&dev_b_f,   size_mat_f);
    cudaMalloc(&dev_vec_f, size_vec_f);
    cudaMalloc(&dev_v_f,   size_vec_f);
    cudaMalloc(&dev_mat_d, size_mat_d);
    cudaMalloc(&dev_a_d,   size_mat_d);
    cudaMalloc(&dev_b_d,   size_mat_d);
    cudaMalloc(&dev_vec_d, size_vec_d);
    cudaMalloc(&dev_v_d,   size_vec_d);
}

extern "C"
void cuda_free() {
    cudaFree(dev_mat_f);
    cudaFree(dev_a_f);
    cudaFree(dev_b_f);
    cudaFree(dev_vec_f);
    cudaFree(dev_v_f);
    cudaFree(dev_mat_d);
    cudaFree(dev_a_d);
    cudaFree(dev_b_d);
    cudaFree(dev_vec_d);
    cudaFree(dev_v_d);

    dev_mat_f = nullptr;
    dev_a_f   = nullptr;
    dev_b_f   = nullptr;
    dev_vec_f = nullptr;
    dev_v_f   = nullptr;
    dev_mat_d = nullptr;
    dev_a_d   = nullptr;
    dev_b_d   = nullptr;
    dev_vec_d = nullptr;
    dev_v_d   = nullptr;
}



//------------------------------------------------------------------------------
// Matrix multiplication

extern "C"
specialized mat_x_mat_f(float *dest, float *a, float *b) {
    size_t size = 16 * sizeof(float);

    cudaMemcpy(dev_a_f, a, size, cudaMemcpyHostToDevice);
    cudaMemcpy(dev_b_f, b, size, cudaMemcpyHostToDevice);

    mat_elem<<<1, 16>>>(dev_mat_f, dev_a_f, dev_b_f);
    cudaError_t err = cudaDeviceSynchronize();

    if (err == cudaSuccess) {
        cudaMemcpy(dest, dev_mat_f, size, cudaMemcpyDeviceToHost);
    }

    return cuda;
}

extern "C"
specialized mat_x_mat_d(double *dest, double *a, double *b) {
    size_t size = 16 * sizeof(double);

    cudaMemcpy(dev_a_d, a, size, cudaMemcpyHostToDevice);
    cudaMemcpy(dev_b_d, b, size, cudaMemcpyHostToDevice);

    mat_elem<<<1, 16>>>(dev_mat_d, dev_a_d, dev_b_d);
    cudaError_t err = cudaDeviceSynchronize();

    if (err == cudaSuccess) {
        cudaMemcpy(dest, dev_mat_d, size, cudaMemcpyDeviceToHost);
    }

    return cuda;
}



//------------------------------------------------------------------------------
// Matrix and vector multiplication

extern "C"
specialized vecarr_x_mat_f(float *dest, float *v, float *m, size_t n) {
    size_t mat_size = 16 * sizeof(float),
           vec_size =  4 * sizeof(float) * n;

    cudaMemcpy(dev_a_f, m, mat_size, cudaMemcpyHostToDevice);
    cudaMemcpy(dev_v_f, v, vec_size, cudaMemcpyHostToDevice);

    vec_mat_mul<<<1, n>>>(dev_vec_f, dev_v_f, dev_a_f, n);
    cudaError_t err = cudaDeviceSynchronize();

    if (err == cudaSuccess) {
        cudaMemcpy(dest, dev_vec_f, vec_size, cudaMemcpyDeviceToHost);
    }

    return cuda;
}

extern "C"
specialized vecarr_x_mat_d(double *dest, double *v, double *m, size_t n) {
    size_t mat_size = 16 * sizeof(double),
           vec_size =  4 * sizeof(double) * n;

    cudaMemcpy(dev_a_d, m, mat_size, cudaMemcpyHostToDevice);
    cudaMemcpy(dev_v_d, v, vec_size, cudaMemcpyHostToDevice);

    vec_mat_mul<<<1, n>>>(dev_vec_d, dev_v_d, dev_a_d, n);
    cudaError_t err = cudaDeviceSynchronize();

    if (err == cudaSuccess) {
        cudaMemcpy(dest, dev_vec_d, vec_size, cudaMemcpyDeviceToHost);
    }

    return cuda;
}

