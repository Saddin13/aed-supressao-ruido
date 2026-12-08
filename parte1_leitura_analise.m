%% =======================================================================
%  AED - ECM1107 Sinais e Sistemas - PUC Goias
%  Supressao de ruido em audio com filtro analogico e filtro digital
%  -----------------------------------------------------------------------
%  Aluno: Vitor Saddi Ribeiro
%
%  PARTE 1 de 3 - Leitura e analise inicial
%    Leitura do audio ruidoso
%    Grafico do audio ruidoso no tempo e na frequencia
%    Analise do ruido (onde ele esta no espectro)
%
%  Roda no GNU Octave (pacote signal). Abra esta pasta no Octave e execute
%  parte1_leitura_analise. As partes 2 e 3 usam o que esta parte calcula.
%% =======================================================================

clear; close all; clc;

% No Octave as funcoes de filtros (butter, fir1, freqz...) ficam no pacote
% "signal", que precisa ser carregado.

if exist('OCTAVE_VERSION', 'builtin') ~= 0
  pkg load signal;
end

%% CONFIGURACAO ----------------------------------------------------------
% Gravei pelo celular, e mandei para o PC. O Octave nao le .m4a, entao o
% AudioCru.m4a foi convertido para WAV com o converter_para_wav.ps1
% (48 kHz, mono, 16 bits), gerando entrada.wav.

ARQUIVO_ENTRADA = 'entrada.wav';

POS_FIG   = [80 80 1000 760];   % posicao e tamanho das janelas [x y larg alt]
F_MAX_FFT = 5000;               % eixo de frequencia dos graficos da FFT (Hz):
                                % acima disso a gravacao quase nao tem energia
TOCAR_AUDIO = true;             % true = as partes 2 e 3 tocam antes/depois

% Trecho do audio (em segundos) que tem so ruido, sem fala. A fala comeca em
% ~0,7 s; os primeiros 0,1 s ficam de fora porque o celular ainda esta
% ajustando o ganho do microfone.

TRECHO_RUIDO = [0.1 0.7];
NFFT       = 8192;   % bloco do espectro medio: ~6 Hz de resolucao (ruido grave)
NFFT_ESPEC = 2048;   % bloco do espectrograma: ~43 ms, acompanha a fala

% Tons da ventoinha: alem do zumbido grave de 60 Hz, o ruido tem um TOM de
% frequencia fixa em ~352 Hz e nos multiplos dele (harmonicos), que a
% analise abaixo detecta. Sao esses tons, na faixa em que o ouvido e mais
% sensivel, que mais incomodam; as partes 2 e 3 os rejeitam com filtros
% rejeita-faixa.

TOM_F0         = 352.4;              % frequencia do tom fundamental (Hz)
TOM_HARMONICOS = [1 2 3 4 7 8 9];  % multiplos de TOM_F0 que tem energia
TOM_BANDA      = 0.05;             % largura de cada rejeita-faixa, em fracao da
                                   % frequencia central (0,05 = 5%)

%% LEITURA DO AUDIO RUIDOSO -------------------------------------------
% Um arquivo de audio digital e uma lista de numeros: cada um e a amplitude
% do som em um instante. A frequencia de amostragem fs diz quantas amostras
% existem por segundo.
%
% audioread normalmente faz essa leitura, mas o Controle Inteligente de
% Aplicativos do Windows bloqueia a biblioteca dele no Octave. Se isso
% acontecer, uso o ler_wav.m.

usar_wav_proprio = false;
try
  [x, fs] = audioread(ARQUIVO_ENTRADA);
catch err
  fprintf('audioread indisponivel -> usando ler_wav.m\n\n');
  usar_wav_proprio = true;
  [x, fs] = ler_wav(ARQUIVO_ENTRADA);
end

% Se fosse estereo (2 colunas), tiro a media para ter um sinal so.
if size(x, 2) > 1
  x = mean(x, 2);
end

N   = length(x);       % numero de amostras
dur = N / fs;          % duracao em segundos

fprintf('=== Audio de entrada: %s ===\n', ARQUIVO_ENTRADA);
fprintf('Frequencia de amostragem: %d Hz\n', fs);
fprintf('Duracao: %.2f s (%d amostras)\n', dur, N);
fprintf('Maior frequencia representavel (Nyquist = fs/2): %.0f Hz\n\n', fs / 2);

