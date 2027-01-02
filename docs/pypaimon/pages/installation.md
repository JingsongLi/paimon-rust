---
title: "Installation"
description: "Install PyPaimon, select optional dependencies, or build the Python package from this source checkout."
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

# Installation

Use Python 3.10 or newer for the examples in these guides. From 2.2 onwards,
the `pypaimon` wheel includes the Rust extension, which is the default backend.
Python 3.6–3.9 use a pure Python wheel under the same package name.

## Upgrade from an earlier release

If you installed `pypaimon-rust`, remove it from your requirements and
uninstall it **before** upgrading PyPaimon. The two distributions share
files. Keep existing `import pypaimon_rust` statements on Python 3.10+.

```shell
python -m pip uninstall pypaimon-rust
python -m pip install --upgrade "pypaimon>=2.2"
```

If you uninstalled the old distribution after upgrading, reinstall
`pypaimon` with `--force-reinstall` to restore the extension.
For `pypaimon[datafusion]` or `pypaimon[sql]`, update DataFusion 54
pins to 55.x on Python 3.10+. The base package already includes
`SQLContext` and the SQL CLI on these interpreters.

## Install the package

On macOS or Linux, create a virtual environment and install PyPaimon.

```shell
python3 -m venv .venv
source .venv/bin/activate
python -m pip install "pypaimon>=2.2"
python -m pip check
```

On Windows, activate the environment with `.venv\Scripts\activate` instead.

The package includes the core catalog, table, Arrow, and pandas APIs, as well as
the `paimon` command. Core table reads and writes do not require a JVM or a
running Flink or Spark cluster.

## Optional dependencies

Install the extras needed by your workload. Quote package names containing
brackets so shells such as zsh do not interpret them as filename patterns.

| Workload | Install |
| --- | --- |
| Python DataFusion 55.x `SessionContext` | `python -m pip install 'pypaimon[datafusion]'` |
| Distributed Ray processing | `python -m pip install 'pypaimon[ray]'` |
| Daft DataFrames | `python -m pip install 'pypaimon[daft]'` |
| PyTorch datasets | `python -m pip install 'pypaimon[torch]'` |
| HDF5 import | `python -m pip install 'pypaimon[hdf5]'` |
| ROSBag import | `python -m pip install 'pypaimon[rosbag]'` |
| LeRobot datasets | `python -m pip install 'pypaimon[lerobot]'` |
| Lance dataset export | `python -m pip install 'pypaimon[lance]'` |

You can install several extras together.

```shell
python -m pip install 'pypaimon[daft,ray]'
```

The Rust backend includes HDFS and ViewFS support, vector and full-text indexes,
and SQL queries. For OSS access options, see [Catalogs and Tables](./catalogs)
and [PyJindoSDK](./pyjindosdk-support).

## Install from source

The [PyPaimon SDK](https://github.com/apache/paimon-rust/tree/main/paimon-python)
and its Rust extension live in the same repository. To build a local package,
use Python 3.11 or newer with Rust and the native build dependencies installed.
An untagged build uses the SDK development version. To check an RC or final
release, use the [release verification instructions](../rust/release/verifying-a-release-candidate.md).

```shell
git clone https://github.com/apache/paimon-rust.git
cd paimon-rust
python -m pip install tomli-w
python scripts/python_release_version.py --output target/pypaimon
python -m pip install ./target/pypaimon/bindings/python
```

Use a new output directory for each build. For development, run
`make -C paimon-python install` and `make -C paimon-python test`
from the repository root with uv and Make available. See the
[contributor instructions](https://github.com/apache/paimon-rust/blob/main/paimon-python/README.md)
for editable installs and Java interoperability tests.

## Optional OSS C++ backend

Native reads, writes and commits share the same OSS backend and credentials.
OpenDAL's built-in OSS service is the default (`fs.oss.impl=legacy`).
Set `fs.oss.impl=jindo` or `fs.oss.impl=cpp` to select an SDK.

The C++ backend requires a `pypaimon` build with `storage-oss-cpp`
and bridge discovery, plus `pypaimon_oss_cpp` on each worker. Writes need
the ABI v3 bridge. ABI v2 supports reads only. Set
`fs.oss.cpp.library.path` only for a manually installed bridge. Use `spawn`
for workers.

## Verify the installation

```shell
python -c "from pypaimon import CatalogFactory, Schema; print('PyPaimon is ready')"
```

On Python 3.10+, also check the native SQL context and CLI.

```shell
python -c "from pypaimon import SQLContext; print(SQLContext())"
paimon --help
```

Continue with the [Quick Start](./quick-start). Install compute or media extras
in the worker environment as well when running distributed jobs.
