function FS = get_fs()
%GET_FS Lee (y cachea) la estructura FS desde build/fs_data.mat.
%   La usan los bloques de Simulink, que llaman a las funciones sim_* solo con u.
%   Ejecuta "clear get_fs" para invalidar la cache tras regenerar fs_data.mat.
    persistent FS_cache
    if ~isempty(FS_cache), FS = FS_cache; return; end
    P = fs_paths();
    data_file = P.data_file;
    assert(isfile(data_file), 'FS:noData', ...
        'Falta %s. Ejecuta primero FS_Master.m (o run_complete_pipeline).', data_file);
    data = load(data_file, 'FS');
    FS = data.FS;
    FS_cache = FS;
end
