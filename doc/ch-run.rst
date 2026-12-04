:code:`ch-run`
++++++++++++++

.. only:: not man

   Run a command in a Charliecloud container.


Synopsis
========

::

  $ ch-run [OPTION...] IMAGE -- [COMMAND ARG1 ARG2 ...]


Description
===========

Run :code:`COMMAND` in a fully unprivileged Charliecloud container using the
image specified by :code:`IMAGE`. :code:`ch-run` does not use any setuid or
setcap helpers, even when mounting SquashFS images with FUSE.

Arguments:

:code:`IMAGE`
  Container image to use. This can be in several formats; see section “Image
  format” below.

:code:`COMMAND` / :code:`ARGn`
  Program to run inside the container, with its zero or more arguments. If
  :code:`COMMAND` is omitted or “:code:`-`” (i.e., a single hyphen), the user
  command and initial arguments are computed as specified by
  :code:`ENTRYPOINT` and/or :code:`CMD` during image build, just like Docker.
  See below, as this procedure can be confusing.

Like many UNIX programs, :code:`--` (double hyphen) signals the end of
options; everything after that is an argument. This allows arguments to begin
with :code:`-` (hyphen), which is particularly important here because
:code:`COMMAND` often has its own options and we don’t want :code:`ch-run`
trying to interpret them. We recommend always using the notation as a
reliability habit, even for user commands that don’t specifically need it.

Options:

  :code:`-b`, :code:`--bind=SRC[:DST]`
    Bind-mount :code:`SRC` at guest :code:`DST`. The default destination if
    not specified is to use the same path as the host; i.e., the default is
    :code:`--bind=SRC:SRC`. Can be repeated.

    With a read-only image (the default), :code:`DST` must exist. However, if
    :code:`--write` or :code:`--write-fake` are given, :code:`DST` will be
    created as an empty directory (possibly with the tmpfs overmount trick
    described in :ref:`faq_mkdir-ro`). In this case, :code:`DST` must be
    entirely within the image itself, i.e., :code:`DST` cannot enter a
    previous bind mount. For example, :code:`--bind /foo:/tmp/foo` will fail
    because :code:`/tmp` is shared with the host via bind-mount (unless
    :code:`$TMPDIR` is set to something else or :code:`--private-tmp` is
    given).

    Most images have ten directories :code:`/mnt/[0-9]` already available as
    mount points.

    Symlinks in :code:`DST` are followed, and absolute links can have
    surprising behavior. Bind-mounting happens after namespace setup but
    before pivoting into the container image, so absolute links use the host
    root. For example, suppose the image has a symlink :code:`/foo -> /mnt`.
    Then, :code:`--bind=/bar:/foo` will bind-mount on the *host’s*
    :code:`/mnt`, which is inaccessible on the host because namespaces are
    already set up and *also* inaccessible in the container because of the
    subsequent pivot into the image. Currently, this problem is only detected
    when :code:`DST` needs to be created: :code:`ch-run` will refuse to follow
    absolute symlinks in this case, to avoid directory creation surprises.

  :code:`-c`, :code:`--cd=DIR`
    Initial working directory in container.

  :code:`-d`, :code:`--cdi[=KIND]`
    Inject CDI resources. If :code:`KIND` ends with :code:`.json`, it is
    interpreted as a path to a JSON resource file, and all resources in that
    file are injected. Any other non-empty :code:`KIND` is a CDI resource
    kind, e.g. :code:`--cdi=nvidia.com/gpu`; resource files in the CDI search
    path (see :code:`--cdi-dirs` below) are searched. (The device name no-op
    wildcard :code:`all` can be included, e.g.
    :code:`--cdi=nvidia.com/gpu=all`, for compatibility.) If :code:`KIND` is
    omitted, inject all known CDI resources. Implies :code:`--write-fake` so
    the container image can be written.

  :code:`--cdi-dirs=PATHS`
    Colon-separated list of directories to search for CDI JSON resource
    specification files. Default: :code:`CH_RUN_CDI_DIRS` if set, otherwise
    :code:`/etc/cdi:/var/run/cdi`.

  :code:`--color[=WHEN]`
    Color logging output by log level when :code:`WHEN`:

       * By default, or if :code:`WHEN` is :code:`auto`, :code:`tty`,
         :code:`if-tty`: use color if standard error is a TTY; otherwise,
         don’t use color.

       * If :code:`WHEN` is :code:`yes`, :code:`always`, or :code:`force`; or
         if :code:`--color` is specified without an argument: always use
         color.

       * If :code:`WHEN` is :code:`no`, :code:`never`, or :code:`none`: never
         use color.

    This uses ANSI color codes without checking any terminal databases, which
    should work on all modern terminals.

  :code:`--env-no-expand`
    Don’t expand variables when using :code:`--set-env`.

  :code:`--feature=FEAT`
    If feature :code:`FEAT` is enabled, exit successfully (zero); otherwise,
    exit unsuccessfully (non-zero). Note this just communicates the tests done
    by :code:`configure`, rather than re-testing anything. Valid values of
    :code:`FEAT` are:

       * :code:`extglob`: extended globs in :code:`--unset-env`
       * :code:`gc`: conservative garbage collection using :code:`libgc`
       * :code:`json`: features that use JSON; currently only CDI
         (:code:`--cdi` and friends)
       * :code:`seccomp`: root emulation with seccomp (:code:`--seccomp`)
       * :code:`squash`: internal SquashFUSE image mounts using
         :code:`libsquashfuse`
       * :code:`overlayfs`: unprivileged overlayfs support
         (:code:`--write-fake`)
       * :code:`tmpfs-xattrs`: :code:`user` xattrs on tmpfs

  :code:`--fuse-single`
    Use single-threaded FUSE, rather than the default multi-threaded. If the
    image is not a filesystem archive (e.g., SquashFS), this option is
    accepted but has no effect.

  :code:`-g`, :code:`--gid=GID`
    Run as group :code:`GID` within container.

  :code:`--home`
    Bind-mount your host home directory (i.e., :code:`$HOME`) at guest
    :code:`/home/$USER`, hiding any existing image content at that path.
    Implies :code:`--write-fake` so the mount point can be created if needed.

  :code:`-j`, :code:`--join`
    Use the same container (namespaces) as peer :code:`ch-run` invocations.

  :code:`--join-pid=PID`
    Join the namespaces of an existing process.

  :code:`--join-ct=N`
    Number of :code:`ch-run` peers (implies :code:`--join`; default: see
    below).

  :code:`--join-tag=TAG`
    Label for :code:`ch-run` peer group (implies :code:`--join`; default: see
    below).

  :code:`-m`, :code:`--mount=DIR`
    Use :code:`DIR` for the SquashFS mount point, which must already exist. If
    not specified, the default is :code:`/var/tmp/$USER.ch/mnt`, which will be
    created if needed.

  :code:`--drop-caps`
    Drop all capability sets, including the bounding set, immediately before
    executing the container command. Namespace and mount setup retain the
    capabilities they need. Requires libcap headers and library at build time.
    This opt-in option adds no network or filesystem isolation of its own.

  :code:`--no-passwd`
    Use the image’s :code:`/etc/passwd` and :code:`/etc/group` files. (By
    default, temporary files are created according to the UID and GID maps for
    the container and bind-mounted over the image’s files.)

  :code:`-q`, :code:`--quiet`
    Be quieter; can be repeated. Incompatible with :code:`-v`. See the
    :ref:`faq_verbosity` for details.

  :code:`-s`, :code:`--storage DIR`
    Set the storage directory. Equivalent to the same option for
    :code:`ch-image(1)`.

  :code:`--seccomp`
    Using seccomp, intercept some system calls that would fail due to lack of
    privilege, do nothing, and return fake success to the calling program.
    This is intended for use by :code:`ch-image(1)` when building images; see
    that man page for a detailed discussion.

  :code:`--set-env`, :code:`--set-env=FILE`, :code:`--set-env=VAR=VALUE`
    Set environment variables with newline-separated file
    (:code:`/ch/environment` within the image if not specified) or on the
    command line. See below for details.

  :code:`--set-env0`, :code:`--set-env0=FILE`, :code:`--set-env0=VAR=VALUE`
    Like :code:`--set-env`, but file is null-byte separated.

  :code:`-t`, :code:`--private-tmp`
    Mount a new :code:`tmpfs` is mounted at the container’s :code:`/tmp`. (By
    default, the host’s :code:`/tmp`, or :code:`$TMPDIR` if set, is
    bind-mounted there.)

  :code:`-u`, :code:`--uid=UID`
    Run as user :code:`UID` within the container.

  :code:`--unsafe`
    Enable various unsafe behavior. For internal use only. Seriously, stay
    away from this option.

  :code:`--unset-env=GLOB`
    Unset environment variables whose names match :code:`GLOB`.

  :code:`-v`, :code:`--verbose`
    Print extra chatter; can be repeated. See the :ref:`FAQ entry on verbosity
    <faq_verbosity>` for details.

  :code:`-w`, :code:`--write`
    Mount image read-write. By default, the image is mounted read-only. *This
    option should be avoided for most use cases,* because changing images
    live, as opposed to prescriptively with a Dockerfile, destroys their
    provenance. Also, SquashFS images, which is the best-practice format on
    parallel filesystems, are read-only and this option is unavailable.
    Instead, use :code:`--write-fake` for disposable small data or bind-mount
    host directories with :code:`--bind`.

  :code:`-W`, :code:`--write-fake[=SIZE]`
    Overlay a writeable tmpfs on top of the image. This makes the image
    *appear* read-write, but it actually remains read-only and unchanged. All
    data “written” to the image are discarded when the container exits.

    The size of the writeable filesystem :code:`SIZE` is any size
    specification acceptable to :code:`tmpfs`, e.g. :code:`4m` for 4MiB or
    :code:`50%` for half of physical memory. If this option is specified
    without :code:`SIZE`, the default is :code:`12%`. Note (1) this limit is a
    maximum rather than pre-allocated and (2) :code:`SIZE` larger than memory
    can be requested without error (the failure happens later if the actual
    contents become too large).

    This requires kernel support and there are some caveats. See section
    “:ref:`ch-run_overlay`” below for details.

  :code:`-?`, :code:`--help`
    Print help and exit.

  :code:`-V`, :code:`--version`
    Print version and exit.

