function P = fs_paths()
%FS_PATHS Rutas del proyecto (raiz, carpeta de salida y archivos generados).
%   P = FS_PATHS() devuelve una estructura con:
%       P.root       raiz del repositorio
%       P.build      carpeta de archivos generados (build/, no versionada)
%       P.data_file  build/fs_data.mat (estructura FS compartida con Simulink)
%       P.model      nombre del modelo de Simulink ('FS_Simulink')
%       P.model_file build/FS_Simulink.slx
%   Las rutas no dependen de la carpeta actual de MATLAB.
    P.root       = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    P.build      = fullfile(P.root, 'build');
    P.data_file  = fullfile(P.build, 'fs_data.mat');
    P.model      = 'FS_Simulink';
    P.model_file = fullfile(P.build, [P.model '.slx']);
end
