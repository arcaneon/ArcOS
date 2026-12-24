# hipcc links the HIP runtime itself for login shells when the arcos-rocm systemd-sysext is
# active; desktop sessions get it from the sysext's /usr/lib/environment.d/90-arcos-rocm.conf.
if [ -x /usr/bin/hipcc ]; then
    : "${HIPCC_LINK_FLAGS_APPEND:=-lamdhip64}"
    export HIPCC_LINK_FLAGS_APPEND
fi
