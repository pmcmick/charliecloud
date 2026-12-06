Corral integration in this fork
*******************************

Purpose and scope
=================

This fork adapts Charliecloud for Corral's OpenShell coding workspaces on
Linux hosts where a Docker/Podman daemon or systemd user session may be
unavailable. Users need to run coding tools under OpenShell policy, retain
agent results and project data, and recover that work after a process failure
or move it to another supported execution environment.

Charliecloud supplies unprivileged container execution. OpenShell supplies
its gateway, authenticated sandbox protocol and workload policy enforcement.
Corral supplies the user workflow, target selection, prepared-image handoff
and data save/restore. The integration preserves these responsibilities rather
than making Charliecloud itself an agent framework or a service manager.

The implementation is experimental and maintained in the personal
``pmcmick/charliecloud`` fork, branch ``corral/0.45.2``. These are fork-local
integration notes, not an upstream Charliecloud support statement. Track
integration defects in the `Corral issue tracker
<https://github.com/pmcmick/corral/issues>`_. Upstream submission is a separate
maintainer decision; no upstream issue or pull request has been filed for
these changes.

The immediate target is an ordinary Linux execution host without a required
systemd service or user D-Bus session. HPC site restrictions matter, but Slurm
submission, allocation and job supervision are deferred. Native macOS
Charliecloud execution is outside this work. Standard Corral clients must
remain usable without installing Charliecloud or the optional driver;
macOS clients against the CC gateway still need their own qualification.

Architecture and ownership
==========================

Corral selects a registered target. Its OpenShell client reaches the stock
OpenShell gateway using HTTPS with mutual TLS. The gateway delegates compute
operations to an external Charliecloud driver through a private local socket.
This uses OpenShell's existing compute-driver contract; the integration does
not replace the gateway or make the client speak a new container API.

