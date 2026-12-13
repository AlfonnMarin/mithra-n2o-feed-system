function print_fill_report(fst)
%PRINT_FILL_REPORT Muestra en consola (en rojo) el aviso de llenado del tanque, si lo hay.
    switch fst.status
        case 'ok'
            return;
        case 'low_ullage'
            hdr = '  AVISO DE LLENADO';
        case 'adjusted'
            hdr = '  AVISO: TANQUE LLENO DE LIQUIDO -> CARGA AJUSTADA';
        otherwise
            hdr = '  ERROR: CARGA NO VALIDA -> SIMULACION BLOQUEADA';
    end
    bar_line = repmat('!', 1, 72);
    fprintf(2, '\n  %s\n%s\n', bar_line, hdr);
    fprintf(2, '  %s\n', strrep(fst.msg, char(10), [char(10) '  ']));
    fprintf(2, '  %s\n\n', bar_line);
end
