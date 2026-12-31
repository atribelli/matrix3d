# matrix3d.mak

optcpp = /std:c++17 /O2 /EHsc
optc   = /std:c17 /O2 /EHsc
optavx = /arch:AVX2
optas  =

# General C / C++ code and intrinsics

all: loops.exe unroll.exe intrin.exe avx.exe cuda.exe

loops.exe: timer.h cpuinfo.h matrix3d.h matrix3d44.h cpuinfo.cpp main.cpp
	cl /Fematrix3d-loops $(optcpp) $(optavx) cpuinfo.cpp main.cpp

unroll.exe: timer.h cpuinfo.h matrix3d.h matrix3d44.h cpuinfo.cpp main.cpp
	cl /Fematrix3d-unroll $(optcpp) $(optavx) -DUNROLL cpuinfo.cpp main.cpp

intrin.exe: timer.h cpuinfo.h matrix3d.h matrix3d44.h cpuinfo.cpp main.cpp
	cl /Fematrix3d-intrin $(optcpp) $(optavx) -DUNROLL -DINTRIN256 cpuinfo.cpp main.cpp

avx.exe: timer.h cpuinfo.h matrix3d.h matrix3d44.h cpuinfo.cpp avx.obj main.cpp
	cl /Fematrix3d-avx $(optcpp) $(optavx) -DUNROLL -DASM256 cpuinfo.cpp avx.obj main.cpp

cuda.exe: cpuinfo.h matrix3d.h matrix3d44.h main.cpp cpuinfo.c cuda.cu
	nvcc -O3 -DCUDA -o cuda main.cpp cpuinfo.c cuda.cu

avx.obj: avx.asm
	ml64 /c /Feavx $(optas) avx.asm

# Quietly clean up

clean:
	del /q *.exe *.obj