The execution path is::

  Corral / OpenShell client
      |
      | HTTPS with mutual TLS
      v
  stock OpenShell gateway
      |
      | local compute-driver RPC
      v
  optional Corral Charliecloud driver
      |
      | private manager control socket
      v
  Python Supervisor workload manager
      +-- namespace wrapper -> ch-run -> openshell-sandbox -> commands
      `-- openshell-supervisor, outside the workload

There are two distinct meanings of "supervisor" here. Python Supervisor owns
and reaps ordinary host processes. The stock ``openshell-supervisor`` binary
participates in OpenShell's authenticated workload/session machinery. The
stock ``openshell-sandbox`` broker runs inside Charliecloud; the driver does
not launch an assistant directly in place of that broker.

For background operation, an outer Python Supervisor owns the gateway,
compute driver and workload manager. This provides ``up``, ``down``, ``status``
and ``logs`` without a systemd unit. The separate workload manager keeps a
driver restart from automatically killing a healthy workload. A manager
failure is different: its owned launchers use parent-death signals so a lost
manager cannot leave an old generation running against retained workspace
files. Recovery then requires an explicit lifecycle request.

The Corral execution package is optional. Its Python dependencies include
Supervisor, gRPC, protobuf and cryptography. They belong on the execution
host, not in the base Corral client installation. The private checkout
installer builds that package, a private Python and the reviewed native tools
under a selected software prefix. It does not require replacing system
Charliecloud or installing a host service.

Isolation contract
==================

Charliecloud's upstream design does not claim to provide a security boundary
between applications. This integration relies on OpenShell's mandatory
checks and policy enforcement, with an additional Linux namespace fence
established by the driver. It must not turn off OpenShell checks merely to
make a workload start.

The wrapper creates private user, PID and network namespaces. It brings up
only loopback and checks that no network routes exist before starting the
broker. ``ch-run`` provides the image filesystem and the explicit workspace
and control-channel binds. The fork's opt-in ``--drop-caps`` removes
capabilities after namespace/mount preparation and before command execution.
OpenShell continues to mediate permitted workload activity.

Gateway credentials and private supervisor authentication stay outside the
workload. Only that generation's broker bootstrap and required public
verification material enter its control channel. Real model API keys remain
in OpenShell providers. A host home or API-key directory is not mounted as
part of this workflow.

The current image contract uses numeric UID/GID 1000 and a merged-``/usr``
layout. The prepared image is trusted operator input and must remain operator-owned;
it is not a writable workspace. Its public metadata binds the archive,
OpenShell broker checksum, account facts and platform to the prepared image
identity. The driver validates the broker and bind mountpoints, while relying
on the operator to protect the installed image tree. This is not a claim that
all image files are inventoried on every launch.

The current deployment uses one trusted execution account and private state
and socket directories. Shared-user authorization and hostile users with
access to that account are not qualified. Site policy must permit the needed
unprivileged namespaces, Landlock and seccomp. A systemd-free launcher cannot
supply kernel features that the execution site disables.

Images, saved data and portability
==================================

Software preparation and workspace data recovery are separate operations.
The execution host needs an explicitly selected image containing compatible
tools and account layout. Corral can build its shared recipe natively using
``ch-image``; ``ch-convert`` handles native directory/archive conversion.
The optional driver's ``prepare-image`` and ``install-image`` commands export
and consume a bundle containing ``image.json`` and ``image.tar.gz``.

The prepared image's identity is derived from its metadata bytes. A source
OCI image identifier, when present, records provenance; it is not an
interchangeable execution identity. A client imports the exact public metadata
and selects that prepared identity. It does not need a copied private image
cache or an installed image engine to identify the destination software.

Portable recovery preserves selected data under ``/sandbox``: Git work,
uncommitted changes, agent/session data and durable project/job results after
the documented credential and control-file filtering. A data-only save does
not capture a running process, install packages, or reproduce its old software
environment. Restore explicitly selects the destination image. Package
availability and version drift remain real compatibility questions for the
operator and application; a successful data transfer does not answer them.

Cross-backend data restore creates a destination workspace with its own
identity. Restarting the same retained CC gateway is a different case: retain
its database, signing/TLS credentials, stack identifier, workspace journals
and workspace files, then explicitly recover the existing workspace. That
case can preserve its UUID. A workspace file backup is not a backup of all
execution-host configuration and gateway credentials.

Keep the software prefix, installed prepared image, persistent gateway state
and short socket directory separate. ``down`` retains data but terminates
runtime generations. Startup brings up infrastructure; it does not silently
resume lost workloads. Back up through Corral while a workspace is Ready and
before deletion. Stopped/failed workspace backup and complete-image saves are
unsupported on this backend. Retained deleted data is not automatically
collected; storage retention remains an operator responsibility.

Compared with the other Corral backends
=======================================

The client-facing intent remains the same: an authenticated workspace with
policy, file transfer and durable results. Execution and supported features
differ. Podman/rootless Docker use engine-managed containers and images; the
OpenShell VM driver supplies a VM execution path; Kubernetes uses a
cluster-operator-managed gateway and registry image delivery. CC uses ordinary
user-owned Linux processes and an installed native directory image.

The CC additions provide their own execution-host automation because no
container daemon or host service manager owns that stack. They do not add a
mandatory CC dependency to the other backends. Current CC support rejects
caller-supplied host mounts, GPU requests and per-workspace CPU/memory limits.
It does not provide all container-backend save/backup capabilities. Unsupported
operations must fail explicitly instead of falling back to an unrelated
engine or widening a policy.

Why the fork patches exist
==========================

The fork is based on upstream ``v0.45.2`` at
``5fd9d046f0158f0bea9450ed8ef7ff6833457aa1``. Corral currently pins the reviewed
runtime revision ``7ac3689aa0aa45560003702cc68cd0f12ab1f896`` and its downloaded
source archive SHA-256:
``9794aa5f762f58c6044eaf8d55dcc96495f8e1e663834882dedf6dd66e55a9be``.
A documentation-only descendant does not by itself change that runtime pin.

* ``d06e07f6`` fixes ``ch-image`` archive-wrapper detection. An archive with
  one directory and additional root files must not be mistaken for one
  enclosing wrapper. This affected the uv binaries in Corral's native image
  build. Native import regressions cover both that layout and a real wrapper.
* ``558ddbcd`` adds opt-in ``ch-run --drop-caps``. Stock capability retention
  conflicts with OpenShell's required startup checks. Dropping capabilities
  at the appropriate point lets those checks remain enabled. The option is
  explicit; ordinary Charliecloud execution does not opt in automatically.
* ``7ac3689a`` makes Docker detection lazy in ``lib/base.sh``. Previously,
  sourcing shared helpers ran ``docker --help`` and ``docker info`` even for
  local conversion or version output, coupling a CC operation to unrelated
  Docker tooling. Detection now occurs on the first explicit ``docker_``
  operation. Existing sudo fallback, Podman-wrapper rejection and argument
  forwarding remain covered by standalone native tests.

Corral has separate integration fixes. Its private gateway retains a stable
``OPENSHELL_REPLICA_ID`` across restarts (#253), and the host namespace
wrapper's sanitized PATH includes standard administrative directories so
Debian's ``sysctl`` works at runtime as well as preflight (#254). These fixes
belong to Corral's lifecycle/launch code, not to Charliecloud. The Docker-probe
fix itself is in this fork; Corral pins it and removes the test exception
rather than maintaining a second implementation.

Software-prefix upgrade and rollback drill
==========================================

The next maintained case is ``integration.test_charliecloud_upgrade`` in
Corral. It uses a disposable Linux/KVM guest, two separately installed
software prefixes and one synthetic workspace. The baseline is Corral
``903950fa7808fd5f987ee79841c3e196fa65dac9`` with CC ``558ddbcd``; the candidate
uses the current checkout and its pinned CC ``7ac3689a``. Both use OpenShell
0.1.11, the same prepared image and the same persistent state. This is a
software-prefix compatibility drill, not a database schema downgrade claim.
The case passed on 2026-12-05; measured results are recorded below.

Each transition backs up the Ready workspace, explicitly stops it, waits for
Stopped, then shuts down the private stack. With the stack down, the fixture
copies its synthetic persistent state for emergency recovery and changes
only ``ch_run`` and ``supervisor`` in the driver TOML. The selected prefix's
``setup`` starts infrastructure with the original gateway name, image,
state/socket directories and port. It retains existing credentials and target
registration. Conflicting setup settings are still refused; there is no new
overwrite or upgrade command.

The case checks stopped workload processes before explicit start, unchanged
workspace UUID and credential hashes, retained stack/manager identifiers,
and that the startup receipt selects the candidate Python and gateway paths.
Data checks and filesystem/network denials run after each switch. A result
written under the newer prefix must remain intact after returning to the old
prefix. Rollback switches software; it must not restore an earlier copy of
the database or discard those newer results. The final application checkpoint
advances to 8 and is backed up before workspace deletion.

Keep each installation in its original prefix: its interpreter paths and
script shebangs are not relocatable. The older prefix remains available for
rollback. The test imports its shared image with the new converter so the
older helper's eager Docker probes are not needed; every engine/systemd
attempt remains refused and fails the final assertion.

After explicit approval for the private builds, gateway/database and workload,
run on a Linux x86-64 test host with KVM::

  CORRAL_CHARLIECLOUD_UPGRADE_LIVE=1 \
  CORRAL_CHARLIECLOUD_IMAGE_BUNDLE=/absolute/path/prepared-image-bundle \
  CORRAL_CHARLIECLOUD_BUNDLE=/absolute/path/synthetic-data-bundle \
  uv run --frozen python -m unittest -v integration.test_charliecloud_upgrade

The guest uses 1 vCPU, 2 GiB RAM and a 24 GiB sparse disk. No workload image
build, host service, installed gateway, real credential or model call is
involved. Neither the guest nor the execution host is rebooted during the
prefix transitions. Artifacts and the guest disk are retained on failure.
Emergency state copies contain synthetic gateway keys and remain private in
the guest; only public installation receipts and synthetic recovery evidence
are exported. Compatibility across other OpenShell/schema versions, changed
images, relocated installations and concurrent writers requires separate work.

Measured prefix-switch result
-----------------------------

The full Corral gate passed 2,257 tests at 98.43% coverage, including the new
configuration-preservation and failed-shutdown regressions. Both strict type
checkers, formatting, lint and shell checks passed. The live drill then built
fresh prefixes from Corral ``903950fa7808fd5f987ee79841c3e196fa65dac9``
and ``2e8a6366138ee5776689f01f2a74e6d0439971ee``, each without a product
source patch. Their installation receipts record CC ``558ddbcd`` and
``7ac3689a`` respectively, both with OpenShell 0.1.11.

The same workspace UUID, ``bb4d4d9b-3f9d-42de-92b7-a721a0e5bdb7``, and gateway
credential hashes survived old-to-new and new-to-old transitions. Retained
stack and manager identifiers matched. Workload processes stayed stopped
until explicit start, while startup receipts selected each prefix's own
Python and gateway. Portable data and filesystem/network policy checks
passed after both switches. Results written under the new prefix survived
rollback, and the final checkpoint advanced to 8. File backups retain that
result and checkpoints 7 and 8. No database snapshot was restored to make
rollback pass; the same current state was used throughout.

The Linux boot ID remained ``255720db-1be8-46af-846a-9beb23aa89f8``, and
``blocked_engine_probes`` was empty. The workspace was backed up and deleted,
then the private stack and owned QEMU process were stopped. Evidence remains
under ``/tmp/cc-reboot-live-2cuqewqs``: ``qualification.json`` records source
revisions and patch digests; ``results.tar.gz`` contains both public install
receipts, the upgrade result, captures, logs and file backups; the guest disk
retains the private emergency state copies. These are temporary local test
artifacts, not a production backup. The existing lifecycle/configuration
workflow handled the drill; no production upgrade command or bug fix was
needed. Database-schema changes and software/image combinations beyond these
pins remain unqualified.

Evidence and remaining work
===========================

The `Corral deployment record
<https://github.com/pmcmick/corral/blob/2e8a636/docs/deployment-checks.md>`_
contains the dated evidence, commands and qualification boundaries. Read it
alongside the `operating guide
<https://github.com/pmcmick/corral/blob/2e8a636/docs/charliecloud.md>`_. As of
2026-12-05:

