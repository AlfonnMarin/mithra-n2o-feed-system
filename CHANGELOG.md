# Registro de cambios

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/); versiones según [SemVer](https://semver.org/lang/es/).

## [3.2.0] — 2026-12-13

Reorganización del repositorio. El modelo físico y los resultados no cambian: la configuración por defecto reproduce exactamente los valores de referencia de la v3.1.

### Cambiado
- El script monolítico `FS_Master_Simulink_v3.m` se divide en módulos dentro de `src/` (termodinámica, componentes, bloques, núcleo, Simulink, GUI y gráficas). El nuevo punto de entrada es `FS_Master.m`.
- Las 18 funciones auxiliares ya no se escriben como texto en cada ejecución: son archivos `.m` normales y versionados que se pueden editar, depurar y consultar con `help`.
- La configuración por defecto pasa a `config/fs_default_config.m`.
- Los archivos generados (`fs_data.mat`, `FS_Simulink.slx`) se guardan en `build/` y no en la carpeta de trabajo. El simulador funciona desde cualquier carpeta actual.
- El modelo de Simulink configura su propio path al abrirse (`PreLoadFcn` → `fs_setup`), así que puede abrirse en otra sesión de MATLAB.
- `run_complete_pipeline` acepta opciones (`plot`, `open_model`, `to_workspace`) y devuelve los resultados y un resumen numérico (`out.summary`).

### Añadido
- `fs_setup.m`, `fs_paths.m` y `fs_version.m`.
- Pruebas automáticas (`tests/`, `run_tests.m`): regresión frente a la sección 8 del README, control de llenado, propiedades del N2O y coherencia MATLAB vs Simulink.
- Integración continua con GitHub Actions (MATLAB + Simulink).
- `CHANGELOG.md`, `CITATION.cff`, `.gitattributes`, `.editorconfig` y documentación técnica en `docs/`.

## [3.1] — 2026

Primera versión publicada: simulador integrado MATLAB/Simulink en un único script.
