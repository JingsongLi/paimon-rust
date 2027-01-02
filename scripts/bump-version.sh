#!/usr/bin/env bash
# Licensed to the Apache Software Foundation (ASF) under one or more
# contributor license agreements.  See the NOTICE file distributed with
# this work for additional information regarding copyright ownership.
# The ASF licenses this file to you under the Apache License, Version 2.0
# (the "License"); you may not use this file except in compliance with
# the License.  You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
# Bump the workspace version and refresh locked release metadata.
# Run from repo root.
#
# Usage: ./scripts/bump-version.sh <current_version> <next_version>
#   e.g. ./scripts/bump-version.sh 0.1.0 0.2.0

set -e

if [ -z "$1" ] || [ -z "$2" ]; then
  echo "Usage: $0 <current_version> <next_version>"
  echo "  e.g. $0 0.1.0 0.2.0"
  exit 1
fi

FROM_VERSION="$1"
TO_VERSION="$2"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"
PYTHON="${PYTHON:-python3}"

if [ ! -f Cargo.toml ]; then
  echo "Cargo.toml not found. Run from repo root."
  exit 1
fi

# Keep published workspace dependencies on the same minor release line.
"${PYTHON}" - "${FROM_VERSION}" "${TO_VERSION}" <<'PY'
import sys
from pathlib import Path

current, target = sys.argv[1:]
manifest = Path("Cargo.toml")
text = manifest.read_text()
package = f'[workspace.package]\nversion = "{current}"'
if text.count(package) != 1:
    sys.exit(f"Expected workspace version {current}")
for requirement in (current, "~" + current):
    dependency = f'paimon = {{ version = "{requirement}",'
    if text.count(dependency) == 1:
        break
else:
    sys.exit(f"Expected paimon dependency on {current}")
text = text.replace(package, f'[workspace.package]\nversion = "{target}"')
manifest.write_text(text.replace(dependency, f'paimon = {{ version = "~{target}",'))
PY

cargo update -p paimon --precise "${TO_VERSION}"
PYTHONDONTWRITEBYTECODE=1 "${PYTHON}" scripts/dependencies.py generate
PYTHONDONTWRITEBYTECODE=1 "${PYTHON}" scripts/dependencies.py verify

echo "Bumped version from ${FROM_VERSION} to ${TO_VERSION}"
echo "Updated Cargo.toml, Cargo.lock, and dependency reports"
echo "Review with: git diff -- Cargo.toml Cargo.lock DEPENDENCIES.rust.tsv '**/DEPENDENCIES.rust.tsv'"
