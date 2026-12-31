// metal.cpp
//
// Implements Apple GPU Metal code.
//     mat_x_mat_f       Matrix 4x4 multiplication
//     mat_x_mat_d
//     vecarr_x_mat_f    Matrix and vector multiplication
//     vecarr_x_mat_d

#include <iostream>

#define NS_PRIVATE_IMPLEMENTATION
#define CA_PRIVATE_IMPLEMENTATION
#define MTL_PRIVATE_IMPLEMENTATION
#include <Foundation/Foundation.hpp>
#include <Metal/Metal.hpp>
#include <QuartzCore/QuartzCore.hpp>

#include "matrix3d.h"
#include "matrix3d44.h"

using namespace std;
using namespace matrix3d;



//------------------------------------------------------------------------------
// Metal initialization and cleanup

MTL::Device               *mtl_device      = nullptr;
MTL::CommandQueue         *mtl_queue       = nullptr;
MTL::ComputePipelineState *pso_mat_elem    = nullptr;
MTL::ComputePipelineState *pso_vec_mat_mul = nullptr;

MTL::Buffer *dev_mat_f = nullptr,
            *dev_a_f   = nullptr,
            *dev_b_f   = nullptr,
            *dev_vec_f = nullptr,
            *dev_v_f   = nullptr;

extern "C"
void gpu_init(size_t elements) {
    // Manage underlying objective-c objects
    NS::AutoreleasePool *pool = NS::AutoreleasePool::alloc()->init();

    // Get the default GPU device
    mtl_device = MTL::CreateSystemDefaultDevice();
    if (!mtl_device) {
        cerr << "*** Metal is not supported ***" << endl;
        pool->release();
        exit(-1);
    }
    cout << "Using GPU: " << mtl_device->name()->utf8String() << endl;

    mtl_queue = mtl_device->newCommandQueue();

    NS::Error    *error   = nullptr;
    MTL::Library *library = mtl_device->newDefaultLibrary();
    if (!library) {
        cerr << "*** Failed to load default.metallib ***" << endl;
        pool->release();
        exit(-1);
    }

    NS::String    *fnMatName = NS::String::string("mat_elem",
                                                  NS::UTF8StringEncoding);
    MTL::Function *fnMat     = library->newFunction(fnMatName);
    pso_mat_elem             = mtl_device->newComputePipelineState(fnMat,
                                                                   &error);
    fnMat->release();

    NS::String    *fnVecName = NS::String::string("vec_mat",
                                                  NS::UTF8StringEncoding);
    MTL::Function *fnVec     = library->newFunction(fnVecName);
    pso_vec_mat_mul          = mtl_device->newComputePipelineState(fnVec,
                                                                   &error);
    fnVec->release();
    
    library->release();

    size_t size_mat_f = 16 * sizeof(float),
           size_vec_f =  4 * sizeof(float) * elements;

    dev_mat_f = mtl_device->newBuffer(size_mat_f, MTL::ResourceStorageModeShared);
    dev_a_f   = mtl_device->newBuffer(size_mat_f, MTL::ResourceStorageModeShared);
    dev_b_f   = mtl_device->newBuffer(size_mat_f, MTL::ResourceStorageModeShared);
    dev_vec_f = mtl_device->newBuffer(size_vec_f, MTL::ResourceStorageModeShared);
    dev_v_f   = mtl_device->newBuffer(size_vec_f, MTL::ResourceStorageModeShared);

    pool->release();
}

extern "C"
void gpu_cleanup() {
    if (dev_v_f)         { dev_v_f->release();         dev_v_f   = nullptr; }
    if (dev_vec_f)       { dev_vec_f->release();       dev_vec_f = nullptr; }
    if (dev_b_f)         { dev_b_f->release();         dev_b_f   = nullptr; }
    if (dev_a_f)         { dev_a_f->release();         dev_a_f   = nullptr; }
    if (dev_mat_f)       { dev_mat_f->release();       dev_mat_f = nullptr; }

    if (pso_vec_mat_mul) { pso_vec_mat_mul->release(); pso_vec_mat_mul = nullptr; }
    if (pso_mat_elem)    { pso_mat_elem->release();    pso_mat_elem    = nullptr; }
    if (mtl_queue)       { mtl_queue->release();       mtl_queue       = nullptr; }
    if (mtl_device)      { mtl_device->release();      mtl_device      = nullptr; }
}



