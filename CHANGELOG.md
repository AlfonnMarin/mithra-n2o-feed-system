# Changelog

Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow [SemVer](https://semver.org/).

## [3.2.1] — 2026-12-13

### Changed
- README and technical documentation translated into English. The Spanish versions are kept in `README.es.md` and `docs/es/`.

## [3.2.0] — 2026-12-13

Repository restructuring. The physical model and results are unchanged: the default configuration reproduces the v3.1 reference values exactly.

### Changed
- The monolithic `FS_Master_Simulink_v3.m` script is split into modules under `src/` (thermodynamics, components, blocks, core, Simulink, GUI and plotting). The new entry point is `FS_Master.m`.
- The 18 helper functions are no longer written out as text on every run: they are regular, version-controlled `.m` files that can be edited, debugged and queried with `help`.
- Default configuration moved to `config/fs_default_config.m`.
- Generated files (`fs_data.mat`, `FS_Simulink.slx`) are written to `build/` instead of the working folder. The simulator runs from any current folder.
- The Simulink model sets up its own path when opened (`PreLoadFcn` → `fs_setup`), so it can be opened in a new MATLAB session.
- `run_complete_pipeline` accepts options (`plot`, `open_model`, `to_workspace`) and returns the results and a numerical summary (`out.summary`).

### Added
- `fs_setup.m`, `fs_paths.m` and `fs_version.m`.
- Automated tests (`tests/`, `run_tests.m`): regression against section 8 of the README, tank fill control, N2O properties and MATLAB vs Simulink consistency.
- Continuous integration with GitHub Actions (MATLAB + Simulink).
- `CHANGELOG.md`, `CITATION.cff`, `.gitattributes`, `.editorconfig`, technical documentation in `docs/` and reference figures.

## [3.1] — 2026

First published version: integrated MATLAB/Simulink simulator in a single script.
