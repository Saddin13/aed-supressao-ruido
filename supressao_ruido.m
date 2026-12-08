%% =======================================================================
%  AED - ECM1107 Sinais e Sistemas - PUC Goias
%  Supressao de ruido em audio com filtro analogico e filtro digital
%  -----------------------------------------------------------------------
%  Aluno: Vitor Saddi Ribeiro
%
%  Este script roda o trabalho inteiro, chamando as 3 partes em ordem:
%    parte1_leitura_analise  : leitura, graficos e analise do ruido
%    parte2_filtro_analogico : filtro analogico (Butterworth) e audio filtrado
%    parte3_filtro_digital   : filtro digital (FIR) e audio filtrado
%  Cada parte tambem pode ser executada sozinha.
%
%  Funcoes auxiliares (mesma pasta): plotar_tempo_frequencia.m,
%  calcular_stft.m, transformada_bilinear.m, ler_wav.m, gravar_wav.m
%
%  Roda no GNU Octave (pacote signal). Abra esta pasta no Octave e execute
%  supressao_ruido.
%% =======================================================================

parte1_leitura_analise;
parte2_filtro_analogico;
parte3_filtro_digital;

fprintf('Concluido.\n');
