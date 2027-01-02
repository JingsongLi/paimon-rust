# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements.  See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership.  The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License.  You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied.  See the License for the
# specific language governing permissions and limitations
# under the License.

PYTHON ?= 3.11
export VIRTUAL_ENV := $(CURDIR)/.venv
export PATH := $(VIRTUAL_ENV)/bin:$(PATH)
SDK_TESTS ?= pypaimon/tests/nested_type_read_write_test.py pypaimon/tests/table_merge_into_test.py

.PHONY: install build test test-python test-native test-bindings test-rust

install: .venv/bin/python
	@.venv/bin/python -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else "Local native development requires Python 3.10+ in .venv")'
	@if uv pip show --python .venv/bin/python pypaimon-rust >/dev/null 2>&1; then \
		echo 'Remove the old binding first: uv pip uninstall --python .venv/bin/python pypaimon-rust'; exit 1; \
	fi
	uv pip install --python .venv/bin/python -e . --group local
	$(MAKE) build

.venv/bin/python:
	uv venv --python $(PYTHON) .venv

build:
	.venv/bin/maturin develop --uv --locked -m ../bindings/python/Cargo.toml

test: test-python test-native test-bindings

test-python test-native:
	PYPAIMON_TEST_EXECUTION=$(@:test-%=%) .venv/bin/python -m pytest $(SDK_TESTS)

test-bindings:
	.venv/bin/python -m pytest ../bindings/python/tests

test-rust:
	@test -x .venv/bin/python || { echo 'Run make install first'; exit 1; }
	PYO3_PYTHON="$(VIRTUAL_ENV)/bin/python" \
	PYTHONHOME="$$(.venv/bin/python -c 'import sys; print(sys.base_prefix)')" \
	PYTHONPATH="$$(.venv/bin/python -c 'import sysconfig; print(sysconfig.get_path("purelib"))')" \
	LD_LIBRARY_PATH="$$(.venv/bin/python -c 'import sysconfig; print(sysconfig.get_config_var("LIBDIR"))')$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}" \
	cargo test --locked -p pypaimon_rust --lib