.. note::

   Because :code:`ch-run` is fully unprivileged, it is not possible to change
   UIDs and GIDs within the container (the relevant system calls fail). As a
   corollary, setuid, setgid, and setcap executables do not change their IDs
   or capabilities.


The containerized command
=========================

TL;DR
-----

#. The containerized command is a list of one or more strings.

#. This list is the concatenation of two sublists, List A and List B, in that
   order.

#. List A is taken from :code:`ENTRYPOINT` in the image’s Dockerfile, if
   (a) that instruction is present and (b) requested on the :code:`ch-run`
   command line. Otherwise it is empty.

#. List B is taken from the :code:`ch-run` command line if possible, otherwise
   :code:`CMD` from the image’s Dockerfile if present and requested, otherwise
   empty.

#. If :code:`ENTRYPOINT` and/or :code:`CMD` are a single-string *shell form*,
   that is converted to a three-item list by prepending :code:`"/bin/sh"` and
   :code:`"-c"`.

Background
----------

UNIX processes execute a sub-program by specifying a list of strings: the
program to execute followed by its arguments, if any. (The notion of a
singular “command line” is a shell thing, not a UNIX thing.)

For example, if you run the the shell command :code:`cc -o foo foo.c`, the
shell splits that string into *words* using complicated rules (e.g., `for Bash
<https://www.gnu.org/software/bash/manual/html_node/Shell-Operation.html>`_)
into the list of four strings :code:`cc`, :code:`-o`, :code:`foo`,
:code:`foo.c`, which UNIX can then execute.

.. note::

   If you want to learn more, the relevant libc functions are the
   :code:`exec(3)` `family
   <https://man7.org/linux/man-pages/man3/exec.3.html>`_; see e.g. musl’s
   straightforward `implementation
   <https://github.com/kraj/musl/blob/1880359/src/process/execvp.c>`_. The
   `system call <https://man7.org/linux/man-pages/man2/execve.2.html>`_ is
   :code:`execve(2)`.

:code:`ch-run(1)` works the same way, except it sets up or joins a container
before executing the sub-program. This brings us to the question: *What is the
list of strings that Charliecloud executes?*

As described above, this list is specified on the command line, though perhaps
indirectly. :code:`ch-run(1)` expects zero or more arguments describing the
user command (:code:`COMMAND` and :code:`ARGn` above), after its own options
and the container image (:code:`IMAGE` above).

Default
-------

If :code:`COMMAND` is present and anything other than a single hyphen, the
command list is simply everything after Charliecloud’s arguments, split by the
shell into words. For example, the command::

   $ ch-run alpine:3.17 -- echo -e 'hello world'

will execute the containerized command [:code:`echo`, :code:`-e`, :code:`hello
world`], i.e., a list of 3 strings. (The :code:`--` tells :code:`ch-run` that
its own arguments are finished. It is not always required, but it’s a best
practice and in this case prevents :code:`ch-run` from trying to interpret
:code:`echo`’s :code:`-e` argument.)

In this case, whether and how the image specifies :code:`ENTRYPOINT` and
:code:`CMD` has no effect. This is the historical Charliecloud behavior.

Using :code:`ENTRYPOINT` and/or :code:`CMD`
-------------------------------------------

The default command of a container image is specified at build time with
Dockerfile instructions. To use these, omit :code:`COMMAND` or give it as a
single hyphen (i.e. :code:`-`)

In the Dockerfile, :code:`ENTRYPOINT` is the default command and its required
arguments, possibly mediated by :code:`SHELL` as described in the next
section, while :code:`CMD` is the default command’s default optional
arguments, used if no optional arguments are given on the command line. If
neither :code:`ENTRYPOINT` nor :code:`CMD` were in the Dockerfile, or they
were cancelled by passing the empty-list argument (e.g., :code:`ENTRYPOINT
[]`), the image has no default command and requesting it is an error.

Because the default command must be specifically requested, :code:`ch-run` has
no :code:`--entrypoint` option, unlike Docker and Podman. Otherwise,
:code:`ch-run` should be bug-compatible with Docker with respect to these
three instructions. Note that the actual behavior, described here to the best
of our ability, differs somewhat from the `Docker documentation
<https://docs.docker.com/reference/dockerfile/>`_.

Both :code:`ENTRYPOINT` and :code:`CMD` specify a list of strings, regardless
of whether the “exec” or “shell” form, which we’ll get to shortly. If one of
these instructions was never given by a Dockerfile or any of its base image,
the corresponding list is empty. If :code:`ENTRYPOINT []` or :code:`CMD []` is
specified, that cancels the effect of any previous such instruction. If there
are multiple :code:`ENTRYPOINT` instructions in the build (which may consist
of multiple Dockerfiles), the last one wins, and likewise for :code:`CMD`.

