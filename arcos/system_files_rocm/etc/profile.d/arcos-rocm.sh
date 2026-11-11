# hipcc links the HIP runtime itself, for login shells such as SSH sessions; desktop sessions get
# it from /usr/lib/environment.d/90-arcos-rocm.conf, which explains why. A value set already wins.
: "${HIPCC_LINK_FLAGS_APPEND:=-lamdhip64}"
export HIPCC_LINK_FLAGS_APPEND
