function results = run_tests()
%RUN_TESTS Ejecuta la bateria de pruebas del simulador y muestra un resumen.
%   RESULTS = RUN_TESTS() ejecuta todas las clases de tests/. Las pruebas de Simulink se
%   omiten automaticamente si Simulink no esta instalado.
    root = fileparts(mfilename('fullpath'));
    addpath(root);
    fs_setup();
    results = runtests(fullfile(root, 'tests'));
    disp(table(results));
    assertSuccess(results);
end
