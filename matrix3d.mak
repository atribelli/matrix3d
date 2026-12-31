# matrix3d.mak

optcpp = /std:c++17 /O2 /EHsc
optc   = /std:c17 /O2 /EHsc
optavx = /arch:AVX2
optas  =

# General C / C++ code and intrinsics

all: loops.exe unroll.exe intrin.exe avx.exe cuda.exe

loops.exe: timer.h cpuinfo.h matrix3d.h matrix3d44.h cpuinfo.c main.cpp
	cl /Feloops $(optcpp) $(optavx) cpuinfo.c main.cpp

unroll.exe: timer.h cpuinfo.h matrix3d.h matrix3d44.h cpuinfo.c main.cpp
	cl /Feunroll $(optcpp) $(optavx) -DUNROLL cpuinfo.c main.cpp

intrin.exe: timer.h cpuinfo.h matrix3d.h matrix3d44.h cpuinfo.c main.cpp
	cl /Feintrin $(optcpp) $(optavx) -DUNROLL -DINTRIN256 cpuinfo.c main.cpp

avx.exe: timer.h cpuinfo.h matrix3d.h matrix3d44.h cpuinfo.c avx.obj main.cpp
	cl /Feavx $(optcpp) $(optavx) -DUNROLL -DASM256 cpuinfo.c avx.obj main.cpp

cuda.exe: cpuinfo.h matrix3d.h matrix3d44.h main.cpp cpuinfo.c cuda.cu
	nvcc -O3 -DCUDA -o cuda main.cpp cpuinfo.c cuda.cu

avx.obj: avx.asm
	ml64 /c /Feavx $(optas) avx.asm

# Quietly clean up

clean:
	del /q *.exe *.obj
