load ../common
tag='ch-image --force'

setup () {
    [[ $CH_TEST_BUILDER = ch-image ]] || skip 'ch-image only'
    export CH_IMAGE_CACHE=disabled
}

@test "${tag}: no matching distro" {
    scope standard

    # with --force
    run ch-image -v build --force=fakeroot -t tmpimg -f - . <<'EOF'
FROM hello-world:latest
EOF
    echo "$output"
    [[ $status -eq 1 ]]
    [[ $output = *'--force=fakeroot not available (no suitable config found)'* ]]
}

@test "${tag}: misc errors" {
    scope standard

    run ch-image build --force=fakeroot --force-cmd=foo,bar .
    echo "$output"
    [[ $status -eq 1 ]]
    [[ $output = *'are incompatible'* ]]
}

@test "${tag}: multiple RUN" {
    scope standard

    # 1. List form of RUN.
    # 2. apt-get not at beginning.
    run ch-image -v build --force -t tmpimg -f - . <<'EOF'
FROM debian:trixie
RUN true
RUN true && apt-get update
RUN ["apt-get", "install", "-y", "hello"]
EOF
    echo "$output"
    [[ $status -eq 0 ]]
    [[ $(echo "$output" | grep -Fc 'RUN: new command:') -eq 2 ]]
    [[ $output = *'--force=seccomp: modified 2 RUN instructions'* ]]
    [[ $output = *'grown in 4 instructions: tmpimg'* ]]
}

@test "${tag}: dpkg(8)" {
    # Typically folks will use apt-get(8), but bare dpkg(8) also happens.
    scope standard
    [[ $(uname -m) = x86_64 ]] || skip 'amd64 only'

    # NOTE: This produces a broken system because we ignore openssh-client’s
    # dependencies, but it’s good enough to test --force. We use a snapshot
    # URL so it remains stable with the embedded version number.
    ch-image -v build --force -t tmpimg -f - . <<'EOF'
FROM debian:trixie
RUN apt-get update && apt install -y adduser wget
RUN wget -nv https://snapshot.debian.org/archive/debian/20260923T143810Z/pool/main/o/openssh/openssh-client_10.0p1-7%2Bdeb13u4_amd64.deb
RUN dpkg --install --force-depends *.deb
EOF
}

@test "${tag}: rpm(8)" {
    # Typically folks will use yum(8) or dnf(8), but bare rpm(8) also happens.
    scope standard
    [[ $(uname -m) = x86_64 ]] || skip 'amd64 only'

    ch-image -v build --force -t tmpimg -f - . <<'EOF'
FROM almalinux:8
RUN curl -sSOL https://vault.almalinux.org/8.6/BaseOS/x86_64/os/Packages/openssh-8.0p1-13.el8.x86_64.rpm
RUN rpm --install *.rpm
EOF
}

@test "${tag}: list form" {
    scope standard

    ch-image -v build --force -t tmpimg -f - . <<'EOF'
FROM debian:trixie
RUN ["apt-get", "update"]
RUN ["apt-get", "install", "-y", "openssh-client"]
EOF
}