.. warning::

   Exception: Each :code:`ENTRYPOINT` cancels any previous :code:`CMD` *from
   base images* but not the current image.

The containerized command is the concatenation of the :code:`ENTRYPOINT` list
with :code:`ARGn` from the command line, if any, otherwise the :code:`CMD`
list. For example, suppose we have an image :code:`hello` built with this
Dockerfile:

.. code-block:: docker

   FROM alpine:3.17
   ENTRYPOINT [ "echo", "hello" ]
   CMD [ "world" ]

By default, both :code:`ENTRYPOINT` and :code:`CMD` are ignored::

   $ ch-run hello -- printf "trosseau whirled"
   trosseau whirled

Here, the containerized command list is entirely from the command line:
[:code:`printf`, :code:`hello whirled`] (2 items).

We can request use of both defaults with a :code:`COMMAND` of single hyphen —
or nothing at all — and no :code:`ARGn`::

   $ ch-run hello -- -
   hello world
   $ ch-run hello --
   hello world

This executes [:code:`echo`, :code:`hello`, :code:`world`], i.e.
:code:`ENTRYPOINT`’s list [:code:`echo`, :code:`hello`] followed by
:code:`CMD`’s [:code:`world`].

Finally, we can use the default command and required args from the image but
optional arguments from the command line with a :code:`COMMAND` of hyphen and
at least one :code:`ARGn`::

   $ ch-run hello -- - unfurled
   hello unfurled

This executes [:code:`echo`, :code:`hello`, :code:`unfurled`], i.e.
:code:`ENTRYPOINT`’s two-item list followed by [:code:`unfurled`] from the
command line.

.. warning::

   There is no way to override an image’s non-empty :code:`CMD` with an empty
   optional argument list.

Shell form of :code:`ENTRYPOINT` and/or :code:`CMD`
---------------------------------------------------

The :code:`ENTRYPOINT` and :code:`CMD` instructions can be given in “shell
form”, in which case the single instruction argument is combined with any
prior :code:`SHELL`, or :code:`["/bin/sh", "-c"]` by default, to create a
three-item list that is then processed as described above.

For example, the following two Dockerfiles are equivalent:

.. code-block:: docker

   FROM alpine:3.17
   ENTRYPOINT echo hello
   CMD ["world"]

.. code-block:: docker

   FROM alpine:3.17
   ENTRYPOINT ["/bin/sh", "-c", "echo hello"]
   CMD ["world"]

Use of shell-form :code:`ENTRYPOINT` or :code:`CMD` is discouraged because it
can lead to counterintuitive behavior. For example, the following two
Dockerfiles are also equivalent:

.. code-block:: docker

   FROM alpine:3.17
   ENTRYPOINT echo a 0='$0' 1='$1' 2='$2'
   SHELL ["/bin/moustache", "-c"]
   CMD echo b

.. code-block:: docker

   FROM alpine:3.17
   ENTRYPOINT ["/bin/sh", "-c", "echo 0='$0' 1='$1' 2='$2'"]
   CMD ["/bin/moustache", "-c", "echo b"]

Executing these defaults yields::

   $ ch-run hello -- -
   a 0='/bin/moustache' 1='-c' 2='echo b'

Puzzled? Us too. The executed command list is [:code:`/bin/sh`, :code:`-c`,
:code:`echo 0='\$0' 1='\$1' 2='\$2'`, :code:`/bin/moustache`, :code:`-c`,
:code:`echo b`] (6 items), computed by concatenating the :code:`ENTRYPOINT`
and :code:`CMD` lists, just as above. :code:`CMD`’s list is then *arguments to
the script* given with :code:`-c` (per `POSIX
<https://pubs.opengroup.org/onlinepubs/9799919799/utilities/sh.html>`_). This
behavior is not well-known because an in-line script rarely takes any
arguments, and unused shell script arguments are ignored.

If :code:`ARGn` is given on the command line, those will also become arguments
to the :code:`-c` script::

   $ ch-run hello -- - echo c d
   a 0='echo' 1='c' 2='d'

Docker does this too, despite incorrectly `documenting that
<https://docs.docker.com/reference/dockerfile/#shell-form-entrypoint-example>`_
shell-form :code:`ENTRYPOINT` “will ignore any :code:`CMD` or :code:`docker
run` command line arguments”::

   $ cat Dockerfile
   FROM alpine:3.17
   ENTRYPOINT echo a 0=$0 1=$1 2=$2
   SHELL ["/bin/moustache", "-c"]
   CMD echo b
   $ docker build -t hello .
   [...]
   Successfully tagged hello:latest
   $ docker run hello
   a 0=/bin/moustache 1=-c 2=echo b

:code:`ENTRYPOINT`, :code:`CMD`, and command line comprehensive interactions
----------------------------------------------------------------------------

Like other container implementations, the interaction of the user command
specified on the :code:`ch-run` command line with the :code:`ENTRYPOINT` and
:code:`CMD` Dockerfile instructions forms a large-ish three-dimensional
interaction space of 48 combinations, though there are fewer actually
different behaviors. This section provides that matrix in full so the results
of any situation can be looked up by the reader rather than inferred.

