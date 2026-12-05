#!/usr/bin/env bats

# Standalone shell-helper regressions: no daemon, image store or ch-test setup.
setup () {
    ch_bin=$(cd "$BATS_TEST_DIRNAME/../../bin" && pwd)
    ch_lib=$ch_bin/../lib
    mkdir "$BATS_TEST_TMPDIR/bin"
    export probe_log=$BATS_TEST_TMPDIR/probes
    export probe_help=Docker probe_info=0
    cat > "$BATS_TEST_TMPDIR/bin/docker" <<'STUB'
#!/bin/sh
printf '<%s>' "$@" >> "$probe_log"
printf '\n' >> "$probe_log"
case "$1" in
    --help) printf '%s\n' "$probe_help" ;;
    info) exit "$probe_info" ;;
esac
STUB
    cat > "$BATS_TEST_TMPDIR/bin/sudo" <<'STUB'
#!/bin/sh
printf '<sudo>' >> "$probe_log"
printf '<%s>' "$@" >> "$probe_log"
printf '\n' >> "$probe_log"
STUB
    chmod +x "$BATS_TEST_TMPDIR/bin/"*
    export PATH=$BATS_TEST_TMPDIR/bin:$PATH
}

@test 'base: loading helpers does not probe Docker' {
    run /bin/sh -c '. "$1"' "$ch_bin/fixture" "$ch_lib/base.sh"
    [[ $status -eq 0 ]]
    [[ ! -e $probe_log ]]
}

@test 'ch-convert: local round-trip and help do not probe Docker' {
    run "$ch_bin/ch-convert" --help
    [[ $status -eq 0 ]]
    run "$ch_bin/ch-convert" --version
    [[ $status -eq 0 ]]
    mkdir -p "$BATS_TEST_TMPDIR/input/bin"
    printf 'saved result\n' > "$BATS_TEST_TMPDIR/input/result"
    run "$ch_bin/ch-convert" -i dir -o tar "$BATS_TEST_TMPDIR/input" "$BATS_TEST_TMPDIR/image.tar.gz"
    echo "$output"
    [[ $status -eq 0 ]]
    run "$ch_bin/ch-convert" -i tar -o dir "$BATS_TEST_TMPDIR/image.tar.gz" "$BATS_TEST_TMPDIR/output"
    echo "$output"
    [[ $status -eq 0 ]]
    cmp "$BATS_TEST_TMPDIR/input/result" "$BATS_TEST_TMPDIR/output/result"
    [[ ! -e $probe_log ]]
}

@test 'base: explicit Docker calls detect once and forward arguments' {
    run /bin/sh -c '. "$1"; docker_ image ls; docker_ image inspect "two words"' "$ch_bin/fixture" "$ch_lib/base.sh"
    [[ $status -eq 0 ]]
    [[ $(cat "$probe_log") = $'<--help>\n<info>\n<image><ls>\n<image><inspect><two words>' ]]
}

@test 'base: explicit Docker retains sudo fallback' {
    export probe_info=1
    run /bin/sh -c '. "$1"; docker_ image ls; docker_ image inspect test' "$ch_bin/fixture" "$ch_lib/base.sh"
    [[ $status -eq 0 ]]
    [[ $(cat "$probe_log") = $'<--help>\n<info>\n<sudo><docker><image><ls>\n<sudo><docker><image><inspect><test>' ]]
}

@test 'base: Podman Docker wrapper is rejected without querying info' {
    export probe_help=Podman
    run /bin/sh -c '. "$1"; docker_ image ls' "$ch_bin/fixture" "$ch_lib/base.sh"
    [[ $status -eq 1 ]]
    [[ $output = *'docker not found'* ]]
    [[ $(cat "$probe_log") = "<--help>" ]]
}

@test 'base: absent Docker fails only on an explicit call' {
    mkdir "$BATS_TEST_TMPDIR/minimal"
    ln -s "$(command -v dirname)" "$BATS_TEST_TMPDIR/minimal/dirname"
    run env PATH="$BATS_TEST_TMPDIR/minimal" /bin/sh -c '. "$1"; echo loaded; docker_ image ls' "$ch_bin/fixture" "$ch_lib/base.sh"
    [[ $status -eq 1 ]]
    [[ $output = *loaded* ]]
    [[ $output = *'docker not found'* ]]
    [[ ! -e $probe_log ]]
}
