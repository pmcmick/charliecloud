# ch-test-scope: standard
FROM almalinux:9

RUN dnf install -y --setopt=install_weak_deps=false openssh-clients \
 && dnf clean all

COPY . hello
