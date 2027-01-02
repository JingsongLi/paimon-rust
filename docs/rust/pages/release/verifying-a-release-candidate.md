---
title: "Verifying a Release Candidate"
description: "Verify the signatures, sources, and builds of a Paimon Rust release candidate."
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

# Verifying a Release Candidate

This document describes how to verify a release candidate (RC) of **Apache Paimon Rust** (Rust crates, PyPaimon, Go binding) from the [paimon-rust](https://github.com/apache/paimon-rust) repository. It is intended for anyone participating in the release vote (binding or non-binding) and is based on [ASF Release Policy](https://www.apache.org/legal/release-policy.html), adapted for the paimon-rust source distribution and tooling.

## Validating Distributions

Use the version and RC number from the vote email. For example, for RC2 of 2.2.0, set the following in your shell.

```bash
RELEASE_VERSION=2.2.0
RC_NUM=2
RC_TAG="v${RELEASE_VERSION}-rc${RC_NUM}"
PY_VERSION="${RELEASE_VERSION}rc${RC_NUM}"
```

The release vote email includes links to the following files.

- **Distribution archive:** source tarball (`paimon-rust-${RELEASE_VERSION}.tar.gz`) on [dist.apache.org dev](https://dist.apache.org/repos/dist/dev/paimon/)
- **Signature file:** `paimon-rust-${RELEASE_VERSION}.tar.gz.asc`
- **Checksum file:** `paimon-rust-${RELEASE_VERSION}.tar.gz.sha512`
- **KEYS file:** [https://downloads.apache.org/paimon/KEYS](https://downloads.apache.org/paimon/KEYS)

Download the archive (`.tar.gz`), `.asc`, and `.sha512` from the RC directory (e.g. `paimon-rust-${RELEASE_VERSION}-rc${RC_NUM}/`) and the KEYS file. Then follow the steps below to verify signatures and checksums.

## Verifying Signatures

First, import the keys into your local keyring:

```bash
curl https://downloads.apache.org/paimon/KEYS -o KEYS
gpg --import KEYS
```

Next, verify the `.asc` file:

```bash
gpg --verify paimon-rust-${RELEASE_VERSION}.tar.gz.asc paimon-rust-${RELEASE_VERSION}.tar.gz
```

If verification succeeds, you will see a message like:

```text
gpg: Signature made ...
gpg: using RSA key ...
gpg: Good signature from "Release Manager Name (CODE SIGNING KEY) <...@apache.org>"
```

## Verifying Checksums

Verify the tarball using the provided `.sha512` file. The `.sha512` file lists the expected SHA-512 hash for the corresponding archive; `-c` reads that file and checks the archive.

**On macOS (shasum):**

```bash
shasum -a 512 -c paimon-rust-${RELEASE_VERSION}.tar.gz.sha512
```

**On Linux (sha512sum):**

```bash
sha512sum -c paimon-rust-${RELEASE_VERSION}.tar.gz.sha512
```

If the verification is successful, you will see a message like:

```text
paimon-rust-${RELEASE_VERSION}.tar.gz: OK
```

## Verifying Build

Extract the source release archive and verify that it builds (and optionally that tests pass). You need **Rust** (see [rust-toolchain.toml](https://github.com/apache/paimon-rust/blob/main/rust-toolchain.toml) for the expected version).

```bash
tar -xzf paimon-rust-${RELEASE_VERSION}.tar.gz
cd paimon-rust-${RELEASE_VERSION}
```

Build the workspace:

```bash
cargo build --locked --workspace --release
```

### Build PyPaimon from the signed source

Check for both `paimon-python/` and `bindings/python/` in the archive.
Use Python 3.11+, Rust, a C/C++ toolchain, CMake and libclang.
Run from the extracted source root. Use a fresh directory for each build.

```bash
work=$(mktemp -d)
python3 -m venv "$work/build-env"
source "$work/build-env/bin/activate"
python -m pip install build tomli-w==1.2.0 maturin==1.14.1
python scripts/python_release_version.py --tag "$RC_TAG" --output "$work/native"
python scripts/python_release_version.py --tag "$RC_TAG" --legacy --output "$work/legacy"
python -m build --wheel --outdir "$work/local" "$work/legacy"
maturin build --locked -m "$work/native/bindings/python/Cargo.toml" --out "$work/local"
deactivate
```

Expect one `py3-none-any` wheel for Python 3.6–3.9 and one `cp310-abi3`
wheel for your platform. This is a local build check. A checkout without
Git metadata records `UNKNOWN` for the revision. The workflow builds optimized
wheels from Git with target-specific legal files and the exact commit.
Keep local builds separate from downloaded artifacts.

The ASF archive contains the full workspace. The smaller Python sdist
contains the binding's crate dependencies and retains the workspace lockfile.
When rebuilding the sdist, let pip use its default build so Cargo can prune
unused entries. Only the signed ASF source is submitted for the vote.

### Verify the workflow artifacts

From a clean checkout of the signed RC tag with Python 3.11+ and
cargo-about 0.9.1, download the artifacts from the **Release PyPaimon**
run for that tag. Set `RUN_ID` to the numeric Actions run ID. Check its
commit against the vote before running the verifier.

```bash
git tag -v "$RC_TAG"
git switch --detach "$RC_TAG"
test "$(gh run view "$RUN_ID" --json headSha --jq .headSha)" = "$(git rev-parse HEAD)" || exit 1
artifacts=$(mktemp -d)
gh run download "$RUN_ID" --pattern 'wheels-*' --dir "$artifacts"
cargo fetch --locked
python3 scripts/release_licenses.py --generate-python-reports bindings/python/licenses
python3 scripts/verify_python_wheels.py --tag "$RC_TAG" "$artifacts"/wheels-*
```

Expect seven files covering the sdist, the legacy wheel and every
[native platform](creating-a-release.md#automated-publishing). Reserve
`--allow-partial` for checking a single build job. With `--tag`, the verifier
checks the version and the embedded commit in every file against the
current checkout. Repeat the check on the published wheels.

## Verifying LICENSE and NOTICE

Unzip the source release archive and verify that:

1. The **LICENSE** and **NOTICE** files in the root directory are correct and refer to dependencies in the source release.
2. All files that need it have ASF license headers.
3. All dependencies have been checked for their license and the license is ASL 2.0 compatible ([ASF third-party license policy](http://www.apache.org/legal/resolved.html#category-x)).
4. Compatible non-ASL 2.0 licenses are documented (e.g. in NOTICE or in dependency audit files such as `DEPENDENCIES*.tsv`).

The project uses [cargo-deny](https://embarkstudios.github.io/cargo-deny/) for license checks; see [Creating a Release](creating-a-release.md) for how the dependency list is generated before a release.

## Testing Features

For any user-facing feature included in a release, we aim to ensure it is functional, usable, and well-documented. Release managers may create testing issues that outline key scenarios to validate; these are open to all community members.

### Test the published Python wheels

Run outside the source tree in a clean Python 3.10+ environment. Set
`RC_COMMIT` to the full commit ID of the verified tag, obtained with
`git rev-parse "${RC_TAG}^{commit}"` in the checkout. Use a new download
directory for each interpreter. Fetch only the exact PyPaimon wheel from
[TestPyPI](https://packaging.python.org/en/latest/guides/using-testpypi/).
Resolve its dependencies from PyPI.

```bash
wheel_dir=$(mktemp -d)
python -m pip download --no-deps --only-binary=:all: -d "$wheel_dir" \
  --index-url https://test.pypi.org/simple/ "pypaimon==${PY_VERSION}"
python -m pip install --index-url https://pypi.org/simple/ "$wheel_dir"/pypaimon-*.whl
python -m pip check
python - "$PY_VERSION" "${RC_COMMIT:?set RC_COMMIT to the approved source commit}" <<'PY'
import sys
from pypaimon.build_info import full_version

assert full_version() == "python-{}-{}".format(sys.argv[1], sys.argv[2])
print(full_version())
PY
```

On Python 3.10+, verify the CLI, native import and a table write and read.

```bash
paimon --help
python - <<'PY'
import tempfile
import pypaimon_rust
from pypaimon import SQLContext

with tempfile.TemporaryDirectory() as warehouse:
    ctx = SQLContext()
    ctx.register_catalog("paimon", {"warehouse": warehouse})
    ctx.sql("CREATE TABLE paimon.default.probe (id INT)")
    ctx.sql("INSERT INTO paimon.default.probe VALUES (42)")
    assert ctx.sql("SELECT id FROM paimon.default.probe")[0].column(0).to_pylist() == [42]
PY
```

In a separate Python 3.6–3.9 environment, repeat the download, install
and version checks. Verify the pure Python path with the following command.

```bash
python -c 'import importlib.util; from pypaimon import *; assert CatalogFactory and Schema; assert importlib.util.find_spec("pypaimon_rust") is None'
```

After approval, repeat these checks with `PY_VERSION="$RELEASE_VERSION"`
and the PyPI index for both steps. Keep the same `RC_COMMIT`.

### Test the Rust and Go packages

For Rust, create a fresh consumer project using both crates at the same
RC tag. Compare the resolved Git revision in `Cargo.lock` with the vote.

```bash
cargo new --bin paimon-rc-check
(
  cd paimon-rc-check
  cargo add --git https://github.com/apache/paimon-rust.git --tag "$RC_TAG" paimon
  cargo add --git https://github.com/apache/paimon-rust.git --tag "$RC_TAG" paimon-datafusion
  cargo check
)
```

For Go v2, test the module from a fresh consumer project after the
`bindings/go/v${RELEASE_VERSION}-rc${RC_NUM}` tag appears.

```bash
(
  cd "$(mktemp -d)" || exit 1
  go mod init example.com/paimon-rc-check
  go get "github.com/apache/paimon-rust/bindings/go/v2@${RC_TAG}"
  cat > main.go <<'GO'
package main

import paimon "github.com/apache/paimon-rust/bindings/go/v2"

func main() {
    ctx, err := paimon.NewResourceContext(1024)
    if err != nil { panic(err) }
    ctx.Close()
}
GO
  go run .
)
```

Use the same `/v2` suffix in imports. See [Go Binding](../go-binding.md).

## Voting

Votes are cast by replying to the vote email on the dev mailing list with **+1**, **0**, or **-1**.

In addition to your vote, it is customary to state whether your vote is **binding** or **non-binding**. Only members of the PMC have formally binding votes. If unsure, you can state that your vote is non-binding. See [Apache Foundation Voting](https://www.apache.org/foundation/voting.html).

It is recommended to include a short list of what you verified (e.g. signatures, checksums, build, tests, LICENSE/NOTICE). This helps the community see what has been checked and what might still be missing.

**Checklist you can reference in your vote:**

- [ ] [Validating distributions](#validating-distributions)
- [ ] [Verifying signatures](#verifying-signatures)
- [ ] [Verifying checksums](#verifying-checksums)
- [ ] [Verifying build](#verifying-build)
- [ ] [Verifying LICENSE and NOTICE](#verifying-license-and-notice)
- [ ] [Testing features](#testing-features)
