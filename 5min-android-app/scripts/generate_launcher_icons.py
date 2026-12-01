#!/usr/bin/env python3
# Copyright 2026 学记宝 / heanbian
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
"""Generate Android brand / launcher assets via the shared five-end sync.

Source of truth: repo-root scripts/sync_brand_assets.py + brand_mark.py
Do not redraw the mark with system fonts — that drifted across app ends.
"""
from __future__ import annotations

import runpy
import sys
from pathlib import Path

SYNC = Path(__file__).resolve().parents[2] / "scripts" / "sync_brand_assets.py"
if not SYNC.is_file():
    sys.exit(f"missing {SYNC}")
runpy.run_path(str(SYNC), run_name="__main__")
