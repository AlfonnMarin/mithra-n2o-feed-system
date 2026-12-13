%% FS_Master.m — Simulador del sistema de alimentacion de N2O (PARANOX Mk-1)
% Punto de entrada del proyecto. Ejecuta este script (Run o F5) desde cualquier carpeta.
%
% Modelo acoplado 0D/1D:
%   - Tanque bifasico saturado 0D [T, m_l, m_v] en recipiente de volumen fijo (50 L):
%     balances de masa, volumen y energia (independiente de la referencia de entalpia).
%   - Linea 1D cuasi-estacionaria con corriente S = [P, h, x, rho, mdot_cap_linea, mdot_cap_iny]:
%       (a) por defecto: liquido sin flashing en la linea; el flashing ocurre solo en el inyector.
%       (b) CFG.Model.line_flashing = true: flashing isoentalpico en equilibrio en la linea.
%   - Valvulas por Cv con limite de flujo critico IEC 60534 (FL).
%   - Colector PV-1 -> XV-1 con presion atrapada, venteo SV-2 y purga de N2 por SV-1.
%   - Placa inyectora: modelo de Dyer (SPI + HEM).
%   - Modelo de Simulink generado con LAS MISMAS funciones de bloque (src/blocks) y verificado
%     con sim() (con 'ode1' y el mismo dt, las curvas coinciden a nivel de redondeo).
%   - Ventana interactiva de edicion de parametros.
%
% Estructura del proyecto: ver README.md. Los parametros por defecto estan en
% config/fs_default_config.m; los cambios de un caso concreto se hacen en la seccion 1.
%
% Requiere MATLAB R2018b o superior. Simulink solo si BUILD_SIMULINK = true.

clear; clc; close all;
clear functions; %#ok<CLFUNC>  (vacia la cache de get_fs)

addpath(fileparts(mfilename('fullpath')));
fs_setup();

fprintf('========================================================================\n');
fprintf('  SISTEMA DE ALIMENTACION N2O - SIMULADOR INTEGRADO (v%s)\n', fs_version());
fprintf('========================================================================\n');
fprintf('[1/5] Construyendo estructura FS y tabla termodinamica de N2O...\n');

%% ========================================================================
%  1. CONFIGURACION DEL CASO
%  ========================================================================
CFG = fs_default_config();

% Cambios respecto a la configuracion por defecto (ejemplos):
% CFG.Tank.m_tot0_50        = 36.0;    % carga de N2O [kg]
% CFG.Inj.N_orif            = 15;      % numero de orificios del inyector
% CFG.Model.line_flashing   = true;    % modelo de linea (b)
% CFG.Num.slx_solver        = 'ode23t';

% --- Opciones de ejecucion ---
BUILD_SIMULINK = true;     % true: genera build/FS_Simulink.slx, lo simula con sim() y lo compara
OPEN_PARAM_GUI = true;     % true: abre la ventana interactiva de parametros

%% ========================================================================
%  2. EJECUCION
%  ========================================================================
pipe_info = run_complete_pipeline(CFG, BUILD_SIMULINK);

if OPEN_PARAM_GUI
    open_parameter_editor_gui(pipe_info.CFG, BUILD_SIMULINK, pipe_info.fill);
end