%% AUDIO RUIDOSO NO TEMPO E NA FREQUENCIA ------------------------------
fig_entrada = figure('Name', 'Audio ruidoso', 'Position', POS_FIG);
plotar_tempo_frequencia(x, fs, 'Audio ruidoso', [0.85 0.33 0.10], F_MAX_FFT);
print(fig_entrada, '01_audio_ruidoso.png', '-dpng', '-r150');

%% ANALISE DO RUIDO ----------------------------------------------------
% Para decidir onde cortar, comparei o espectro do audio inteiro (voz + ruido)
% com o espectro do trecho em que so existe ruido. Onde as duas
% curvas ficam juntas, o ruido domina; onde a do audio completo sobe acima
% da do ruido, esta a voz.

% Recorta o trecho de ruido: tempo (s) x fs = numero da amostra.
i_ini = round(TRECHO_RUIDO(1) * fs) + 1;
i_fim = round(TRECHO_RUIDO(2) * fs);
ruido = x(i_ini:i_fim);

% Espectro MEDIO: media das FFTs de todos os blocos (ver calcular_stft.m).
% Fica bem mais limpo que a FFT unica do audio todo. Trabalhei com POTENCIA
% (modulo ao quadrado), que e o que se soma de forma coerente.
[S_ruido, f_s] = calcular_stft(ruido, fs, NFFT);
[S_total, f_s] = calcular_stft(x, fs, NFFT);
P_ruido = mean(S_ruido .^ 2, 2);
P_total = mean(S_total .^ 2, 2);

fig_analise = figure('Name', 'Analise do ruido', 'Position', POS_FIG);

% Em cima: os dois espectros em dB (10*log10 da potencia). Eixo de
% frequencia logaritmico, como e padrao em audio: 20-200 Hz ocupa o mesmo
% espaco que 2-20 kHz, entao o ronco grave nao fica espremido no canto.
subplot(2, 1, 1);
h_esp = semilogx(f_s(2:end), 10 * log10(P_total(2:end) + eps), 'b', ...
                 f_s(2:end), 10 * log10(P_ruido(2:end) + eps), 'r');
grid on;
xlim([20 fs / 2]);
xlabel('Frequencia (Hz)');
ylabel('Potencia (dB)');
title('Espectro medio: audio completo x trecho so de ruido');

% Linhas pontilhadas nos tons da ventoinha (multiplos de TOM_F0): coincidem
% com os picos da curva vermelha.
hold on;
yl = ylim;
for q = 1:numel(TOM_HARMONICOS)
  h_tom = plot(TOM_F0 * TOM_HARMONICOS(q) * [1 1], yl, 'k:');
end
hold off;
ylim(yl);
legend([h_esp(1) h_esp(2) h_tom], 'Audio completo (voz + ruido)', ...
       'Trecho so de ruido', sprintf('Tons da ventoinha (multiplos de %.1f Hz)', TOM_F0));

% Embaixo: espectrograma. Tempo no eixo x, frequencia no y, cor = intensidade
% (dB). A fala aparece como manchas que comecam e terminam; um ruido
% constante aparece como faixa horizontal continua o audio inteiro.
subplot(2, 1, 2);
[S_espec, f_e, t_e] = calcular_stft(x, fs, NFFT_ESPEC);
S_db = 20 * log10(S_espec + eps);
imagesc(t_e, f_e, S_db);
axis xy;                          % frequencia crescendo para cima
ylim([0 min(8000, fs / 2)]);      % acima de 8 kHz nao ha quase nada
colorbar;
caxis([max(S_db(:)) - 80, max(S_db(:))]);   % mostra so os 80 dB de cima
xlabel('Tempo (s)');
ylabel('Frequencia (Hz)');
title('Espectrograma do audio ruidoso (dB)');

print(fig_analise, '02_analise_ruido.png', '-dpng', '-r150');

% Numeros que justificam a escolha do filtro.
% Frequencia do pico do ruido: os blocos de 8192 amostras so separam
% frequencias de ~6 em ~6 Hz. Para achar o zumbido com precisao usei UMA
% FFT do trecho de ruido inteiro (resolucao fs/length(ruido) ~ 1,7 Hz).
% Abaixo de 20 Hz nao e som audivel, entao essa faixa e ignorada.
R = abs(fft(ruido .* hanning(length(ruido))));
f_r = (0:length(R) - 1)' * fs / length(R);
R(f_r < 20 | f_r > fs / 2) = 0;
[~, i_pico] = max(R);
f_pico = f_r(i_pico);