The user command from the command line has four possibilities:

  #. Absent (e.g. :code:`ch-run ... --`).

  #. One or more arguments not starting with hyphen, (:code:`ch-run ... --
     echo clnh`).

  #. A single hyphen (:code:`ch-run -- -`).

  #. A single hyphen followed by one or more additional arguments
     (:code:`ch-run ... -- - echo claa`).

:code:`ENTRYPOINT` can be:

  #. Absent from the Dockerfile and all its base images.

  #. Exec form (:code:`ENTRYPOINT ["echo", "epex"]`).

  #. Shell form (:code:`ENTRYPOINT echo epsh`).

:code:`CMD` can be likewise:

  #. Absent.

  #. Exec form (:code:`CMD ["echo", "cmex"]`).

  #. Shell form (:code:`CMD echo cmsh`).

This table lists the results of each combination, using the pseudocode of the
:code:`execve(2)` that starts the containerized user command along with the
corresponding output (after the arrow).

.. So. ReST tables are pretty limited. Column spans are supported only by grid
   tables, a syntax that’s quite difficult for large tables. Nothing supports
   row spans. The man page writer doesn’t support spans at all, and the
   warning it emits ends the build. I got sick of it an decided that for now
   at least, man can go without and I’ll drop to HTML for a table I can grok,
   if one that’s excessively verbose.

   The various HTML classes are reverse-engineered from Sphinx output for
   normal tables.

.. only:: man

   .. note::

      The table is too complex for Sphinx to render in man. We hope this can
      be fixed when the documentation moves to something else (#836). For now,
      please see the HTML documentation.

.. only:: html

   .. raw:: html

      <table class='docutils' style='width: max-content;'>
        <tr>
          <th colspan=2></th>
          <th colspan=3><code class=literal>ENTRYPOINT</code></th>
        <tr>
        <tr>
          <th>command line<br/>user command</th>
          <th><code class=literal>CMD</code></th>
          <th><em>absent</em></th>
          <th>
            exec form<br/>
            <code class=literal>ENTRYPOINT ["echo", "epex"]</code>
          </th>
          <th>
            shell form<br/>
            <code class=literal>ENTRYPOINT echo epsh</code>
          </th>
        </tr>

        <tr>
          <th rowspan=3>
            one or more arguments<br/>
            not starting with hyphen<br/>
            <code class=literal>ch-run ... -- echo clnh</code>
          </th>
          <th><em>absent</em></th>
          <td colspan=3 rowspan=3>
            <code class=literal>execve(["echo", "clnh"])</code><br/>
            ➥ <code class=literal>clnh</code><br/>
            because <code class=literal>ENTRYPOINT</code>/<code class=literal>CMD</code> not requested
          </td>
        </tr>
        <tr>
          <th>
            exec form<br/>
            <code class=literal>CMD ["echo", "cmex"]</code>
          </th>
        </tr>
        <tr>
          <th>
            shell form<br/>
            <code class=literal>CMD echo cmsh</code>
          </th>
        </tr>

        <tr>
          <th rowspan=3>
            <em>absent</em><br/>
            <code class=literal>ch-run ... --</code><br/>
            <span style='font-weight: normal;'>or</span><br/>
            single hyphen<br/>
            <code class=literal>ch-run ... -- -</code>
          </th>
          <th><em>absent</em></th>
          <td>
            error
          </td>
          <td>
            <code class=literal>execve(["echo", "epex"])</code><br/>
            ➥ <code class=literal>epex</code>
          </td>
          <td>
            <code class=literal>["/bin/sh", "-c", "echo epsh"]</code><br/>
            ➥ <code class=literal>epsh</code>
          </td>
        </tr>
        <tr>
          <th>
            exec form<br/>
            <code class=literal>CMD ["echo", "cmex"]</code>
          </th>
          <td>
            <code class=literal>execve(["echo", "cmex"])</code><br/>
            ➥ <code class=literal>cmex</code>
          </td>
          <td>
            <code class=literal>execve(["echo", "epex", "echo", "cmex"])</code><br/>
            ➥ <code class=literal>epex echo cmex</code>
          </td>
          <td>
            <code class=literal>execve(["/bin/sh", "-c", "echo epsh", "echo", "cmex"])</code><br/>
            ➥ <code class=literal>epsh</code>
            & warning
          </td>
        </tr>
        <tr>
          <th>
            shell form<br/>
            <code class=literal>CMD echo cmsh</code>
          </th>
          <td>
            <code class=literal>execve(["/bin/sh", "-c", "echo cmsh"])</code><br/>
            ➥ <code class=literal>cmsh</code>
          </td>
          <td>
            <code class=literal>execve(["echo", "epex", "/bin/sh", "-c", "echo cmsh"])</code><br/>
            ➥ <code class=literal>epex /bin/sh -c echo cmsh</code>
            & warning
          </td>
          <td>
            <code class=literal>execve(["/bin/sh", "-c", "echo epsh", "/bin/sh", "-c", "echo cmsh"])</code><br/>
            ➥ <code class=literal>epsh</code>
            & warning
          </td>
        </tr>

        <tr>
          <th rowspan=3>
            single hyphen<br/>
            then more arguments<br/>
            <code class=literal>ch-run ... -- - echo claa</code>
          </th>
          <th><em>absent</em></th>
          <td>
            error
          </td>
          <td rowspan=3>
            <code class=literal>execve(["echo", "epex", "echo", "claa"])</code><br/>
            ➥ <code class=literal>epex echo claa</code>
          </td>
          <td rowspan=3>
            <code class=literal>["/bin/sh", "-c", "echo epsh", "echo", "claa"]</code><br/>
            ➥ <code class=literal>epsh</code>
            & warning
          </td>
        </tr>
        <tr>
          <th>
            exec form<br/>
            <code class=literal>CMD ["echo", "cmex"]</code>
          </th>
          <td rowspan=2>
            <code class=literal>execve(["echo", "claa"])</code><br/>
            ➥ <code class=literal>claa</code>
          </td>
        </tr>
        <tr>
          <th>
            shell form<br/>
            <code class=literal>CMD echo cmsh</code>
          </th>
        </tr>

      </table>


Image format
============

:code:`ch-run` supports multiple image formats. All of these are are in the
end a directory that contains a Linux filesystem tree, but there are different
ways to create that directory. The format of an image is detected
automatically.

Directory
---------

Plain directory on most any filesystem. This can be accomplished by, for
example:

* :code:`ch-convert` directly from :code:`ch-image` or another builder to a
  directory.

* Charliecloud’s tarball workflow: build or pull the image, :code:`ch-convert`
  it to a tarball, transfer the tarball to the target system, then
  :code:`ch-convert` the tarball to a directory.

* Manually mount a SquashFS image, e.g. with :code:`squashfuse(1)` and then
  un-mount it after run with :code:`fusermount -u`.

* Any other workflow that produces an appropriate directory tree.

Named image in storage directory
--------------------------------

Images in the storage directory can be run by name, without export. For
example:

.. code-block:: console

  $ ch-image pull example.com:5050/foo
  $ ch-run example.com:5050/foo -- echo hello
  hello

Note that these images, while plain directories, cannot be run by path, and
:code:`--write` is not permitted. This is so Charliecloud can keep its storage
directory consistent.

SquashFS
--------

Packed and compressed image as a SquashFS archive, mounted internally by
:code:`ch-run`. This is available if :code:`ch-run` is linked with the
optional :code:`libsquashfuse_ll` shared library. :code:`ch-run` mounts the
image filesystem, services all FUSE requests, and unmounts it, all within
:code:`ch-run`. By default, we use a multi-threaded FUSE; for single-threaded
say :code:`--fuse-single`. See :code:`--mount` above to set the mount point
location.

Like other FUSE implementations, Charliecloud calls the :code:`fusermount3(1)`
utility to mount the SquashFS filesystem. However, **this executable does not
need to be installed setuid root**, and in fact :code:`ch-run` actively
suppresses its setuid bit if set (using :code:`prctl(2)`).

Prior versions of Charliecloud provided wrappers for the :code:`squashfuse`
and :code:`squashfuse_ll` SquashFS mount commands and :code:`fusermount -u`
unmount command. We removed these because we concluded they had minimal
value-add over the standard, unwrapped commands.

.. warning::

   Currently, Charliecloud unmounts the SquashFS filesystem when user command
   :code:`COMMAND`’s process exits. It does not monitor any of its child
   processes. Therefore, if the user command spawns child processes and then
   exits before them (e.g., some daemons), those children will have the image
   unmounted from underneath them. In this case, the workaround is to
   mount/unmount using external tools. We expect to remove this limitation in
   a future version.

Host
----

Providing :code:`/` as the image gives a container that looks exactly like the
host. This is useful if you want the altered view provided by a container but
do not need to provide a new image. These “images” are special in several
ways:

#. :code:`ch-run` does not pivot into the container, i.e.,
   :code:`pivot_root(2)` and its accompanying dance are skipped.

#. Environment variables :code:`$HOME`, :code:`$PATH` and :code:`$TMPDIR` are
   left unchanged.

#. Filesystems already mounted stay mounted. (This is not actually different,
   but a normal image is unlikely to have anything mounted.)

#. Default bind-mounts are skipped, because these make host directories
   available inside the container, which isn’t needed as the host filesystem
   tree is already set up.

#. :code:`--no-passwd` is implied as we can just use the host’s
   :code:`/etc/passwd` and :code:`/etc/group`.

#. Only the root filesystem is re-mounted read-only (unless :code:`--write` is
   given). That is, this image mode can’t be used to provide a read-only mode
   of the whole system.

#. Conversely, :code:`--write-fake` intercepts writes to the entire host
   filesystem tree, not just the root filesystem. :code:`--bind` will restore
   writeability for specified subtrees.


Host files and directories available in container via bind mounts
=================================================================

In addition to any directories specified by the user with :code:`--bind`,
:code:`ch-run` has standard host files and directories that are bind-mounted
in as well.

The following host files and directories are bind-mounted at the same location
in the container. These give access to the host’s devices and various kernel
facilities. (Recall that Charliecloud provides minimal isolation and
containerized processes are mostly normal unprivileged processes.) They cannot
be disabled and are required; i.e., they must exist both on host and within
the image.

  * :code:`/dev`
  * :code:`/proc`
  * :code:`/sys`

Optional; bind-mounted only if path exists on both host and within the image,
without error or warning if not.

  * :code:`/etc/hosts` and :code:`/etc/resolv.conf`. Because Charliecloud
    containers share the host network namespace, they need the same hostname
    resolution configuration.

  * :code:`/etc/machine-id`. Provides a unique ID for the OS installation;
    matching the host works for most situations. Needed to support D-Bus, some
    software licensing situations, and likely other use cases. See also `issue
    #1050 <https://github.com/hpc/charliecloud/issues/1050>`_.

  * :code:`/var/lib/hugetlbfs` at guest :code:`/var/opt/cray/hugetlbfs`, and
    :code:`/var/opt/cray/alps/spool`. These support Cray MPI.