* The earlier reviewed 0.45.2 fork passed a full native image build,
  prepared-image handoff, saved-data recovery, policy denials, driver restart,
  manager-failure recovery and background-stack setup/restart checks.
* A disposable Debian/KVM case passed a real guest OS reboot with retained
  gateway credentials, the same workspace UUID, no workload autostart,
  explicit recovery, portable data checks, policy denials, checkpoint
  continuation and backups before reboot/deletion. That run used the earlier
  fork and admitted its two refused Docker availability probes. It does not
  establish zero-probe behavior for the new fork pin.
* The Docker-detection fix passes six standalone Bats regressions in
  ``test/run/shell-base.bats``. The no-probe tests failed on the old helper and
  pass on the change. Local directory/archive round trips, help/version,
  first-use detection, argument forwarding, sudo fallback, missing Docker and
  Podman-wrapper handling are covered without a real daemon.
* Corral's integration at ``2e8a636`` passed the full gate and its clean-checkout
  pre-push gate: 2,255 tests at 98.43% coverage. Its installer regressions and
  both strict driver type checkers passed. The new reboot assertion rejects
  every attempted engine/systemd command, including availability probes.
* A fresh private install and guest reboot with ``7ac3689a`` passed the
  stricter live case with zero engine/systemd attempts, completing the live
  verification tracked in `Corral #255
  <https://github.com/pmcmick/corral/issues/255>`_. The evidence below is
  additional to the six native tests and repository gate.

