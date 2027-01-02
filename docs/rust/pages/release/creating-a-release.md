---
title: "Creating a Release"
description: "Prepare, vote on and publish a Paimon Rust release with PyPaimon and the Go binding."
---

<!--
Licensed to the Apache Software Foundation (ASF) under one
or more contributor license agreements.  See the NOTICE file
distributed with this work for additional information
regarding copyright ownership.  The ASF licenses this file
to you under the Apache License, Version 2.0 (the
"License"); you may not use this file except in compliance
with the License.  You may obtain a copy of the License at

  http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing,
software distributed under the License is distributed on an
"AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
KIND, either express or implied.  See the License for the
specific language governing permissions and limitations
under the License.
-->

# Creating a Release

This guide describes how to create a release of Apache Paimon Rust, including the Rust crates, PyPaimon, and Go binding. It follows the [ASF Release Policy](https://www.apache.org/legal/release-policy.html) and [Release Distribution Policy](https://infra.apache.org/release-distribution.html).

## Overview

![Release process overview](img/release-guide.png)

The release process consists of:

1. [Decide to release](#decide-to-release)
2. [Prepare for the release](#prepare-for-the-release)
3. [Build a release candidate](#build-a-release-candidate)
4. [Vote on the release candidate](#vote-on-the-release-candidate)
5. [If necessary, fix any issues and go back to step 3](#fix-any-issues)
6. [Finalize the release](#finalize-the-release)
7. [Promote the release](#promote-the-release)

### Automated Publishing

Starting with 2.2, the signed `paimon-rust` source archive includes the SDK
in `paimon-python/` and the extension in `bindings/python/`. The community
votes on this archive together with the Rust and Go sources. Coordinate the
release number with Apache Paimon. The Java repository has its own tag and vote.

Pushing a signed root tag triggers three workflows in `apache/paimon-rust`.

| Workflow | Candidate `vX.Y.Z-rcN` | Final `vX.Y.Z` |
| --- | --- | --- |
| [Release Rust](https://github.com/apache/paimon-rust/actions/workflows/release-rust.yml) | Package checks and dry run | Publish `paimon` and `paimon-datafusion` on crates.io |
| [Release PyPaimon](https://github.com/apache/paimon-rust/actions/workflows/release_python_binding.yml) | Upload `X.Y.ZrcN` to TestPyPI | Upload `X.Y.Z` to PyPI |
| [Release Go Binding](https://github.com/apache/paimon-rust/actions/workflows/release-go-binding.yml) | Tag `bindings/go/vX.Y.Z-rcN` and create a prerelease | Tag `bindings/go/vX.Y.Z` and create a release |

Only the `pypaimon` distribution goes to the Python indexes. Each upload has
seven files. One sdist and one pure Python wheel for 3.6–3.9 accompany five
CPython 3.10+ ABI3 wheels for Linux and macOS on x86-64 and arm64, and
Windows on x86-64. Each native wheel contains both `pypaimon` and
`pypaimon_rust`. The private `pypaimon-bindings-dev` project stays local.
The former `pypaimon-rust` distribution receives no new releases in this series.

The publisher builds native wheels with `maturin build --profile wheel
--strip --compression-level 9 --locked`. This Cargo profile optimizes
the native library for size and leaves other release builds unchanged.
Check each archive against the [file size limit](https://docs.pypi.org/project-management/storage-limits/)
on both indexes before uploading. The limit applies to each file separately.

## Decide to Release

Deciding to release and selecting a Release Manager is the first step. This is a consensus-based decision of the community.

Anybody can propose a release on the dev [mailing list](https://lists.apache.org/list.html?dev@paimon.apache.org), giving a short rationale and nominating a committer as Release Manager (including themselves).

**Checklist**

- [ ] Community agrees to release
- [ ] A Release Manager is selected

## Prepare for the Release

### One-time Release Manager Setup

Before your first release, complete the following setup.

#### GPG Key

1. Install GnuPG if not already available:

    ```bash
    # macOS
    brew install gnupg

    # Ubuntu / Debian
    sudo apt install gnupg2
    ```

2. Generate a key pair:

    ```bash
    gpg --full-gen-key
    ```

    When prompted, select:

    - Key type: **RSA and RSA** (option 1)
    - Key size: **4096**
    - Validity: **0** (does not expire)
    - Real name and email: use your **Apache name and `@apache.org` email**

3. List your keys to find your key ID (the 8-digit hex string in the `pub` line):

    ```bash
    gpg --list-keys --keyid-format short
    ```

    Example output:

    ```text
    pub   rsa4096/845E6689 2024-01-01 [SC]
          ABCDEF1234567890ABCDEF1234567890845E6689
    uid         [ultimate] Your Name <yourname@apache.org>
    sub   rsa4096/12345678 2024-01-01 [E]
    ```

    In this example, the key ID is `845E6689`. Replace `<YOUR_KEY_ID>` with your actual key ID in the following steps.

4. Upload your public key to the Ubuntu key server:

    ```bash
    gpg --keyserver hkps://keyserver.ubuntu.com --send-keys <YOUR_KEY_ID>
    ```

5. Append your key to the project [KEYS](https://downloads.apache.org/paimon/KEYS) file (requires PMC write access):

    ```bash
    svn co https://dist.apache.org/repos/dist/release/paimon/ paimon-dist-release --depth=files
    cd paimon-dist-release
    (gpg --list-sigs <YOUR_KEY_ID> && gpg --armor --export <YOUR_KEY_ID>) >> KEYS
    svn ci -m "Add <YOUR_NAME>'s public key"
    ```

    :::note
    Never remove existing keys from the KEYS file — users may need them to verify older releases.
    :::

6. Configure Git to sign tags with your key:

    ```bash
    git config --global user.signingkey <YOUR_KEY_ID>
    ```

    Omit `--global` to only configure signing for the current repository.

7. (Optional) Upload the GPG public key to your GitHub account:

    Go to [https://github.com/settings/keys](https://github.com/settings/keys) and add your GPG key. Make sure the email associated with the key is also added at [https://github.com/settings/emails](https://github.com/settings/emails), otherwise signed commits and tags may show as "Unverified".

#### GitHub Actions Secrets

Ensure the following repository secrets are configured:

- `CARGO_REGISTRY_TOKEN` — for crates.io publishing
- `PYPI_API_TOKEN` — for PyPI publishing
- `TEST_PYPI_API_TOKEN` — for TestPyPI publishing

Both Python tokens must allow uploads to **pypaimon** on their respective
indexes from this repository. Before tagging, confirm with the Java release
manager that the matching `apache/paimon` release branch has retired its
PyPaimon publisher. Older release branches may still run it on tag pushes.

### Clone into a fresh workspace

Use a clean clone to avoid local changes affecting the release.

```bash
git clone https://github.com/apache/paimon-rust.git
cd paimon-rust
```

### Set up environment variables

Use an unused candidate number across both repositories and TestPyPI.
The [previous Java release workflow](https://github.com/apache/paimon/actions/runs/45601818902/job/139162876170)
already uploaded `pypaimon 2.2.0rc1`. The example below assumes RC2 is available.

```bash
RELEASE_VERSION=2.2.0
SHORT_RELEASE_VERSION=2.2
NEXT_VERSION=2.3.0
RELEASE_TAG="v${RELEASE_VERSION}"
RC_NUM=2
RC_TAG="${RELEASE_TAG}-rc${RC_NUM}"
PY_RC="${RELEASE_VERSION}rc${RC_NUM}"
```

Check the [TestPyPI release history](https://test.pypi.org/project/pypaimon/#history)
and [PyPI release history](https://pypi.org/project/pypaimon/#history).
Reserve a new RC for any change to the candidate. Never replace a published
file or move an existing tag.

### Align release versions

Start on `main` for a new series. For a patch, check out the existing
`release-${SHORT_RELEASE_VERSION}` branch first. Use Python 3.11+ and
install the same tools used by CI.

```bash
cargo install cargo-deny --version 0.19.6 --locked
cargo install cargo-about --version 0.9.1 --locked --features cli
cargo-about --version
```

The Rust workspace version is the base for all tagged packages. Check it
and run the bump script if needed. This refreshes Cargo.lock and the
dependency reports.

```bash
CURRENT_VERSION=$(python3 -c 'from scripts.python_release_version import ROOT, workspace_version; print(workspace_version(ROOT))')
if [ "$CURRENT_VERSION" != "$RELEASE_VERSION" ]; then
  ./scripts/bump-version.sh "$CURRENT_VERSION" "$RELEASE_VERSION"
fi
python3 scripts/python_release_version.py --tag "$RC_TAG"
python3 scripts/python_release_version.py --tag "$RELEASE_TAG"
```

For the example above, expect `2.2.0rc2` and `2.2.0`. Tagged builds require
a matching workspace version of at least 2.2.0. Untagged developer builds
use `paimon-python/pypaimon/_version.py` and the commit date.

Before the first v2 tag, complete the [Go module migration](https://go.dev/ref/mod#major-version-suffixes).
Check that `bindings/go/go.mod`, imports and the consumer example use
`github.com/apache/paimon-rust/bindings/go/v2`. Keep the tag prefix
`bindings/go/`. See the [Go release checklist](https://github.com/apache/paimon-rust/blob/main/bindings/go/RELEASE.md).

### Verify dependency reports and licenses

Before cutting a new branch, verify the dependency reports for the
workspace, member crates and Go binding. Review the reports against the
[ASF licensing policy](https://www.apache.org/legal/resolved.html).

```bash
cargo fetch --locked
python3 scripts/dependencies.py generate
python3 scripts/dependencies.py verify
python3 scripts/release_licenses.py --check
git diff --stat
```

Review and commit any changed version metadata and reports on the
preparation branch. Keep generated binary license files out of Git.

```bash
git add Cargo.toml Cargo.lock DEPENDENCIES.rust.tsv '**/DEPENDENCIES.rust.tsv'
git commit -m "Prepare version and dependency reports for ${RELEASE_VERSION}"
git push origin HEAD
```

### Create a release branch

For the first release in a series, create a branch from the reviewed
`main` commit. For a patch, keep the current release branch and skip the next development bump.

```bash
git checkout -b release-${SHORT_RELEASE_VERSION}
git push -u origin release-${SHORT_RELEASE_VERSION}
```

The shared documentation site imports both the Rust and PyPaimon guides
from this branch. Confirm the matching Paimon branch includes the importer
before building the versioned site. See the [publishing instructions](https://github.com/apache/paimon-rust/blob/main/docs/README.md#publishing).

### Bump version on main for next development cycle

After cutting the release branch, agree on the next development version
with the community. Prepare a separate PR for that version on `main`.

```bash
git checkout main
git switch -c "bump-${NEXT_VERSION}"
./scripts/bump-version.sh ${RELEASE_VERSION} ${NEXT_VERSION}
# For NEXT_VERSION=2.3.0, set VERSION = "2.3.dev" in paimon-python/pypaimon/_version.py.
git add paimon-python/pypaimon/_version.py Cargo.toml Cargo.lock DEPENDENCIES.rust.tsv '**/DEPENDENCIES.rust.tsv'
git commit -m "chore: bump version to ${NEXT_VERSION}"
git push -u origin "bump-${NEXT_VERSION}"
```

The script updates `version` in root `Cargo.toml` (`[workspace.package]` and the `paimon` entry in `[workspace.dependencies]`), refreshes `Cargo.lock`, and regenerates the dependency reports. It requires Python 3.11+ and cargo-deny 0.19.6; set `PYTHON` when Python 3.11+ is not available as `python3`. All member crates inherit the workspace version.

### Optional: Create PRs for release blog and download page

If the project website has a release blog or download page, create pull requests to add the new version. **Do not merge these PRs until the release is finalized.**

## Build a Release Candidate

### Create the RC tag

Check out the release branch, create a signed RC tag, and push it. Pushing the tag triggers CI workflows for all three components.

```bash
git checkout release-${SHORT_RELEASE_VERSION}
git pull --ff-only
python3 scripts/python_release_version.py --tag "$RC_TAG"
grep -Fx 'module github.com/apache/paimon-rust/bindings/go/v2' bindings/go/go.mod
```

Stop if either check fails. Confirm that CI passed for the exact commit, then push the RC tag.

```bash
git tag -s ${RC_TAG} -m "${RC_TAG}"
git push origin ${RC_TAG}
```

After pushing, verify in [GitHub Actions](https://github.com/apache/paimon-rust/actions) that all release workflows succeed:

- **Release Rust** — dry-run check for RC tags
- **Release PyPaimon** — publishes to TestPyPI
- **Release Go Binding** — builds embedded libraries for all platforms, creates `bindings/go/${RC_TAG}` tag

Open the Python run and confirm that the release job downloaded all six
`wheels-*` artifacts, verified seven distribution files, and uploaded the
expected version to TestPyPI. A manual dispatch of **Release PyPaimon**
also publishes. For a local build, use the [candidate verification guide](verifying-a-release-candidate.md#verifying-build).

The publisher checks every archive against the checked-out commit and
stops if the version already exists on the target index. If an upload was
interrupted, inspect the files already on the index first. Use a fresh
RC for an incomplete candidate. For a partial final upload, coordinate
recovery with the PMC before taking any further action.

### Create source release artifacts

From the repository root, check out and verify the exact RC tag before building:

```bash
git switch --detach ${RC_TAG}
git tag -v ${RC_TAG}
test "$(git rev-parse HEAD)" = "$(git rev-parse "${RC_TAG}^{commit}")"
./scripts/release.sh ${RELEASE_VERSION}
```

This creates the following under `dist/`:

- `paimon-rust-${RELEASE_VERSION}.tar.gz` — source archive
- `paimon-rust-${RELEASE_VERSION}.tar.gz.asc` — GPG signature
- `paimon-rust-${RELEASE_VERSION}.tar.gz.sha512` — SHA-512 checksum

The script verifies that the version matches `Cargo.toml` at `HEAD` and that `HEAD` has an exact signed release tag. It then generates the archive via `git archive`, signs it with the Git-configured signing key when available, and verifies the signature.

### Stage artifacts to SVN

Upload the source release to the ASF dev area:

```bash
svn checkout https://dist.apache.org/repos/dist/dev/paimon/ paimon-dist-dev --depth=immediates
cd paimon-dist-dev
mkdir paimon-rust-${RELEASE_VERSION}-rc${RC_NUM}
cp ../dist/paimon-rust-${RELEASE_VERSION}.tar.gz* paimon-rust-${RELEASE_VERSION}-rc${RC_NUM}/
svn add paimon-rust-${RELEASE_VERSION}-rc${RC_NUM}
svn commit -m "Add paimon-rust ${RELEASE_VERSION} RC${RC_NUM}"
cd ..
```

**Checklist**

- [ ] RC tag pushed and CI workflows succeeded
- [ ] [Verify the candidate](verifying-a-release-candidate.md) including the TestPyPI wheels and their commit IDs
- [ ] Source tarball, signature, and checksum staged to [dist.apache.org dev](https://dist.apache.org/repos/dist/dev/paimon/)

## Vote on the Release Candidate

Start a vote on the dev mailing list.

**Subject:** `[VOTE] Release Apache Paimon Rust ${RELEASE_VERSION} (RC${RC_NUM})`

**Body:**

```text
Hi everyone,

Please review and vote on release candidate #${RC_NUM} for Apache Paimon Rust ${RELEASE_VERSION}.
The signed source includes the Rust crates, PyPaimon SDK, native extension and Go binding.

[ ] +1 Approve the release
[ ] +0 No opinion
[ ] -1 Do not approve (please provide specific comments)

The release candidate is available at:
https://dist.apache.org/repos/dist/dev/paimon/paimon-rust-${RELEASE_VERSION}-rc${RC_NUM}/

Git tag:
https://github.com/apache/paimon-rust/tree/${RC_TAG}

PyPaimon convenience packages:
https://test.pypi.org/project/pypaimon/${PY_RC}/

Verification instructions:
https://github.com/apache/paimon-rust/blob/${RC_TAG}/docs/rust/pages/release/verifying-a-release-candidate.md

KEYS for signature verification:
https://downloads.apache.org/paimon/KEYS

The vote will be open for at least 72 hours.

Thanks,
Release Manager
```

After the vote passes, send a result email:

**Subject:** `[RESULT][VOTE] Release Apache Paimon Rust ${RELEASE_VERSION} (RC${RC_NUM})`

## Fix Any Issues

If the vote reveals issues:

1. Fix them on the release branch via normal PRs.
2. Remove the old RC from dist dev (optional):

```bash
cd paimon-dist-dev
svn remove paimon-rust-${RELEASE_VERSION}-rc${RC_NUM}
svn commit -m "Remove paimon-rust ${RELEASE_VERSION} RC${RC_NUM} (superseded)"
cd ..
```

3. Choose the next unused `RC_NUM` and recompute both `RC_TAG` and `PY_RC`
   in [the environment setup](#set-up-environment-variables). Return to
   [Build a release candidate](#build-a-release-candidate). Use a clean
   `dist/` directory so an earlier signature cannot be reused.

## Finalize the Release

### Push the release tag

After the vote passes, sign the final tag at the **approved RC commit**.
Do not rebuild the ASF archive. The final tag triggers the three publishing workflows.

```bash
git tag -v "$RC_TAG"
git switch --detach "$RC_TAG"
git tag -s "${RELEASE_TAG}" -m "Release Apache Paimon Rust ${RELEASE_VERSION}" "${RC_TAG}^{commit}"
test "$(git rev-parse "${RELEASE_TAG}^{commit}")" = "$(git rev-parse "${RC_TAG}^{commit}")" || exit 1
git push origin ${RELEASE_TAG}
```

### Move source artifacts to the release repository

```bash
svn mv -m "Release paimon-rust ${RELEASE_VERSION}" \
  https://dist.apache.org/repos/dist/dev/paimon/paimon-rust-${RELEASE_VERSION}-rc${RC_NUM} \
  https://dist.apache.org/repos/dist/release/paimon/paimon-rust-${RELEASE_VERSION}
```

### Verify published artifacts

- Verify `${RELEASE_VERSION}` on crates.io for [paimon](https://crates.io/crates/paimon) and [paimon-datafusion](https://crates.io/crates/paimon-datafusion).
- Verify that [PyPaimon on PyPI](https://pypi.org/project/pypaimon/) shows version `${RELEASE_VERSION}`. Repeat the [wheel checks](verifying-a-release-candidate.md#testing-features)
  with the final PyPI index and version. The final wheels must identify the approved commit.
- Check Go module resolution with `go list -m github.com/apache/paimon-rust/bindings/go/v2@v${RELEASE_VERSION}`.

### Create GitHub Release

1. Go to [Releases — New release](https://github.com/apache/paimon-rust/releases/new).
2. Choose tag `${RELEASE_TAG}`.
3. Click **Generate release notes** and review.
4. Click **Publish release**.

**Checklist**

- [ ] Release tag pushed; CI published to crates.io, PyPI, and Go module proxy
- [ ] Source artifacts moved to [dist release](https://dist.apache.org/repos/dist/release/paimon/)
- [ ] GitHub Release created

## Promote the Release

### Update the Releases page

Update the [Releases](../releases.md) page: move the released version from "Upcoming" to "Past Releases" with a summary of key features and a link to the GitHub release notes.

### Announce the release

Wait at least 24 hours after finalizing. Send the announcement to `dev@paimon.apache.org` and `announce@apache.org` using your `@apache.org` email in **plain text**.

**Subject:** `[ANNOUNCE] Release Apache Paimon Rust ${RELEASE_VERSION}`

**Body:**

```text
The Apache Paimon community is pleased to announce the release of
Apache Paimon Rust ${RELEASE_VERSION}, including PyPaimon.

If you previously installed pypaimon-rust, uninstall it before upgrading.
Python 3.10+ wheels include the native extension. Python 3.6–3.9 use the
pure Python wheel.

Rust:   cargo add "paimon@~${RELEASE_VERSION}"
Python: python -m pip install "pypaimon==${RELEASE_VERSION}"
Go:     go get github.com/apache/paimon-rust/bindings/go/v2@v${RELEASE_VERSION}

Release notes:
https://github.com/apache/paimon-rust/releases/tag/v${RELEASE_VERSION}

Thanks to all contributors!
```