Additional bind mounts done by default but can be disabled; see the options
above.

  * :code:`$HOME` at :code:`/home/$USER` (and image :code:`/home` is hidden).
    Makes user data and init files available.

  * :code:`/tmp` (or :code:`$TMPDIR` if set) at guest :code:`/tmp`. Provides a
    temporary directory that persists between container runs and is shared
    with non-containerized application components.

  * temporary files at :code:`/etc/passwd` and :code:`/etc/group`. Usernames
    and group names need to be customized for each container run.


Multiple processes in the same container with :code:`--join`
=============================================================

By default, different :code:`ch-run` invocations use different user and mount
namespaces (i.e., different containers). While this has no impact on sharing
most resources between invocations, there are a few important exceptions.
These include:

1. :code:`ptrace(2)`, used by debuggers and related tools. One can attach a
   debugger to processes in descendant namespaces, but not sibling namespaces.
   The practical effect of this is that (without :code:`--join`), you can’t
   run a command with :code:`ch-run` and then attach to it with a debugger
   also run with :code:`ch-run`.

2. *Cross-memory attach* (CMA) is used by cooperating processes to communicate
   by simply reading and writing one another’s memory. This is also not
   permitted between sibling namespaces. This affects various MPI
   implementations that use CMA to pass messages between ranks on the same
   node, because it’s faster than traditional shared memory.

:code:`--join` is designed to address this by placing related :code:`ch-run`
commands (the “peer group”) in the same container. This is done by one of the
peers creating the namespaces with :code:`unshare(2)` and the others joining
with :code:`setns(2)`.

To do so, we need to know the number of peers and a name for the group. These
are specified by additional arguments that can (hopefully) be left at default
values in most cases:

* :code:`--join-ct` sets the number of peers. The default is the value of the
  first of the following environment variables that is defined:
  :code:`OMPI_COMM_WORLD_LOCAL_SIZE`, :code:`SLURM_STEP_TASKS_PER_NODE`,
  :code:`SLURM_CPUS_ON_NODE`.

* :code:`--join-tag` sets the tag that names the peer group. The default is
  environment variable :code:`SLURM_STEP_ID`, if defined; otherwise, the PID
  of :code:`ch-run`’s parent. Tags can be re-used for peer groups that start
  at different times, i.e., once all peer :code:`ch-run` have replaced
  themselves with the user command, the tag can be re-used.

Caveats:

* One cannot currently add peers after the fact, for example, if one decides
  to start a debugger after the fact. (This is only required for code with
  bugs and is thus an unusual use case.)

* :code:`ch-run` instances race. The winner of this race sets up the
  namespaces, and the other peers use the winner to find the namespaces to
  join. Therefore, if the user command of the winner exits, any remaining
  peers will not be able to join the namespaces, even if they are still
  active. There is currently no general way to specify which :code:`ch-run`
  should be the winner.

* If :code:`--join-ct` is too high, the winning :code:`ch-run`’s user command
  exits before all peers join, or :code:`ch-run` itself crashes, IPC resources
  such as semaphores and shared memory segments will be leaked. These appear
  as files in :code:`/dev/shm/` and can be removed with :code:`rm(1)`.

* Many of the arguments given to the race losers, such as the image path and
  :code:`--bind`, will be ignored in favor of what was given to the winner.


.. _ch-run_overlay:

Writeable overlay with :code:`--write-fake`
===========================================

If you need the image to stay read-only but appear writeable, you may be able
to use :code:`--write-fake` to overlay a writeable tmpfs atop the image. This
requires kernel support. Specifically:

1. To use the feature at all, you need unprivileged overlayfs support. This is
   available in `upstream 5.11
   <https://kernelnewbies.org/Linux_5.11#Unprivileged_Overlayfs_mounts>`_
   (February 2021), but distributions vary considerably. If you don’t have
   this, the container will fail to start with error “operation not
   permitted”.

2. For a fully functional overlay, you need a tmpfs that supports xattrs in
   the :code:`user` namespace. This is available in `upstream 6.6
   <https://kernelnewbies.org/Linux_6.6#TMPFS>`_ (October 2023). If you don’t
   have this, most things will work fine, but some operations will fail with
   “I/O error”, for example creating a directory with the same path as a
   previously deleted directory. There will also be syslog noise about xattr
   problems.

   (overlayfs can also use xattrs in the :code:`trusted` namespace, but this
   requires :code:`CAP_SYS_ADMIN` `on the host
   <https://elixir.bootlin.com/linux/v5.11/source/kernel/capability.c#L447>`_
   and thus is not helpful for unprivileged containers.)


Using host resources with Container Device Interface (CDI)
==========================================================

:code:`ch-run` can inject host resources into a container at runtime without
altering the underlying image. We follow `Container Device Interface (CDI)
<https://github.com/cncf-tags/container-device-interface/blob/main/SPEC.md>`_,
an emerging standard for such injection.

Common use cases are shared libraries for proprietary hardware (e.g., nVidia
GPUs or Cray networking) or site-specific configuration files. The resources
must be compatible with the Linux distribution within the image, with libc
being the most common concern.

.. admonition:: TL;DR

   In many cases, you just want all available resources. If your sysadmins
   have configured your host correctly, you can just say :code:`ch-run -d` for
   that and stop reading this section.

CDI overview and vocabulary
---------------------------

A CDI *resource specification file* is a JSON file that prescribes image
modifications made during container setup, before invoking the user command.
While the intent of the standard is to make devices (i.e., hardware gadgets)
available inside containers, it is quite flexible: this spec file can list
device files, filesystem or bind mounts, environment variables, and arbitrary
hook programs. Christopher Desiniotis gave a good talk at Container Plumbing
Days 2024 introducing CDI (`slides
<https://static.sched.com/hosted_files/containerplumbingdays2024/e0/CDI_%20The%20Future%20of%20Specialized%20Hardware%20in%20Containers.pdf>`_,
`video <https://www.youtube.com/watch?v=MbWjw6AMMVs>`_).

*OCI hooks*, which are arbitrary programs run during container setup, serve a
similar purpose. In our view, CDI’s declarative approach is better, because a
resource spec file gives a clear description of what is to be done rather than
relying on a program that may be opaque and may make inappropriate assumptions
(especially for :code:`ch-run`, which is not an OCI runtime).