//------------------------------------------------------------------------------
// Matrix multiplication

extern "C"
specialized mat_x_mat_f(float *dest, float *a, float *b) {
    NS::AutoreleasePool *pool = NS::AutoreleasePool::alloc()->init();
    size_t               size = 16 * sizeof(float);

    // Sadly the data is host-side so we need to copy it to device-side
    std::memcpy(dev_a_f->contents(), a, size);
    std::memcpy(dev_b_f->contents(), b, size);

    MTL::CommandBuffer* cmdBuf = mtl_queue->commandBuffer();
    MTL::ComputeCommandEncoder* encoder = cmdBuf->computeCommandEncoder();

    // Setup parameters
    encoder->setComputePipelineState(pso_mat_elem);
    encoder->setBuffer(dev_mat_f, 0, 0);
    encoder->setBuffer(dev_a_f,   0, 1);
    encoder->setBuffer(dev_b_f,   0, 2);

    // Start the threads
    MTL::Size gridSize(16, 1, 1);
    MTL::Size threadgroupSize(16, 1, 1);
    encoder->dispatchThreads(gridSize, threadgroupSize);
    encoder->endEncoding();

    // Wait for the threads to complete
    cmdBuf->commit();
    cmdBuf->waitUntilCompleted();

    // Sadly the results are device-side so we need to copy it to host-side
    if (cmdBuf->status() == MTL::CommandBufferStatusCompleted) {
        std::memcpy(dest, dev_mat_f->contents(), size);
    }

    pool->release();
    return metal;
}

extern "C"
specialized mat_x_mat_d(double *dest, double *a, double *b) {
    memset(dest, 0, 16 * sizeof(double));
    return zero;
}



//------------------------------------------------------------------------------
// Matrix and vector multiplication

extern "C"
specialized vecarr_x_mat_f(float *dest, float *v, float *m, size_t n) {
    NS::AutoreleasePool *pool     = NS::AutoreleasePool::alloc()->init();
    size_t               mat_size = 16 * sizeof(float),
                         vec_size =  4 * sizeof(float) * n;
    uint32_t             count    = static_cast<uint32_t>(n);

    // Sadly the data is host-side so we need to copy it to device-side
    std::memcpy(dev_a_f->contents(), m, mat_size);
    std::memcpy(dev_v_f->contents(), v, vec_size);

    MTL::CommandBuffer* cmdBuf = mtl_queue->commandBuffer();
    MTL::ComputeCommandEncoder* encoder = cmdBuf->computeCommandEncoder();

    // Setup parameters
    encoder->setComputePipelineState(pso_vec_mat_mul);
    encoder->setBuffer(dev_vec_f, 0, 0);
    encoder->setBuffer(dev_v_f,   0, 1);
    encoder->setBuffer(dev_a_f,   0, 2);
    encoder->setBytes(&count, sizeof(uint32_t), 3);

    // Start the threads
    // Cclamped to hardware max threadgroup size if n > 1024)
    NS::UInteger maxThreads = pso_vec_mat_mul->maxTotalThreadsPerThreadgroup();
    NS::UInteger tgSize     = (n < maxThreads) ? n : maxThreads;
    MTL::Size gridSize(n, 1, 1);
    MTL::Size threadgroupSize(tgSize, 1, 1);

    encoder->dispatchThreads(gridSize, threadgroupSize);
    encoder->endEncoding();

    // Wait for the threads to complete
    cmdBuf->commit();
    cmdBuf->waitUntilCompleted();

    // Sadly the results are device-side so we need to copy it to host-side
    if (cmdBuf->status() == MTL::CommandBufferStatusCompleted) {
        std::memcpy(dest, dev_vec_f->contents(), vec_size);
    }

    pool->release();
    return metal;
}

extern "C"
specialized vecarr_x_mat_d(double *dest, double *v, double *m, size_t n) {
    memset(dest, 0, 16 * sizeof(double));
    return zero;
}
