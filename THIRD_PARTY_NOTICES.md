# Third-party notices

`files` includes code and assets from the projects listed below. Each is
distributed under the MIT license, reproduced once here and covering all of
the copyright holders named in each section.

The MIT license text that follows applies to every component in this file:

```
MIT License

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Core engine and terminal layer (`src/`)

- Copyright (c) 2023 - sxyazi
- Copyright (c) 2025 - Michael Davis
- Copyright (c) 2026 - sxyazi

## Natural sort port (`src/files-shared/src/natsort.rs`)

- Copyright (c) 2023, sxyazi

## Bundled plugins (`plugins/`)

| Plugin | Copyright |
| --- | --- |
| `file-actions.files` | Copyright (c) 2024 BBOOXX |
| `gvfs.files` | Copyright (c) 2025 boydaihungst |
| `mount.files` | Copyright (c) 2023 yazi-rs |
| `no-status.files` | Copyright (c) 2025 boydaihungst |
| `ouch.files` | Copyright (c) 2024 ndtoan96 |
| `thumbnail.files` | Copyright (c) 2023 yazi-rs |
| `ucp.files` | Copyright (c) 2025 - boydaihungst |

## Syntax assets (`src/files-prebuilt/`)

Pre-built syntax definitions and the ANSI theme, MIT licensed.

## Vendored `ratatui-core` (`src/vendor/ratatui-core/`)

- Copyright (c) 2016-2022 Florian Dehau
- Copyright (c) 2023-2025 The Ratatui Developers

The vendored copy is pinned to the revision this UI is built and tested
against, so builds are reproducible without fetching it from a git remote.