CDI does overload terminology in ways that we believe is confusing. Most
importantly, **what we refer to here as a “resource”, meaning a collection of
modifications (e.g., libraries to bind-mount, environment variables to set,
hooks to run, etc.), is called a “device” by CDI.** We use “resource” to avoid
confusion with device files (e.g. in :code:`/dev`) or physical hardware (see
`CDI issue #246
<https://github.com/cncf-tags/container-device-interface/issues/246>`_). Also,
CDI refers to both the CDI standard itself as well as the JSON/YAML files
describing resources as “specifications” (see `CDI issue #245
<https://github.com/cncf-tags/container-device-interface/issues/245>`_); we
reserve “specification” or “spec” for the files and use “standard” for CDI.

Here is an example resource spec file:

.. literalinclude:: cdi-nvidia.json
   :language: JSON

This specifies:

#. A single resource (CDI “device”) named :code:`foo`, of kind
   :code:`nvidia.com/gpu`, comprising:

   #. Two device files to be made available in the container,
      :code:`/dev/nvidia0` and :code:`/dev/dri/card0`.

   #. One symlink to create inside the container,
      :code:`/dev/by-path/pci-0000:07:00.0-card` → :code:`../card0`.

#. A set of container changes to be made once regardless of which resources
   are selected (this example has just one resource, but real spec files
   typically have several), comprising:

   #. One environment variable to set, :code:`NVIDIA_VISIBLE_DEVICES`.

   #. Two device files to be made available in the container,
      :code:`/dev/nvidia-modeset` and :code:`/dev/nvidiactl`.

   #. Three bind-mounts from the host into the container: a socket
      (:code:`/run/nvidia-fabricmanager/socket`), executable
      (:code:`nvidia-smi`), and shared library
      (:code:`libcuda.so.535.161.08`).

   #. One hook that updates the container’s linker cache, scanning only guest
      directory :code:`/usr/lib/x86_64-linux-gnu`.

Charliecloud’s implementation
-----------------------------

Our CDI implementation differs from others in some important ways, though we
believe Charliecloud is still compliant. These stem from fundamental
properties of Charliecloud that clash with CDI assumptions as well as design
choices. This section lists the differences that should have meaningful
implications for users.

#. Host :code:`/dev` is bind-mounted into the guest (at the same path);
   therefore, all of the host’s device files and ancillary files (e.g.,
   symlinks under :code:`/dev`) are available in a Charliecloud container
   regardless of CDI. For this reason:

   * We ignore the :code:`devices` field and everything within it, as well as
     :code:`containerEdits/deviceNodes`.

   * Resources are only selectable by kind, not individually. See below for
     details.

#. Charliecloud is fully unprivileged; therefore, only a subset of mount
   options are available. For this reason:

   * Elements of :code:`mounts` that do not include :code:`bind`, or
     :code:`rbind`, in :code:`options` are skipped.

   (:code:`rbind` is treated as a synonym for :code:`bind`; we use
   :code:`MS_BIND | MS_REC` for both)
   (we haven’t yet seen any mounts in a resource file without :code:`bind`
   or :code:`rbind`)

#. The container's ld cache is automatically updated for mounts targeting
   files that appear to be shared object libraries; thus, hooks to run
   :code:`ldconfig` are unnecessary and ignored.

#. We chose to interpret CDI resource files as *fully* prescriptive, rather
   than mostly prescriptive plus hook programs. For this reason:

   * Hooks (:code:`containerEdits/hooks`) are interpreted as statements
     implemented by Charliecloud, like the rest of the resource file, rather
     than running the actual hook program. See below for details on actual
     hooks.

   We recognize the brittleness and are monitoring the situation. However, we
   have not yet encountered any hooks that are both useful under Charliecloud
   and (in our view) merit an external program.

#. We try hard to minimize dependencies, and any YAML resource file could be
   easily converted to JSON (e.g., with `yq
   <https://mikefarah.gitbook.io/yq/usage/convert>`_). Therefore,
   :code:`ch-run` has no YAML parser. For this reason:

   * Only JSON resource files are supported.

#. Large numbers of bind-mounts with possibly-long names clutter listings
   (e.g., :code:`/proc/mounts` or :code:`findmnt(1)`) and in the extreme may
   cause functionality or performance problems. Resource specification files
   tend to declare lots of bind-mounts; e.g. the spec for one of our
   not-that-large systems declares 47 mounts, one per host file. For this
   reason:

   * Any given mount target may be a symlink into some collective mount point,
     rather than an actual mount point, to reduce the number of mounts.

   * Additional files and directories may appear in the container via these
     collective mounts. However, they are in locations that should not affect
     containerized applications, and as always filesystem permissions will be
     enforced.

#. CDI resources can set environment variables, but this only one way that
   :code:`ch-run` can (un)set variables. For this reason:

   * Environment variables are set in the order that CDI options appear on the
     command line relative to other user-specified environment options, e.g.
     :code:`--set-env` and :code:`--unset-env`. See
     :ref:`ch-run_environment-variables` below for details.

Hooks
------

Behavior summary
~~~~~~~~~~~~~~~~

Presently, CDI hooks fall into three categories for Charliecloud:

#. **Known hooks that we need**, with behavior emulated internally (i.e,
   :code:`ch-run` does what the hook needs, adapted for Charliecloud, rather
   than running the hook).

#. **Known hooks that we don’t need**; we ignore these quietly (i.e., logged
   but a level hidden by default).

#. **Unknown hooks.** We warn about these, because they need to be either moved
   into one of the first to categories or actually run. (That is, we’re still
   figuring out what’s needed for Charliecloud here.)

The next two sections document known hooks.

.. note::

   `nVidia Container Toolkit
   <https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/index.html>`_
   CDI hooks can be spelled `either
   <https://github.com/NVIDIA/nvidia-container-toolkit/issues/435>`_
   :code:`nvidia-ctk hook` (two words) or :code:`nvidia-cdi-hook` (one word,
   different acronym). We treat the two spellings the same.

Emulated hooks
~~~~~~~~~~~~~~

#. :code:`nvidia-cdi-hook update-ldcache`. This hook updates the container’s
   linker cache (i.e., :code:`/etc/ld.so.cache`), `notably using
   <https://github.com/cncf-tags/container-device-interface/issues/203#issuecomment-2117628618>`_
   the *host’s* :code:`ldconfig`. For now at least, we instead use the
   *container’s* :code:`ldconfig`, the reasoning being that (1) the
   container’s linker updating its own cache is lower-risk compatibility wise
   and (2) it seems unlikely that an image would be compatible with nVidia
   libraries and have a linker cache but no :code:`ldconfig` executable.

   If the image has no :code:`ldconfig`, :code:`ch-run` exits with an error
   and the container does not run. This indicates the assumption above is
   false, so please report this error as a bug.

Ignored hooks
~~~~~~~~~~~~~

#. :code:`nvidia-cdi-hook create-symlinks`. This creates one or more symlinks.
   In our experience, the links created already exist in the host’s
   :code:`/dev` or are created by :code:`ldconfig(8)`.

#. :code:`nvidia-cdi-hook chmod`. This changes file permissions, but in
   unprivileged Charliecloud containers, the invoking user will already have
   access to all appropriate files.

#. :code:`nvidia-cdi-hook enable-cuda-compat`. This is for `CUDA Forward
   Compatibility
   <https://docs.nvidia.com/deploy/cuda-compatibility/#forward-compatibility-support-across-major-toolkit-versions>`_,
   which lets you use a :code:`libcuda.so` and CUDA build-time libraries that
   are newer than the kernel module (:code:`nvidia.ko`). For example: (1) host
   has older CUDA kernel module 10.1, (2) container built with newer 11.0,
   (3) host has a newer :code:`libcuda.so` 11.0 from somewhere. This would let
   us run new containers on old hosts, which seemed like a deferrable use
   case.