% Que fracao da energia do ruido cai em cada faixa.
frac_abaixo_100 = 100 * sum(P_ruido(f_s < 100)) / sum(P_ruido);
frac_100_200    = 100 * sum(P_ruido(f_s >= 100 & f_s < 200)) / sum(P_ruido);
frac_voz        = 100 * sum(P_ruido(f_s >= 200 & f_s <= 3400)) / sum(P_ruido);
frac_acima_voz  = 100 * sum(P_ruido(f_s > 3400)) / sum(P_ruido);

fprintf('=== Analise do ruido (trecho %.2f s a %.2f s) ===\n', ...
        (i_ini - 1) / fs, i_fim / fs);
fprintf('Frequencia com mais energia no ruido: %.1f Hz\n', f_pico);
fprintf('Energia do ruido abaixo de 100 Hz:   %5.1f %%\n', frac_abaixo_100);
fprintf('Energia do ruido entre 100 e 200 Hz: %5.1f %%\n', frac_100_200);
fprintf('Energia do ruido entre 200 e 3400 Hz (faixa da voz): %5.1f %%\n', frac_voz);
fprintf('Energia do ruido acima de 3400 Hz:   %5.1f %%\n\n', frac_acima_voz);

% Ponderacao A: curva que imita a sensibilidade do ouvido. O ouvido quase
% nao escuta 60 Hz, mas e muito sensivel entre 1 e 4 kHz. Entao a energia
% "bruta" do ruido (acima, 72% abaixo de 200 Hz) engana: o que incomoda de
% verdade e o ruido PONDERADO. W_A e o peso de potencia de cada frequencia.
resp_A = @(f) (12194 ^ 2 * f .^ 4) ./ ((f .^ 2 + 20.6 ^ 2) .* ...
         sqrt((f .^ 2 + 107.7 ^ 2) .* (f .^ 2 + 737.9 ^ 2)) .* (f .^ 2 + 12194 ^ 2));
W_A = resp_A(f_s) .^ 2;
Pw_ruido = P_ruido .* W_A;
frac_perc_grave = 100 * sum(Pw_ruido(f_s < 200)) / sum(Pw_ruido);
frac_perc_meio  = 100 * sum(Pw_ruido(f_s >= 200 & f_s <= 3400)) / sum(Pw_ruido);
fprintf('Ruido como o ouvido percebe (ponderacao A):\n');
fprintf('  abaixo de 200 Hz:          %5.1f %%\n', frac_perc_grave);
fprintf('  entre 200 e 3400 Hz:       %5.1f %%\n\n', frac_perc_meio);

% Tons de frequencia fixa no trecho de ruido: picos que passam de 10 dB acima
% do "piso" (mediana movel de ~60 Hz do espectro da FFT unica de antes).
nr = length(ruido);
fh = f_r(1:floor(nr / 2));
R_db = 20 * log10(R(1:floor(nr / 2)) + eps);
exc = R_db - medfilt1(R_db, round(60 / (fs / nr)));
idx = find(exc > 10 & fh > 40 & fh < 4000);
fprintf('Tons detectados no ruido (Hz) e o multiplo de %.1f Hz que cada um e:\n', TOM_F0);
if ~isempty(idx)
  grupo = [1; find(diff(idx) > 3) + 1];
  for g = 1:numel(grupo)
    fim = numel(idx);
    if g < numel(grupo), fim = grupo(g + 1) - 1; end
    pico_grupo = idx(grupo(g):fim);          % indices (bins) deste grupo de picos
    [~, j] = max(exc(pico_grupo));           % o mais alto do grupo
    f_tom = fh(pico_grupo(j));
    k_tom = round(f_tom / TOM_F0);
    if k_tom >= 1 && abs(f_tom - k_tom * TOM_F0) < 0.015 * f_tom
      fprintf('  %7.1f Hz  -> %d x %.1f Hz\n', f_tom, k_tom, TOM_F0);
    else
      fprintf('  %7.1f Hz\n', f_tom);
    end
  end
end
fprintf('\n');

% Ferramentas de medida que as partes 2 e 3 usam para avaliar cada filtro:
%  - pot: potencia media de um sinal;
%  - pot_A: potencia ponderada A (como o ouvido percebe) de um sinal;
%  - faixa_voz: indices do espectro entre 300 e 3400 Hz (voz inteligivel).
pot = @(s) mean(s .^ 2);
pot_A = @(s) sum(mean(calcular_stft(s, fs, NFFT) .^ 2, 2) .* W_A);
faixa_voz = (f_s >= 300) & (f_s <= 3400);
