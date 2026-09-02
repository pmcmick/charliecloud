# Tests related to bind-mounting.

load ../common

bind1_dir=$BATS_TMPDIR/bind1
bind2_dir=$BATS_TMPDIR/bind2


setup () {
    mkdir -p "$bind1_dir"
    echo bind1_dir.file1 > "${bind1_dir}/file1"
    mkdir -p "$bind2_dir"
    echo bind2_dir.file2 > "${bind2_dir}/file2"
}


@test 'optional default bind mounts silently skipped' {
    scope standard

    [[ ! -e "${ch_timg}/var/opt/cray/alps/spool" ]]
    [[ ! -e "${ch_timg}/var/opt/cray/hugetlbfs" ]]

    ch-run "$ch_timg" -- mount | ( ! grep -F /var/opt/cray/alps/spool )
    ch-run "$ch_timg" -- mount | ( ! grep -F /var/opt/cray/hugetlbfs )
}


@test 'ch-run --bind directories' {
    scope quick
    demand-overlayfs

    # one bind, default destination
    ch-run -b /mnt "$ch_timg" -- ls -lh /mnt
    # one bind, explicit destination
    ch-run -b "${bind1_dir}:/mnt/9" "$ch_timg" -- cat /mnt/9/file1

    # one bind, create destination, one level
    ch-run -W -b "${bind1_dir}:/bind3" "$ch_timg" -- cat /bind3/file1
    # one bind, create destination, two levels
    ch-run -W -b "${bind1_dir}:/bind4/a" "$ch_timg" -- cat /bind4/a/file1

    # two binds, default destination
    ch-run -b /mnt -b /var "$ch_timg" -- ls -lh /mnt /var
    # two binds, explicit destinations
    ch-run -b "${bind1_dir}:/mnt/8" -b "${bind2_dir}:/mnt/9" "$ch_timg" \
           -- cat /mnt/8/file1 /mnt/9/file2
    # two gs, default/explicit
    ch-run -b /var -b "${bind2_dir}:/mnt/9" "$ch_timg" \
           -- ls -lh /var /mnt/9/file2
    # two binds, explicit/default
    ch-run -b "${bind1_dir}:/mnt/8" -b /var "$ch_timg" \
           -- ls -lh /mnt/8/file1 /var

    # bind one source at two destinations
    ch-run -b "${bind1_dir}:/mnt/8" -b "${bind1_dir}:/mnt/9" "$ch_timg" \
           -- diff -u /mnt/8/file1 /mnt/9/file1
    # bind two sources at one destination
    ch-run -b "${bind1_dir}:/mnt/9" -b "${bind2_dir}:/mnt/9" "$ch_timg" \
           -- sh -c '[ ! -e /mnt/9/file1 ] && cat /mnt/9/file2'
}