.. _ch-run_environment-variables:

Environment variables
=====================

Unlike most other implementations, :code:`ch-run`’s baseline for the container
environment is to pass through the host environment unaltered. From this
starting point, the environment is altered in this order:

#. :code:`$HOME`, :code:`$PATH`, and :code:`$TMPDIR` are adjusted to avoid
   common breakage (see below), unless the image is :code:`/` (i.e. image type
   host).

#. :code:`$GC_MARKERS` is unset, as it can confuse the :code:`libgc` garbage
   collector.

#. User-specified changes are executed in the order they appear on the command
   line (i.e., :code:`-d`/:code:`--devices`, :code:`--device`,
   :code:`--set-env`, and :code:`--unset-env`, some of which can appear
   multiple times).

#. :code:`$CH_RUNNING` is set.

Built-in environment changes
----------------------------

Prior to user changes, i.e. these can be set otherwise with :code:`--set-env`
or other environment variable flags:

:code:`$HOME`
  :code:`ch-run` assumes that the host :code:`$HOME` is unlikely to be correct
  for the container. An incorrect :code:`$HOME` confuses a lot of software,
  notably Spack. It therefore guesses:

  * If :code:`--home` is specified, then your home directory is bind-mounted
    into the guest at :code:`/home/$USER`, and :code:`$HOME` is set to the
    same value.

  * Otherwise, set it to :code:`/root` if that directory exists in the image.

  * Otherwise, set it to :code:`/`.

:code:`$PATH`
  We append :code:`/bin` to :code:`$PATH` if it’s not already present. This is
  because newer Linux distributions replace some root-level directories, such
  as :code:`/bin`, with symlinks to their counterparts in :code:`/usr`. Some
  of these distributions (e.g., Fedora 24) have also dropped :code:`/bin` from
  the default :code:`$PATH`. This is a problem when the guest OS does *not*
  have a merged :code:`/usr` (e.g., Debian 8 “Jessie”).

  Further reading:

    * `The case for the /usr Merge <https://www.freedesktop.org/wiki/Software/systemd/TheCaseForTheUsrMerge/>`_
    * `Fedora <https://fedoraproject.org/wiki/Features/UsrMove>`_
    * `Debian <https://wiki.debian.org/UsrMerge>`_

:code:`$TMPDIR`
  Unset, because this is almost certainly a host path, and that host path is
  made available in the guest at :code:`/tmp` unless :code:`--private-tmp` is
  given.

After user changes, i.e. cannot be altered by the user with :code:`ch-run`:

:code:`$CH_RUNNING`
  Set to :code:`Weird Al Yankovic`. While a process can figure out that it’s
  in an unprivileged container and what namespaces are active without this
  hint, that can be messy, and there is no way to tell that it’s a
  *Charliecloud* container specifically. This variable makes such a test
  simple and well-defined.

Setting variables with :code:`--set-env` or :code:`--set-env0`
--------------------------------------------------------------

The purpose of these two options is to set environment variables within the
container. Values given replace any already in the environment (i.e.,
inherited from the host shell) or set by earlier uses of the options. These
flags take an optional argument with two possible forms:

1. **If the argument contains an equals sign** (:code:`=`, ASCII 61), that
   sets an environment variable directly. For example, to set :code:`FOO` to
   the string value :code:`bar`::

     $ ch-run --set-env=FOO=bar ...

   Single straight quotes around the value (:code:`'`, ASCII 39) are stripped,
   though be aware that both single and double quotes are also interpreted by
   the shell. For example, this example is similar to the prior one; the
   double quotes are removed by the shell and the single quotes are removed by
   :code:`ch-run`::

     $ ch-run --set-env="'BAZ=qux'" ...

2. **If the argument does not contain an equals sign**, it is a host path to a
   file containing zero or more variables using the same syntax as above
   (except with no prior shell processing).

   With :code:`--set-env`, this file contains a sequence of assignments
   separated by newline (:code:`\n` or ASCII 10); with :code:`--set-env0`, the
   assignments are separated by the null byte (i.e., :code:`\0` or ASCII 0).
   Empty assignments are ignored, and no comments are interpreted. (This
   syntax is designed to accept the output of :code:`printenv` and be easily
   produced by other simple mechanisms.) The file need not be seekable.

   For example::

     $ cat /tmp/env.txt
     FOO=bar
     BAZ='qux'
     $ ch-run --set-env=/tmp/env.txt ...

   For directory images only (because the file is read before containerizing),
   guest paths can be given by prepending the image path.

3. **If there is no argument**, the file :code:`/ch/environment` within the
   image is used. This file is commonly populated by :code:`ENV` instructions
   in the Dockerfile. For example, equivalently to form 2::

     $ cat Dockerfile
     [...]
     ENV FOO=bar
     ENV BAZ=qux
     [...]
     $ ch-image build -t foo .
     $ ch-convert foo /var/tmp/foo.sqfs
     $ ch-run --set-env /var/tmp/foo.sqfs -- ...

   (Note the image path is interpreted correctly, not as the :code:`--set-env`
   argument.)

   At present, there is no way to use files other than :code:`/ch/environment`
   within SquashFS images.

Environment variables are expanded for values that look like search paths,
unless :code:`--env-no-expand` is given prior to :code:`--set-env`. In this
case, the value is a sequence of zero or more possibly-empty items separated
by colon (:code:`:`, ASCII 58). If an item begins with dollar sign (:code:`$`,
ASCII 36), then the rest of the item is the name of an environment variable.
If this variable is set to a non-empty value, that value is substituted for
the item; otherwise (i.e., the variable is unset or the empty string), the
item is deleted, including a delimiter colon. The purpose of omitting empty
expansions is to avoid surprising behavior such as an empty element in
:code:`$PATH` meaning `the current directory
<https://devdocs.io/bash/bourne-shell-variables#PATH>`_.

For example, to set :code:`HOSTPATH` to the search path in the current shell
(this is expanded by :code:`ch-run`, though letting the shell do it happens to
be equivalent)::

  $ ch-run --set-env='HOSTPATH=$PATH' ...

To prepend :code:`/opt/bin` to this current search path::

  $ ch-run --set-env='PATH=/opt/bin:$PATH' ...

To prepend :code:`/opt/bin` to the search path set by the Dockerfile, as
retrieved from guest file :code:`/ch/environment` (here we really cannot let
the shell expand :code:`$PATH`)::

  $ ch-run --set-env --set-env='PATH=/opt/bin:$PATH' ...

Examples of valid assignment, assuming that environment variable :code:`BAR`
is set to :code:`bar` and :code:`UNSET` is unset or set to the empty string:

.. list-table::
   :header-rows: 1

   * - Assignment
     - Name
     - Value
   * - :code:`FOO=bar`
     - :code:`FOO`
     - :code:`bar`
   * - :code:`FOO=bar=baz`
     - :code:`FOO`
     - :code:`bar=baz`
   * - :code:`FLAGS=-march=foo -mtune=bar`
     - :code:`FLAGS`
     - :code:`-march=foo -mtune=bar`
   * - :code:`FLAGS='-march=foo -mtune=bar'`
     - :code:`FLAGS`
     - :code:`-march=foo -mtune=bar`
   * - :code:`FOO=$BAR`
     - :code:`FOO`
     - :code:`bar`
   * - :code:`FOO=$BAR:baz`
     - :code:`FOO`
     - :code:`bar:baz`
   * - :code:`FOO=`
     - :code:`FOO`
     - empty string
   * - :code:`FOO=$UNSET`
     - :code:`FOO`
     - empty string
   * - :code:`FOO=baz:$UNSET:qux`
     - :code:`FOO`
     - :code:`baz:qux` (not :code:`baz::qux`)
   * - :code:`FOO=:bar:baz::`
     - :code:`FOO`
     - :code:`:bar:baz::`
   * - :code:`FOO=''`
     - :code:`FOO`
     - empty string
   * - :code:`FOO=''''`
     - :code:`FOO`
     - :code:`''` (two single quotes)