Fresh zero-probe guest qualification
------------------------------------

The successful run used committed Corral ``2e8a6366138ee5776689f01f2a74e6d0439971ee``
with no local source patch and the checksum-pinned CC fork ``7ac3689a``. It
built and installed the stack in a new private prefix inside a Debian 13
KVM guest, using 1 vCPU, 2 GiB RAM and a 24 GiB sparse disk. It imported the
existing prepared image; no workload image was rebuilt.

The Linux boot ID changed from ``20ecacc8-2d4b-454e-a5b2-4ab1954b390e`` to
``e7a1b1c6-844c-430c-8e8f-fb68d41a9574``. Workspace UUID
``cf2c5032-3630-4e34-ba06-b4bfa04a04b1`` and gateway credential hashes
were preserved. Infrastructure was stopped after boot. Repeating setup
started infrastructure with workload programs still stopped; explicit
stop/start then recovered the same workspace. Portable data hashes, modes
and links matched, filesystem/network policy denials passed, and the
application advanced from checkpoint 7 to completed checkpoint 8.

The final result records ``blocked_engine_probes: []``. The qualification
would fail on any attempted Docker, Podman, Skopeo or systemd command,
including availability probes. The guest OS itself used its normal init;
CC required no systemd integration or user D-Bus session. Only the disposable
guest rebooted. Installed gateways and real credentials were not used.

