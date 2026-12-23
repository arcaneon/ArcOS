# Expose NVIDIA's CUDA toolkit (provided by the arcos-cuda systemd-sysext) when active.
if [ -d /usr/lib/cuda/bin ]; then
    export CUDA_HOME=/usr/lib/cuda
    export CUDACXX=/usr/lib/cuda/bin/nvcc
    case ":${PATH}:" in
    *:/usr/lib/cuda/bin:*) ;;
    *) export PATH="/usr/lib/cuda/bin:${PATH}" ;;
    esac
fi