Example invalid assignments:

.. list-table::
   :header-rows: 1

   * - Assignment
     - Problem
   * - :code:`FOO bar`
     - no equals separator
   * - :code:`=bar`
     - name cannot be empty

Example valid assignments that are probably not what you want:

.. Note: Plain leading space screws up ReST parser. We use ZERO WIDTH SPACE
   U+200B, then plain space. This will copy and paste incorrectly, but that
   seems unlikely.

.. list-table::
   :header-rows: 1

   * - Assignment
     - Name
     - Value
     - Problem
   * - :code:`FOO="bar"`
     - :code:`FOO`
     - :code:`"bar"`
     - double quotes aren’t stripped
   * - :code:`FOO=bar # baz`
     - :code:`FOO`
     - :code:`bar # baz`
     - comments not supported
   * - :code:`FOO=bar\tbaz`
     - :code:`FOO`
     - :code:`bar\tbaz`
     - backslashes are not special
   * - :code:`​ FOO=bar`
     - :code:`​ FOO`
     - :code:`bar`
     - leading space in key
   * - :code:`FOO= bar`
     - :code:`FOO`
     - :code:`​ bar`
     - leading space in value
   * - :code:`$FOO=bar`
     - :code:`$FOO`
     - :code:`bar`
     - variables not expanded in key
   * - :code:`FOO=$BAR baz:qux`
     - :code:`FOO`
     - :code:`qux`
     - variable :code:`BAR baz` not set

Removing variables with :code:`--unset-env`
-------------------------------------------

The purpose of :code:`--unset-env=GLOB` is to remove unwanted environment
variables. The argument :code:`GLOB` is a glob pattern (`dialect
<http://man7.org/linux/man-pages/man3/fnmatch.3.html>`_ :code:`fnmatch(3)`
with the :code:`FNM_EXTMATCH` flag where supported); all variables with
matching names are removed from the environment.

.. warning::

   Because the shell also interprets glob patterns, if any wildcard characters
   are in :code:`GLOB`, it is important to put it in single quotes to avoid
   surprises.

:code:`GLOB` must be a non-empty string.

Example 1: Remove the single environment variable :code:`FOO`::

  $ export FOO=bar
  $ env | fgrep FOO
  FOO=bar
  $ ch-run --unset-env=FOO $CH_TEST_IMGDIR/chtest -- env | fgrep FOO
  $

Example 2: Hide from a container the fact that it’s running in a Slurm
allocation, by removing all variables beginning with :code:`SLURM`. You might
want to do this to test an MPI program with one rank and no launcher::

  $ salloc -N1
  $ env | egrep '^SLURM' | wc
     44      44    1092
  $ ch-run $CH_TEST_IMGDIR/mpihello-openmpi -- /hello/hello
  [... long error message ...]
  $ ch-run --unset-env='SLURM*' $CH_TEST_IMGDIR/mpihello-openmpi -- /hello/hello
  0: MPI version:
  Open MPI v3.1.3, package: Open MPI root@c897a83f6f92 Distribution, ident: 3.1.3, repo rev: v3.1.3, Oct 29, 2018
  0: init ok cn001.localdomain, 1 ranks, userns 4026532530
  0: send/receive ok
  0: finalize ok

Example 3: Clear the environment completely (remove all variables)::

  $ ch-run --unset-env='*' $CH_TEST_IMGDIR/chtest -- env
  $

Example 4: Remove all environment variables *except* for those prefixed with
either :code:`WANTED_` or :code:`ALSO_WANTED_`::

  $ export WANTED_1=yes
  $ export ALSO_WANTED_2=yes
  $ export NOT_WANTED_1=no
  $ ch-run --unset-env='!(WANTED_*|ALSO_WANTED_*)' $CH_TEST_IMGDIR/chtest -- env
  WANTED_1=yes
  ALSO_WANTED_2=yes
  $

Note that some programs, such as shells, set some environment variables even
if started with no init files::

  $ ch-run --unset-env='*' $CH_TEST_IMGDIR/debian_9ch -- bash --noprofile --norc -c env
  SHLVL=1
  PWD=/
  _=/usr/bin/env
  $


Examples
========

Run the command :code:`echo hello` inside a Charliecloud container using the
unpacked image at :code:`/data/foo`::

    $ ch-run /data/foo -- echo hello
    hello

Run an MPI job that can use CMA to communicate::

    $ srun ch-run --join /data/foo -- bar


Syslog
======

By default, :code:`ch-run` logs its command line to `syslog
<https://en.wikipedia.org/wiki/Syslog>`_. (This can be disabled by configuring
with :code:`--disable-syslog`.) This includes: (1) the invoking real UID, (2)
the number of command line arguments, and (3) the arguments, separated by
spaces. For example::

  Dec 10 18:19:08 mybox ch-run: uid=1000 args=7: ch-run -v /var/tmp/00_tiny -- echo hello "wor l}\$d"

Logging is one of the first things done during program initialization, even
before command line parsing. That is, almost all command lines are logged,
even if erroneous, and there is no logging of program success or failure.

Arguments are serialized with the following procedure. The purpose is to
provide a human-readable reconstruction of the command line while also
allowing each argument to be recovered byte-for-byte.

  .. Note: The next paragraph contains ​U+200B ZERO WIDTH SPACE after the
     backslash because backslash by itself won’t build and two backslashes
     renders as two backslashes.

  * If an argument contains only printable ASCII bytes that are not
    whitespace, shell metacharacters, double quote (:code:`"`, ASCII 34
    decimal), or backslash (:code:`\​`, ASCII 92), then log it unchanged.

  * Otherwise, (a) enclose the argument in double quotes and
    (b) backslash-escape double quotes, backslashes, and characters
    interpreted by Bash (including POSIX shells) within double quotes.

The verbatim command line typed in the shell cannot be recovered, because not
enough information is provided to UNIX programs. For example,
:code:`echo  'foo'` is given to programs as a sequence of two arguments,
:code:`echo` and :code:`foo`; the two spaces and single quotes are removed by
the shell. The zero byte, ASCII NUL, cannot appear in arguments because it
would terminate the string.

Exit status
===========

If the user command is started successfully and exits normally,
:code:`ch-run`’s exit status is that of the user command. Otherwise, the exit
status is one of:

.. list-table::
   :header-rows: 0

   * - 31
     - Miscellaneous :code:`ch-run` failure other than the below
   * - 49
     - Unable to start user command (i.e., :code:`execvp(2)` failed)
   * - 84
     - SquashFUSE loop exited on signal before user command was complete
   * - 87
     - Feature queried by :code:`--feature` is not available
   * - 128 + *N*
     - User command killed by signal *N*

.. include:: ./bugs.rst
.. include:: ./see_also.rst


..  LocalWords:  mtune NEWROOT hugetlbfs UsrMerge fusermount mybox IMG HOSTPATH
..  LocalWords:  noprofile norc SHLVL PWD kernelnewbies extglob cdi AMMVs dri
..  LocalWords:  Desiniotis declarativeness fabricmanager libglxserver ctk
..  LocalWords:  libcuda ldcache