@test 'ch-run --bind files' {
    scope standard
    demand-overlayfs

    # A challenge here is that some files must exist at the same path on both
    # host and guest. FHS 3.0 wasn’t much help. I ended up listing /etc in
    # each of our test images and picking one that appeared in all three and
    # was familiar (“$ cat /tmp/etcdump* | sort | uniq -c | egrep '^\s+3'”).

    echo '*** one bind, default destination'
    ch-run -b /etc/hostname "$ch_timg" -- cat /etc/hostname
    echo '*** one bind, explicit destination'
    ch-run -b "${bind1_dir}/file1:/mnt/file2" "$ch_timg" -- cat /mnt/file2

    echo '*** one bind, create destination, one level'
    ch-run -W -b "${bind1_dir}/file1:/file1" "$ch_timg" -- cat /file1
    echo '*** one bind, create destination, two levels'
    ch-run -W -b "${bind1_dir}/file1:/a/file1" "$ch_timg" -- cat /a/file1

    echo '*** two binds, default destination'
    ch-run -b /etc/hostname -b /etc/inputrc "$ch_timg" -- \
           cat /etc/hostname /etc/inputrc
    echo '*** two binds, explicit destinations'
    ch-run -b "${bind1_dir}/file1:/mnt/file1" \
           -b "${bind2_dir}/file2:/mnt/file2" "$ch_timg" \
           -- cat /mnt/file1 /mnt/file2
    echo '*** two binds, default/explicit'
    ch-run -b /etc/hostname -b "${bind2_dir}/file2:/mnt/file2" "$ch_timg" \
           -- cat /etc/hostname /mnt/file2
    echo '*** two binds, explicit/default'
    ch-run -b "${bind1_dir}/file1:/mnt/file1" -b /etc/hostname "$ch_timg" \
           -- cat /mnt/file1 /etc/hostname

    echo '*** bind one source at two destinations'
    ch-run -b "${bind1_dir}/file1:/mnt/file1" \
           -b "${bind1_dir}/file1:/mnt/file2" "$ch_timg" \
           -- diff -u /mnt/file1 /mnt/file2
    echo '*** bind two sources at one destination'
    ch-run -b "${bind1_dir}/file1:/mnt/file1" \
           -b "${bind2_dir}/file2:/mnt/file1" "$ch_timg" \
           -- cat /mnt/file1
}


@test 'ch-run --bind with tmpfs overmount' {
    scope standard
    [[ -n $CH_TEST_SUDO ]] || skip 'sudo required'
    demand-overlayfs

    img=$BATS_TMPDIR/bind-overmount
    src=$BATS_TMPDIR/bind-overmount-src

    rm-img () {
        # Remove existing fixture, avoiding “sudo rm -Rf” b/c it’s too scary.
        sudo rm -f "$img"/foo/file-in-foo
        sudo rmdir "$img"/foo/directory-in-foo || true
        sudo rmdir "$img"/foo || true
        sudo rm -f "$img"/home/file-in-home
        sudo rmdir "$img"/home/directory-in-home || true
        sudo rmdir "$img"/home || true
        rm -Rf --one-file-system "$img"
    }

    rm-img
    # shellcheck disable=SC2154
    ch-convert "$ch_tardir"/chtest.* "$img"
    ls -l "$img"
    mkdir "$img"/foo
    touch "$img"/foo/file-in-foo
    mkdir "$img"/foo/directory-in-foo
    sudo chown root:root "$img"/foo "$img"/home
    sudo chmod 755 "$img"/foo "$img"/home
    ls -ld "$img"/foo "$img"/home
    ls -l "$img"/foo "$img"/home

    mkdir -p "$src"
    touch "$src"/file-in-src
    mkdir -p "$src"/directory-in-src
    ls -ld "$src"
    ls -l "$src"

    # --bind
    echo \
    run ch-run -W -b "$src":/foo/bar "$img" -- ls -lahR /foo
    echo "$output"
    [[ $status -eq 0 ]]

    # --bind create mount point (destination does not exist)
    echo \
    run ch-run -W -b "${src}:/bigfoot" "$img" -- ls -lahR "/bigfoot"
    echo "$output"
    [[ $status -eq 0 ]]

    # --home
    run ch-run --home "$img" -- ls -lAh /home
    echo "$output"
    [[ $status -eq 0 ]]
    [[ $(echo "$output" | wc -l) -eq 5 ]]  # 4 files plus “total” line
    [[ $output = *.orig* ]]
    [[ $output = *directory-in-home* ]]
    [[ $output = *file-in-home* ]]
    [[ $output = *"$USER"* ]]

    rm-img
}


