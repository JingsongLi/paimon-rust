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

# PyPaimon

PyPaimon is the Python API for Apache Paimon. It lets you manage catalogs,
read and write tables with Arrow or pandas, and work with text, vectors,
images and video.

## Installation

Starting with 2.2, install one distribution for the Python SDK and the native
runtime. Python 3.10+ wheels include both `pypaimon` and `pypaimon_rust`.
Python 3.6–3.9 use the pure Python wheel.

```sh
python -m pip install "pypaimon>=2.2"
paimon --help
```

When upgrading an environment that has `pypaimon-rust`, uninstall that old
distribution **before** installing the new PyPaimon wheel. Otherwise both
distributions own the same native module. If you removed it after upgrading,
reinstall PyPaimon with `--force-reinstall`. Remove `pypaimon-rust` from
your requirements and keep existing `import pypaimon_rust` statements.

On Python 3.10+, the optional `pypaimon[datafusion]` and `pypaimon[sql]`
extras install DataFusion 55.x to match the Rust catalog provider. Update
any DataFusion 54 pins when using these extras. The built-in `SQLContext`
is available in the base wheel.

## Development

Install [uv](https://docs.astral.sh/uv/getting-started/installation/), Make
and the Rust toolchain. From the root of [apache/paimon-rust](https://github.com/apache/paimon-rust),
run the following commands.

```sh
cd paimon-python
make install
make test
make test-rust
```

`make install` creates `.venv` with Python 3.11 by default and installs the
editable SDK and local Rust extension together. Native development requires
Python 3.10+. `make install PYTHON=3.10` selects the interpreter only when
creating the environment. If you previously installed the separate binding
in this environment, run `uv pip uninstall --python .venv/bin/python pypaimon-rust`
first so the old wheel cannot shadow local changes.
Run `make build` after changing Rust code. Python edits take effect immediately.

`make test` runs read/write and MERGE INTO tests with both SDK backends,
then runs the binding integration suite. To run one suite or select SDK tests,
use the targets below from `paimon-python`.

```sh
make test-python
make test-native SDK_TESTS=pypaimon/tests/table_merge_into_test.py
make test-bindings
make test-rust
```

The `local` group in [pyproject.toml](https://github.com/apache/paimon-rust/blob/main/paimon-python/pyproject.toml) reuses the SDK's SQL
and video extras. The full Linux integration suite also needs optional
dependencies such as Ray and Lumina. On Linux x86_64, add them with
`uv pip install -e . --group dev`. Use `--group torch` for the PyTorch tests.

### Test the distribution

The binding-only development project is private. The following commands
build a development version. For a tagged candidate, follow the
[release verification guide](https://github.com/apache/paimon-rust/blob/main/docs/rust/pages/release/verifying-a-release-candidate.md).

To test the combined package, start at the repository root with a separate
clean Python 3.11+ environment and a fresh output directory.

```sh
python -m pip install tomli-w
python scripts/python_release_version.py --output target/pypaimon
python -m pip install ./target/pypaimon/bindings/python
python -c 'import pypaimon, pypaimon_rust'
```

For Java interoperability on Linux x86_64, prepare a clean checkout of
`apache/paimon` at the revision in `.github/workflows/ci-python.yml` and
run the workflow's Maven build there. Set `PAIMON_DIR` to the absolute
path to that checkout. From the Rust repository root, activate the shared
environment and copy the tracked SDK files, keeping `.venv` in place.

```sh
source paimon-python/.venv/bin/activate
(cd paimon-python && uv pip install -e . --group dev)
git ls-files -z paimon-python | tar --null -T - -cf - | tar -xf - -C "${PAIMON_DIR:?}"
cd "$PAIMON_DIR"
bash paimon-python/dev/lint-python.sh -i mixed
```

## Documentation

Edit the [PyPaimon guides](https://github.com/apache/paimon-rust/tree/main/docs/pypaimon/pages) alongside SDK changes.
See [the preview instructions](https://github.com/apache/paimon-rust/blob/main/docs/README.md#preview-and-build) to build the shared site locally.

- [PyPaimon overview](https://paimon.apache.org/docs/master/pypaimon/)
- [Installation](https://paimon.apache.org/docs/master/pypaimon/installation/) and [quick start](https://paimon.apache.org/docs/master/pypaimon/quick-start/)
- [Python API](https://paimon.apache.org/docs/master/pypaimon/python-api/)
- [Multimodal API](https://paimon.apache.org/docs/master/pypaimon/multimodal-api/)
