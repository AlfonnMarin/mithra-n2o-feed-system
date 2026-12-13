function CFG = fs_default_config()
%FS_DEFAULT_CONFIG Configuracion por defecto del sistema de alimentacion de N2O (PARANOX Mk-1).
%   CFG = FS_DEFAULT_CONFIG() devuelve la estructura CFG, fuente unica de datos del simulador.
%   El resto del codigo lee estos valores a traves de la estructura derivada FS (build_fs_struct).
%
%   Para un caso distinto, no edites este archivo: parte de esta configuracion y cambia campos,
%   p. ej. en FS_Master.m o en tu propio script:
%       CFG = fs_default_config();
%       CFG.Inj.N_orif = 15;
%
%   Ver tambien: FS_Master, build_fs_struct, run_complete_pipeline.

    % --- Condiciones iniciales del tanque de N2O (botella comercial de 50 L) ---
    CFG.Tank.V_tank_L        = 50.0;       % Capacidad interna / volumen de agua [L]
    CFG.Tank.T0_C            = 25.0;       % Temperatura inicial del fluido [°C]
    CFG.Tank.m_tot0_50       = 35.0;       % Carga nominal botella 50 L [kg] (F = 0.70 kg/L -> camara de vapor real a 25 °C)
    CFG.Tank.m_tot0_3        = 3.0;        % Carga tanque pequeno de ensayo [kg] (opcional)
    CFG.Tank.ullage_min_frac = 0.03;       % Fraccion minima de volumen de vapor admitida / usada al ajustar [-]
    CFG.Tank.overfill_action = 'adjust';   % Si la carga llena el tanque de liquido: 'adjust' (reduce la carga) | 'block' (no simula)

    % --- Linea de alimentacion (tuberia 1/2" OD x 0.049" espesor; trazado GSE) ---
    CFG.Line.OD_in = 0.500;            % Diametro exterior [in]
    CFG.Line.tw_in = 0.049;            % Espesor de pared [in]
    CFG.Line.L1    = 1.20;             % Tramo 1: Tanque/TV -> PV-1 [m]
    CFG.Line.f1    = 0.022;            % Factor de friccion Darcy tramo 1 [-]
    CFG.Line.L2    = 1.50;             % Tramo 2: PV-1 -> Colector / XV-1 [m] (volumen atrapado = A*L2)
    CFG.Line.f2    = 0.022;            % Factor de friccion Darcy tramo 2 [-]
    CFG.Line.L3    = 0.80;             % Tramo 3: XV-1 + Latiguillo -> Inyector [m]
    CFG.Line.f3    = 0.032;            % Factor de friccion Darcy tramo 3 [-]

    % --- Valvulas (coeficientes Cv en gpm/psi^0.5) ---
    CFG.Valves.Cv_Manual      = 3.000;  % Valvula manual de tanque (TV)
    CFG.Valves.Cv_PV1         = 2.200;  % Valvula neumatica aislamiento principal (PV-1, NC)
    CFG.Valves.Cv_CV1         = 1.674;  % Antirretorno 1 tras PV-1 (CV-1)
    CFG.Valves.Cv_XV1         = 2.200;  % Valvula principal de descarga (XV-1, NC)
    CFG.Valves.Cv_CV2         = 1.674;  % Antirretorno 2 pre-inyector (CV-2)
    CFG.Valves.Cv_SV2         = 0.850;  % Solenoide venteo a atmosfera (SV-2, NO)
    CFG.Valves.Cv_SV1         = 0.550;  % Solenoide purga de N2 (SV-1, NC)
    CFG.Valves.tau_act        = 0.080;  % Tiempo caracteristico de apertura/cierre [s]
    CFG.Valves.gate_sharpness = 3.0;    % Ancho de la rampa sigmoide = tau_act / gate_sharpness [-]
    CFG.Valves.FL             = 0.88;   % Factor de recuperacion de presion de liquido (IEC 60534) -> flujo critico
    CFG.Valves.x_choke_gas    = 0.50;   % dP/P1 maximo en gas (N2 / vapor) antes de flujo critico [-]

    % --- Placa inyectora (A_inj calculada automaticamente desde N_orif y d_orif) ---
    CFG.Inj.Cd     = 0.80;             % Coeficiente de descarga de orificios [-]
    CFG.Inj.N_orif = 18;               % Numero de orificios nominal [-]
    CFG.Inj.d_orif = 1.0e-3;           % Diametro de cada orificio [m] (1.0 mm)

    % --- Barrido de dimensionado de orificios ---
    CFG.Sweep.mdot_obj = 0.400;        % Gasto masico objetivo de oxidante [kg/s] (400 g/s)
    CFG.Sweep.N_range  = 4:24;         % Rango de numero de orificios a evaluar

    % --- Camara de combustion, purga con N2 y secuencia temporal ---
    % Con encendido principal (apertura XV-1) en t = 15.0 s y combustion de 5.0 s:
    %   - Apertura anticipada PV-1 a t = 3.0 s (T - 12 s)
    %   - Pulso de cebado/bleed SV-2 (abre) entre t = 7.0 s y 8.5 s (T - 8 s a T - 6.5 s)
    %   - Ignitor a t = 14.0 s (T - 1.0 s)
    %   - Combustion estacionaria de t = 15.0 s a 20.0 s (T = 0 a T + 5.0 s)
    %   - Corte PV-1/XV-1 a t = 20.0 s, venteo SV-2 a t = 20.2 s y purga N2 de 24.0 a 32.0 s
    CFG.Chamber.Pc_nom         = 30.0e5;     % Presion nominal de camara [Pa] (30 bar)
    CFG.Chamber.P_atm          = 1.01325e5;  % Presion atmosferica [Pa]
    CFG.Chamber.t_Pc_delay_on  = 0.05;       % Retardo de subida de Pc tras abrir XV-1 [s]
    CFG.Chamber.t_Pc_delay_off = 0.02;       % Retardo de caida de Pc tras cerrar XV-1 [s]
    CFG.Purge.P_N2      = 8.0e5;       % Presion regulada de linea de purga N2 [Pa] (8 bar)
    CFG.Purge.T_N2      = 293.15;      % Temperatura del N2 de purga [K]
    CFG.Purge.R_N2      = 296.8;       % Constante del gas N2 [J/(kg K)]
    CFG.Seq.t_PV1_on    = 3.0;         % Apertura anticipada PV-1 [s]
    CFG.Seq.t_bleed_on  = 7.0;         % Inicio pulso cebado/bleed SV-2 [s]
    CFG.Seq.t_bleed_off = 8.5;         % Fin pulso cebado/bleed SV-2 [s]
    CFG.Seq.t_ign_on    = 14.0;        % Activacion ignitor [s]
    CFG.Seq.t_XV1_on    = 15.0;        % Apertura XV-1 / inicio combustion [s]
    CFG.Seq.t_XV1_off   = 20.0;        % Cierre XV-1 / fin combustion [s]
    CFG.Seq.t_PV1_off   = 20.0;        % Cierre PV-1 [s]
    CFG.Seq.t_SV2_vent  = 20.2;        % Apertura venteo SV-2 post-corte [s]
    CFG.Seq.t_purge_on  = 24.0;        % Inicio purga con N2 (SV-1 y XV-1 abiertas) [s]
    CFG.Seq.t_purge_off = 32.0;        % Fin purga con N2 y retorno a Fail-Safe [s]
    CFG.Seq.t_end       = 35.0;        % Duracion total de secuencia [s]
    CFG.Seq.dt          = 0.005;       % Paso temporal de integracion [s] (MATLAB y Simulink)

    % --- Hipotesis del modelo de linea ---
    CFG.Model.line_flashing = false;   % false: (a) liquido sin flashing en linea | true: (b) flashing en equilibrio

    % --- Parametros numericos (antes constantes ocultas en el codigo) ---
    CFG.Num.tau_mdot       = 0.015;    % Filtro de 1er orden que rompe el bucle algebraico mdot <-> perdidas [s]
    CFG.Num.tau_trap_track = 0.020;    % Seguimiento de P_colector por el estado P_atrapada con PV-1 abierta [s]
    CFG.Num.u_open         = 0.01;     % Umbral de apertura para considerar una valvula abierta [-]
    CFG.Num.N_hem          = 40;       % Puntos del barrido de presion para el gasto critico HEM [-]
    CFG.Num.dT_fd          = 1.0e-4;   % Paso de diferencias finitas en derivadas termodinamicas [K]
    CFG.Num.m_l_min        = 0.05;     % Masa liquida minima: por debajo se corta el flujo (tanque vacio) [kg]
    CFG.Num.dP_reg         = 5.0e3;    % Regularizacion de la ley de orificio cerca de dP = 0 [Pa]
    CFG.Num.dP_kappa_min   = 1.0e3;    % Denominador minimo en el kappa de Dyer [Pa]
    CFG.Num.beta_min       = 1.0e-8;   % Compresibilidad minima del contenido atrapado [1/Pa]
    CFG.Num.T_tab_min      = 185.0;    % Extremo inferior de la tabla de saturacion [K] (P_sat ~ 1.03 bar)
    CFG.Num.dT_tab_crit    = 0.6;      % Margen bajo T_crit para el extremo superior de la tabla [K]
    CFG.Num.N_tab          = 250;      % Puntos de la tabla de saturacion [-]
    CFG.Num.m_cap_inf      = 1.0e3;    % Valor "sin limite" del gasto maximo por flujo critico [kg/s]
    CFG.Num.slx_solver     = 'ode1';   % 'ode1' (paso fijo = dt -> coincidencia exacta) | 'ode23t' (paso variable)
    CFG.Num.slx_tol_rel    = 1.0e-6;   % Tolerancia relativa MATLAB vs Simulink con ode1 [-]
    CFG.Num.slx_tol_rel_var = 2.0e-2;  % Tolerancia relativa MATLAB vs Simulink con paso variable [-]

    % --- Post-proceso ---
    CFG.Post.t_settle    = 0.2;        % Margen tras abrir XV-1 antes de promediar [s]
    CFG.Post.t_nom_after = 2.25;       % Instante del punto nominal (perfil de presiones) tras abrir XV-1 [s]
end