@test 'ch-run --bind errors' {
    scope quick
    [[ $CH_TEST_PACK_FMT == squash-mount ]] || skip 'squash-mount format only'
    demand-overlayfs

    # no argument to --bind
    run ch-run "$ch_timg" -b
    echo "$output"
    [[ $status -eq 64 ]]
    [[ $output = *'option requires an argument'* ]]

    # empty argument to --bind
    run ch-run -b '' "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *'--bind: no source provided'* ]]

    # source not provided
    run ch-run -b :/mnt/9 "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *'--bind: no source provided'* ]]

    # destination not provided
    run ch-run -b "${bind1_dir}:" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *'--bind: no destination provided'* ]]

    # destination is /
    run ch-run -b "${bind1_dir}:/" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"--bind: destination can't be /"* ]]

    # destination is relative
    run ch-run -b "${bind1_dir}:foo" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"--bind: destination must be absolute"* ]]

    # destination climbs out of image, exists
    run ch-run -b "${bind1_dir}:/.." "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't bind: "*"/${USER}.ch not subdirectory of "*"/${USER}.ch/mnt"* ]]

    # destination climbs out of image, does not exist
    run ch-run -b "${bind1_dir}:/../doesnotexist/a" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't mkdir: "*"/${USER}.ch/doesnotexist not subdirectory of "*"/${USER}.ch/mnt"* ]]
    [[ ! -e ${ch_imgdir}/doesnotexist ]]

    # source does not exist
    run ch-run -b "/doesnotexist" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't bind: source not found: /doesnotexist"* ]]

    # destination does not exist and image is read-only (directory)
    run ch-run -b "${bind1_dir}:/doesnotexist" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't mkdir: "*"/${USER}.ch/mnt/doesnotexist: Read-only file system"* ]]

    # destination does not exist and image is read-only (file) (#2125)
    run ch-run -b "${bind1_dir}/file1:/doesnotexist" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't bind: can't create destination file: "*"/${USER}.ch/mnt/doesnotexist: Read-only file system"* ]]

    # neither source nor destination exist
    run ch-run -b /doesnotexist-out:/doesnotexist-in "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't bind: source not found: /doesnotexist-out"* ]]

    # correct bind followed by source does not exist
    run ch-run -b "${bind1_dir}:/mnt/0" -b /doesnotexist "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't bind: source not found: /doesnotexist"* ]]

    # correct bind followed by destination does not exist
    run ch-run -b "${bind1_dir}:/mnt/0" -b "${bind2_dir}:/doesnotexist" \
               "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't mkdir: "*"/${USER}.ch/mnt/doesnotexist: Read-only file system"* ]]

    # destination is broken symlink
    run ch-run -b "${bind1_dir}:/mnt/link-b0rken-abs" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't mkdir: symlink not relative: "*"/${USER}.ch/mnt/mnt/link-b0rken-abs"* ]]

    # destination is absolute symlink outside image
    run ch-run -b "${bind1_dir}:/mnt/link-bad-abs" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't bind: "*" not subdirectory of"* ]]

    # destination relative symlink outside image
    run ch-run -b "${bind1_dir}:/mnt/link-bad-rel" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't bind: "*" not subdirectory of"* ]]

    # mkdir(2) under existing bind-mount, default, first level
    run ch-run -b "${bind1_dir}:/proc/doesnotexist" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't mkdir: "*"/${USER}.ch/mnt/proc/doesnotexist under existing bind-mount "*"/${USER}.ch/mnt/proc "* ]]

    # mkdir(2) under existing bind-mount, user-supplied, first level
    run ch-run -b "${bind1_dir}:/mnt/0" \
               -b "${bind2_dir}:/mnt/0/foo" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't mkdir: "*"/${USER}.ch/mnt/mnt/0/foo under existing bind-mount "*"/${USER}.ch/mnt/mnt/0 "* ]]

    # mkdir(2) under existing bind-mount, default, 2nd level
    run ch-run -b "${bind1_dir}:/proc/sys/doesnotexist" "$ch_timg" -- /bin/true
    echo "$output"
    [[ $status -eq $CH_ERR_MISC ]]
    [[ $output = *"can't mkdir: "*"/${USER}.ch/mnt/proc/sys/doesnotexist under existing bind-mount "*"/${USER}.ch/mnt/proc "* ]]
}