Both checkpoints were backed up, including the completed result before
workspace deletion. The private stack and owned QEMU process were stopped.
Local evidence remains under ``/tmp/cc-reboot-live-yfycbeyi``:
``qualification.json`` records source/image pins and boot IDs;
``results.tar.gz`` contains the result, captures, logs and both backups;
``guest.qcow2`` retains the stopped guest disk. These temporary local
qualification artifacts are not a production backup or published release.

Remaining limits
----------------

Bare-metal reboot, sudden power-loss durability, application crash-consistency,
multi-user operation, GPU support, native macOS execution, ARM64 native builds
and Slurm integration remain outside this evidence. Real assistant sign-in and
paid model calls were not part of these synthetic checks. The full upstream
Charliecloud test suite was not run for the lazy-detection change.

For a focused native check in a configured fork checkout, run on the Linux
build host::

  TMPDIR=/tmp bats test/run/shell-base.bats

This test uses synthetic directories and executable Docker/sudo stubs, not a
real daemon or credentials. Full live Corral qualifications require a private
gateway/database, a synthetic workspace and explicit run approval. They must
back up data before deletion and must never reboot the operator's workstation
in place of the disposable guest.

Implementation map
==================

The native changes are in this fork's ``lib/image.py``, ``bin/ch-run.c``,
``bin/core.c`` and ``lib/base.sh`` with their native tests. Corral's optional
package lives under ``drivers/charliecloud`` in its own repository:

* ``protocol.py`` loads the bundled, pinned OpenShell compute protocol descriptors;
  ``cli.py`` serves that contract and checks execution prerequisites.
* ``runtime.py`` establishes the namespace fence, stages per-generation
  authentication and starts the stock broker/supervisor pair.
* ``manager.py``, ``process_launcher.py`` and ``stack.py`` own process lifetime
  and systemd-free infrastructure management.
* ``state.py`` and ``driver.py`` retain lifecycle intent and reconcile
  resource identity without a host-wide process inventory.
* ``images.py`` and ``installer.py`` handle the prepared-image boundary and
  the pinned private software installation.

The optional driver does not live in upstream Charliecloud or OpenShell.
Maintain the native patches here and the integration implementation/tests in
Corral; keep the fork pin and qualification record consistent when changing
runtime behavior.
