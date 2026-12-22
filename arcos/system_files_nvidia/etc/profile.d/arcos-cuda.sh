# Expose NVIDIA's official CUDA toolkit (relocated to /usr/lib/cuda for bootc) on PATH and to CMake.
export CUDA_HOME=/usr/lib/cuda
export CUDACXX=/usr/lib/cuda/bin/nvcc
case ":${PATH}:" in
*:/usr/lib/cuda/bin:*) ;;
*) export PATH="/usr/lib/cuda/bin:${PATH}" ;;
esac
