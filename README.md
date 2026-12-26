# repo-tools

Clone once and copy only what you need. No shared framework, global installer or submodule required.

```sh
git clone https://github.com/rahulroy-io/repo-tools.git
```

Start with [Pixi activation](env/pixi/README.md). Copy the script for your shell into your project root.

New managers belong under `env/<manager>/`, with standalone scripts, a `deactivate-<manager>` command, storage under `tools/<manager>/` and tests under `tests/env/`.

[MIT](LICENSE). Retain the license notice when redistributing code. Downloaded tools retain their own licenses.
