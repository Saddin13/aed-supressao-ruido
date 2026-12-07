%% =======================================================================
%  AED - ECM1107 Sinais e Sistemas - PUC Goias
%  Supressao de ruido em sinal de audio com filtro analogico e digital
%  -----------------------------------------------------------------------
%  Grupo: (nomes dos integrantes)
%
%  Roda no GNU Octave (com o pacote signal). Para rodar: abra esta pasta
%  no Octave e execute  supressao_ruido
%
%  Etapas do script:
%    0. Configuracao (arquivos e parametros dos filtros)
%    1. Leitura do audio ruidoso
%    2. Grafico do audio ruidoso no tempo e na frequencia
%    3. Analise do ruido (espectro do trecho so de ruido e espectrograma)
%    4. Projeto do filtro ANALOGICO (Butterworth) e suas respostas
%    5. Filtragem do audio pelo filtro analogico (simulado no computador)
%    6. Projeto do filtro DIGITAL (FIR por janelamento), respostas e filtragem
%    7. Graficos do audio filtrado e comparacao antes x depois
%    8. Reproducao do audio antes e depois da filtragem
%    9. Gravacao dos arquivos de audio filtrados e das figuras
%
%  Funcoes auxiliares (arquivos .m nesta mesma pasta):
%    plotar_tempo_frequencia.m  - grafico tempo + espectro (FFT)
%    calcular_stft.m            - espectrograma / espectro medio
%    transformada_bilinear.m    - converte o filtro analogico H(s) em H(z)
%    ler_wav.m / gravar_wav.m   - reserva caso audioread/audiowrite estejam
%                                 bloqueados pelo Windows
%% =======================================================================

clear; close all; clc;

% No Octave as funcoes de projeto de filtro (butter, buttord, fir1, freqs,
% zp2sos, sosfilt...) ficam no pacote "signal", que precisa ser carregado.
eh_octave = exist('OCTAVE_VERSION', 'builtin') ~= 0;
if eh_octave
  pkg load signal;
end

%% 0. CONFIGURACAO -------------------------------------------------------
% Todos os valores que o grupo pode querer ajustar ficam aqui em cima.
% Os valores de corte devem sair da analise da etapa 3: rode uma vez, veja
% em que frequencias o ruido esta e ajuste.

% Gravacao: voz ao lado de um ar-condicionado ligado (celular, 10,75 s).
% O original e audio/EstouFalandoDoLadoDoArcondicionado.m4a; o Octave nao
% le .m4a, entao ele foi convertido para WAV (48 kHz, mono, 16 bits) com
% o converter_para_wav.ps1.
ARQUIVO_ENTRADA = fullfile('audio', 'entrada.wav');   % audio ruidoso gravado
PASTA_SAIDA     = 'resultados';                       % saidas (wav e png)

% Trecho do audio (em segundos) que contem SO ruido, sem fala.
% Na gravacao a fala comeca em ~0,75 s; os primeiros 0,1 s sao descartados
% porque o celular ainda esta ajustando o ganho do microfone.
TRECHO_RUIDO = [0.1 0.7];

TOCAR_AUDIO    = true;    % reproduzir os audios antes/depois (etapa 8)
SALVAR_FIGURAS = true;    % salvar os graficos em PASTA_SAIDA
POS_FIG = [80 80 1000 760]; % posicao e tamanho das janelas [x y largura altura]
F_MAX_FFT = 5000;           % limite do eixo de frequencia nos graficos da FFT (Hz):
                            % acima disso a gravacao praticamente nao tem conteudo

% --- O que a analise (etapa 3) mostrou sobre o ruido --------------------
% O ruido do ar-condicionado e GRAVE: no trecho sem fala, cerca de 91% da
% energia fica abaixo de 200 Hz, com pico em 60 Hz (motor/compressor
% e rede eletrica de 60 Hz). Acima de 3400 Hz praticamente nao ha ruido
% (0,1%). Ja a voz que importa para entender as palavras fica entre
% ~300 e 3400 Hz, e o tom fundamental da voz entre ~85 e 255 Hz.
% Por isso os dois filtros sao PASSA-ALTAS: removem o ronco abaixo de
% ~100-200 Hz e deixam a voz passar. Um passa-baixas nao adiantaria nada
% aqui (testado: 0 dB de reducao).
%
% --- Filtro analogico: Butterworth -------------------------------------
% Passa sem perda (no maximo 1 dB) a partir de 250 Hz e atenua pelo menos
% 40 dB abaixo de 100 Hz, onde esta o pico do ruido. Subir o corte para
% 300 Hz so ganha ~0,8 dB a mais e comeca a tirar o grave da voz.
%   ANA_TIPO : 'low' (passa-baixas), 'high' (passa-altas),
%              'bandpass' (passa-faixa) ou 'stop' (rejeita-faixa)
%   ANA_FP   : borda da faixa de passagem em Hz  ([f1 f2] para faixa)
%   ANA_FR   : borda da faixa de rejeicao em Hz  ([f1 f2] para faixa)
%   ANA_RP   : ondulacao maxima aceita na faixa de passagem (dB)
%   ANA_RS   : atenuacao minima exigida na faixa de rejeicao (dB)
ANA_TIPO = 'high';
ANA_FP   = 250;
ANA_FR   = 100;
ANA_RP   = 1;
ANA_RS   = 40;

% --- Filtro digital: FIR por janelamento (fir1, janela de Hamming) ------
%   DIG_TIPO  : 'low', 'high', 'bandpass' ou 'stop'
%   DIG_FC    : frequencia(s) de corte em Hz ([f1 f2] para faixa)
%   DIG_ORDEM : ordem do filtro (numero de coeficientes = ordem + 1).
%               Quanto maior, mais estreita a transicao entre passar e
%               rejeitar (largura aprox. 3.3*fs/ordem Hz para Hamming),
%               mas maior o atraso. Use valor PAR.
% Passa-altas com corte em 200 Hz. Como o corte e em frequencia baixa e
% fs = 48 kHz, para a transicao ser estreita (~80 Hz) a ordem precisa ser
% alta: 3.3 * 48000 / 2000 = ~79 Hz. Atraso = 1000 amostras (~21 ms),
% compensado na etapa 6.
DIG_TIPO  = 'high';
DIG_FC    = 200;
DIG_ORDEM = 2000;

%% 1. LEITURA DO AUDIO RUIDOSO -------------------------------------------
if ~exist(ARQUIVO_ENTRADA, 'file')
  error(['Arquivo "%s" nao encontrado. Grave o audio ruidoso e salve ' ...
         'com esse nome (ou mude ARQUIVO_ENTRADA).'], ARQUIVO_ENTRADA);
end

% audioread devolve as amostras normalizadas entre -1 e 1 e a frequencia
% de amostragem fs (amostras por segundo).
% Em alguns Windows o Controle Inteligente de Aplicativos bloqueia a
% biblioteca do audioread no Octave; nesse caso usamos ler_wav.m, que faz
% a mesma leitura em codigo .m puro.
usar_wav_proprio = false;
try
  [x, fs] = audioread(ARQUIVO_ENTRADA);
catch err
  fprintf('audioread indisponivel (%s)\n-> usando ler_wav.m\n\n', err.message);
  usar_wav_proprio = true;
  [x, fs] = ler_wav(ARQUIVO_ENTRADA);
end

% Se a gravacao for estereo (duas colunas), faz a media dos canais para
% trabalhar com um unico sinal (mono).
if size(x, 2) > 1
  x = mean(x, 2);
end

N   = length(x);          % numero de amostras
dur = N / fs;             % duracao em segundos

if ~exist(PASTA_SAIDA, 'dir')
  mkdir(PASTA_SAIDA);
end

fprintf('=== Audio de entrada: %s ===\n', ARQUIVO_ENTRADA);
fprintf('Frequencia de amostragem: %d Hz\n', fs);
fprintf('Duracao: %.2f s (%d amostras)\n', dur, N);
fprintf('Maior frequencia representavel (Nyquist): %.0f Hz\n\n', fs / 2);

%% 2. AUDIO RUIDOSO NO TEMPO E NA FREQUENCIA ------------------------------
fig_entrada = figure('Name', 'Audio ruidoso', 'Position', POS_FIG);
plotar_tempo_frequencia(x, fs, 'Audio ruidoso', [0.85 0.33 0.10], F_MAX_FFT);

%% 3. ANALISE DO RUIDO ----------------------------------------------------
% Para decidir onde cortar, comparamos o espectro do audio inteiro (voz +
% ruido) com o espectro de um trecho em que so existe ruido. Onde as duas
% curvas ficam juntas, o ruido domina; onde o audio completo sobe acima da
% curva do ruido, esta a voz.
%
% Usamos o espectro MEDIO (media de varias FFTs curtas) em dB, que fica
% muito mais legivel que a FFT unica da etapa 2.

% Tamanho dos blocos da STFT. Ha um compromisso: blocos longos separam
% melhor as frequencias (resolucao fs/N Hz) mas borram o tempo.
NFFT       = 8192;   % espectro medio: ~6 Hz de resolucao a 48 kHz (o ruido e grave)
NFFT_ESPEC = 2048;   % espectrograma: ~43 ms por bloco, acompanha a fala

i_ini = max(1, round(TRECHO_RUIDO(1) * fs) + 1);
i_fim = min(N, round(TRECHO_RUIDO(2) * fs));
ruido = x(i_ini:i_fim);
if length(ruido) < NFFT
  error('TRECHO_RUIDO muito curto: precisa ter pelo menos %.3f s.', NFFT / fs);
end

[S_ruido, f_s] = calcular_stft(ruido, fs, NFFT);
[S_total, f_s] = calcular_stft(x, fs, NFFT);
P_ruido = mean(S_ruido .^ 2, 2);     % potencia media por frequencia
P_total = mean(S_total .^ 2, 2);

fig_analise = figure('Name', 'Analise do ruido', 'Position', POS_FIG);
subplot(2, 1, 1);
% Eixo de frequencia em escala logaritmica (padrao em audio): da o mesmo
% espaco para 20-200 Hz e para 2-20 kHz, entao o ronco grave aparece.
% O ponto de 0 Hz e pulado porque log(0) nao existe.
semilogx(f_s(2:end), 10 * log10(P_total(2:end) + eps), 'b', ...
         f_s(2:end), 10 * log10(P_ruido(2:end) + eps), 'r');
grid on;
xlim([20 fs / 2]);
xlabel('Frequencia (Hz)');
ylabel('Potencia (dB)');
title('Espectro medio: audio completo x trecho so de ruido');
legend('Audio completo (voz + ruido)', 'Trecho so de ruido');

% Espectrograma: tempo no eixo x, frequencia no eixo y, cor = intensidade.
% A fala aparece como manchas que comecam e terminam; ruido constante
% aparece como faixa horizontal continua ao longo de todo o audio.
subplot(2, 1, 2);
[S_espec, f_e, t_e] = calcular_stft(x, fs, NFFT_ESPEC);
S_db = 20 * log10(S_espec + eps);
imagesc(t_e, f_e, S_db);
axis xy;
ylim([0 min(8000, fs / 2)]);   % acima de 8 kHz a gravacao quase nao tem conteudo
colorbar;
caxis([max(S_db(:)) - 80, max(S_db(:))]);
xlabel('Tempo (s)');
ylabel('Frequencia (Hz)');
title('Espectrograma do audio ruidoso (dB)');

% Alguns numeros que ajudam a justificar a escolha do filtro.
%
% Frequencia do pico do ruido: os blocos de NFFT amostras so separam
% frequencias de fs/NFFT em fs/NFFT Hz (~6 Hz a 48 kHz). Para achar o
% zumbido com precisao usamos UMA FFT do trecho de ruido inteiro:
% resolucao de fs/length(ruido) Hz (~1,7 Hz para 0,6 s).
% Abaixo de 20 Hz nao e som audivel, entao essa faixa e ignorada.
R = abs(fft(ruido .* hanning(length(ruido))));
f_r = (0:length(R) - 1)' * fs / length(R);
R(f_r < 20 | f_r > fs / 2) = 0;
[~, i_pico] = max(R);
f_pico = f_r(i_pico);

frac_abaixo_100 = 100 * sum(P_ruido(f_s < 100)) / sum(P_ruido);
frac_100_200    = 100 * sum(P_ruido(f_s >= 100 & f_s < 200)) / sum(P_ruido);
frac_acima_voz  = 100 * sum(P_ruido(f_s > 3400)) / sum(P_ruido);
fprintf('=== Analise do ruido (trecho %.2f s a %.2f s) ===\n', ...
        (i_ini - 1) / fs, i_fim / fs);
fprintf('Frequencia com mais energia no ruido: %.1f Hz\n', f_pico);
fprintf('Energia do ruido abaixo de 100 Hz:   %5.1f %%\n', frac_abaixo_100);
fprintf('Energia do ruido entre 100 e 200 Hz: %5.1f %%\n', frac_100_200);
fprintf('Energia do ruido acima de 3400 Hz:   %5.1f %%\n\n', frac_acima_voz);

%% 4. PROJETO DO FILTRO ANALOGICO (BUTTERWORTH) ---------------------------
% O Butterworth tem resposta "maximamente plana" na faixa de passagem: nao
% ondula, entao nao colore a voz. O preco e uma transicao mais lenta que a
% de um Chebyshev ou eliptico da mesma ordem.
%
% Um filtro analogico trabalha com frequencias em rad/s (w = 2*pi*f). A
% opcao 's' diz ao buttord/butter que o projeto e analogico (plano s).
%
% buttord calcula a MENOR ordem n que atende as especificacoes:
%   - no maximo ANA_RP dB de perda ate ANA_FP;
%   - pelo menos ANA_RS dB de atenuacao a partir de ANA_FR.
% e devolve wn_a, a frequencia de corte (-3 dB) correspondente.

wp = 2 * pi * ANA_FP;
wr = 2 * pi * ANA_FR;
[n_a, wn_a] = buttord(wp, wr, ANA_RP, ANA_RS, 's');

% butter devolve os zeros (z_a), polos (p_a) e o ganho (k_a) de
%   H(s) = k_a * prod(s - z_a) / prod(s - p_a)
% Trabalhar com zeros/polos em vez dos coeficientes do polinomio evita
% problemas numericos: com w ~ 2e4 rad/s e ordem 8, os coeficientes do
% denominador chegam a ~1e34.
if strcmp(ANA_TIPO, 'bandpass')
  [z_a, p_a, k_a] = butter(n_a, wn_a, 's');
else
  [z_a, p_a, k_a] = butter(n_a, wn_a, ANA_TIPO, 's');
end
[b_a, a_a] = zp2tf(z_a, p_a, k_a);   % H(s) = B(s)/A(s), usado no freqs

fprintf('=== Filtro analogico Butterworth (%s) ===\n', ANA_TIPO);
fprintf('Ordem calculada pelo buttord: %d\n', n_a);
fprintf('Frequencia(s) de corte (-3 dB): %s Hz\n', mat2str(round(wn_a / (2 * pi))));
fprintf('Todos os polos no semiplano esquerdo (estavel)? %s\n\n', ...
        mat2str(all(real(p_a) < 0)));

% Resposta em frequencia: H(jw) avaliada com freqs de 10 Hz ate fs/2, em
% pontos espacados logaritmicamente (para o grafico em escala log).
f_resp = logspace(log10(10), log10(fs / 2), 4000);
H_a = freqs(b_a, a_a, 2 * pi * f_resp);

% Resposta ao impulso h(t) do filtro analogico, calculada pela expansao em
% fracoes parciais de H(s) (polos simples, como no Butterworth):
%   H(s) = D + soma_i  r_i / (s - p_i)   ->   h(t) = D*delta(t) + soma_i r_i*e^(p_i*t)
% com o residuo r_i = k * prod(p_i - z) / prod_{j ~= i}(p_i - p_j).
% Os polos vem em pares complexos conjugados, entao h(t) sai real.
r_a = zeros(size(p_a));
for i = 1:length(p_a)
  outros = p_a([1:i - 1, i + 1:end]);
  r_a(i) = k_a * prod(p_a(i) - z_a) / prod(p_a(i) - outros);
end
D_a = 0;
if length(z_a) == length(p_a)   % passa-altas / rejeita-faixa: ha um impulso em t = 0
  D_a = k_a;
end
t_max = 12 / min(abs(real(p_a)));          % ~12 constantes de tempo do polo mais lento
t_h = linspace(0, t_max, 3000)';
h_a = real(exp(t_h * p_a.') * r_a);        % soma de exponenciais complexas

%% 5. FILTRAGEM PELO FILTRO ANALOGICO -------------------------------------
% O computador so trabalha com amostras, entao o circuito analogico e
% simulado pela transformada bilinear (ver transformada_bilinear.m). A
% pre-distorcao e feita na frequencia de corte, para que o filtro
% simulado corte exatamente onde o analogico corta.
if numel(wn_a) == 2
  f0 = sqrt(wn_a(1) * wn_a(2)) / (2 * pi);   % centro geometrico da faixa
else
  f0 = wn_a / (2 * pi);
end
[z_ad, p_ad, k_ad] = transformada_bilinear(z_a, p_a, k_a, fs, f0);

% Para conferir a simulacao: resposta em frequencia do equivalente
% digital, H(e^jW) = k * prod(e^jW - z) / prod(e^jW - p), que deve ficar
% em cima da curva do analogico no grafico.
e_jW = exp(1j * 2 * pi * f_resp(:) / fs);
H_ad = k_ad * prod(e_jW - z_ad.', 2) ./ prod(e_jW - p_ad.', 2);

% Aplica o filtro em "secoes de segunda ordem" (cascata de filtros de
% ordem 2). E matematicamente o mesmo filtro, mas muito mais estavel
% numericamente do que usar filter(b, a, x) com um polinomio de ordem 8.
[sos_a, g_a] = zp2sos(z_ad, p_ad, k_ad);
y_ana = g_a * sosfilt(sos_a, x);

fig_filtro_ana = figure('Name', 'Filtro analogico', 'Position', POS_FIG);
subplot(3, 1, 1);
semilogx(f_resp, 20 * log10(abs(H_a) + eps), 'b', ...
         f_resp, 20 * log10(abs(H_ad) + eps), 'r--');
hold on;
plot([min(ANA_FP) min(ANA_FP)], [-100 10], 'k:');
plot([min(ANA_FR) min(ANA_FR)], [-100 10], 'k:');
if numel(ANA_FP) == 2
  plot([max(ANA_FP) max(ANA_FP)], [-100 10], 'k:');
  plot([max(ANA_FR) max(ANA_FR)], [-100 10], 'k:');
end
hold off;
grid on;
ylim([-100 5]);
xlim([10 fs / 2]);
xlabel('Frequencia (Hz)');
ylabel('|H| (dB)');
title(sprintf('Filtro analogico Butterworth ordem %d - modulo', n_a));
if strcmp(ANA_TIPO, 'high')
  canto_legenda = 'southeast';   % canto vazio do grafico de um passa-altas
else
  canto_legenda = 'southwest';
end
legend('Analogico H(j\omega)', 'Simulado (bilinear)', 'Location', canto_legenda);

subplot(3, 1, 2);
semilogx(f_resp, unwrap(angle(H_a)) * 180 / pi, 'b');
grid on;
xlim([10 fs / 2]);
xlabel('Frequencia (Hz)');
ylabel('Fase (graus)');
title('Filtro analogico - fase');

subplot(3, 1, 3);
plot(t_h * 1000, h_a, 'b');
grid on;
xlabel('Tempo (ms)');
ylabel('h(t)');
if D_a ~= 0
  title(sprintf('Resposta ao impulso h(t) (+ impulso de area %.3g em t = 0)', D_a));
else
  title('Filtro analogico - resposta ao impulso h(t)');
end

%% 6. PROJETO E APLICACAO DO FILTRO DIGITAL (FIR) -------------------------
% FIR (resposta finita ao impulso): a saida e uma media ponderada das
% ultimas DIG_ORDEM+1 amostras de entrada,
%   y[n] = soma_k b[k] * x[n - k]
% Os coeficientes b[k] SAO a resposta ao impulso h[n]. O fir1 projeta
% esses coeficientes pelo metodo da janela: pega a resposta ao impulso do
% filtro ideal (um sinc), corta em DIG_ORDEM+1 amostras e multiplica pela
% janela de Hamming para suavizar o corte.
%
% Vantagens: sempre estavel (nao tem realimentacao) e fase linear, ou
% seja, todas as frequencias atrasam o mesmo tempo e a forma da onda da
% voz nao e distorcida.
%
% No projeto digital as frequencias sao normalizadas pela de Nyquist
% (fs/2): 1 corresponde a fs/2.

wn_d = DIG_FC / (fs / 2);
if strcmp(DIG_TIPO, 'bandpass')
  b_d = fir1(DIG_ORDEM, wn_d);
else
  b_d = fir1(DIG_ORDEM, wn_d, DIG_TIPO);
end

% Resposta em frequencia H(e^jW) com freqz, nas mesmas frequencias (Hz)
% usadas no grafico do filtro analogico.
[H_d, f_d] = freqz(b_d, 1, f_resp, fs);

% Filtragem. Um FIR de fase linear atrasa o sinal em ORDEM/2 amostras;
% completamos o final com zeros e descartamos as primeiras ORDEM/2
% amostras da saida, para que o audio filtrado fique alinhado com o
% original.
atraso = DIG_ORDEM / 2;
y_tmp = filter(b_d, 1, [x; zeros(atraso, 1)]);
y_dig = y_tmp(atraso + 1:end);

fprintf('=== Filtro digital FIR (%s, janela de Hamming) ===\n', DIG_TIPO);
fprintf('Ordem: %d (%d coeficientes)\n', DIG_ORDEM, DIG_ORDEM + 1);
fprintf('Frequencia(s) de corte: %s Hz\n', mat2str(DIG_FC));
fprintf('Atraso de grupo compensado: %d amostras (%.1f ms)\n\n', ...
        atraso, 1000 * atraso / fs);

fig_filtro_dig = figure('Name', 'Filtro digital', 'Position', POS_FIG);
subplot(3, 1, 1);
semilogx(f_d, 20 * log10(abs(H_d) + eps), 'b');
grid on;
ylim([-100 5]);
xlim([10 fs / 2]);
xlabel('Frequencia (Hz)');
ylabel('|H| (dB)');
title(sprintf('Filtro digital FIR ordem %d - modulo', DIG_ORDEM));

subplot(3, 1, 2);
% Fase linear: H(e^jW) = A(W) * e^(-jW*ORDEM/2), ou seja, o filtro so
% atrasa o sinal em ORDEM/2 amostras. A fase bruta e uma reta enorme
% (~ -100 mil graus a 24 kHz) que nao da para ler; multiplicando por
% e^(+jW*ORDEM/2) tiramos esse atraso e sobra a fase de A(W): 0 grau na
% faixa de passagem (nenhuma distorcao de fase).
% Onde |H| < -40 dB o sinal ja foi praticamente zerado e a fase vira
% ruido numerico sem significado, entao esses pontos nao sao desenhados.
fase_sem_atraso = angle(H_d(:) .* exp(1j * 2 * pi * f_d(:) / fs * atraso));
fase_sem_atraso(20 * log10(abs(H_d(:)) + eps) < -40) = NaN;
semilogx(f_d, fase_sem_atraso * 180 / pi, 'b');
grid on;
xlim([10 fs / 2]);
ylim([-200 200]);
xlabel('Frequencia (Hz)');
ylabel('Fase (graus)');
title(sprintf('Filtro digital - fase descontado o atraso de %d amostras (%.1f ms)', atraso, 1000 * atraso / fs));

subplot(3, 1, 3);
n_h = (0:DIG_ORDEM)';
% Um passa-altas FIR e "impulso menos passa-baixas": por isso h[n] tem um
% pico perto de 1 no centro (n = ORDEM/2) e valores pequenos ao redor.
stem(1000 * n_h / fs, b_d, 'Marker', 'none');
grid on;
xlim([0 1000 * DIG_ORDEM / fs]);
xlabel('Tempo (ms)');
ylabel('h[n]');
title('Filtro digital - resposta ao impulso h[n] (coeficientes)');

%% 7. AUDIO FILTRADO E COMPARACAO -----------------------------------------
fig_saida_ana = figure('Name', 'Audio filtrado - analogico', 'Position', POS_FIG);
plotar_tempo_frequencia(y_ana, fs, 'Filtrado (analogico Butterworth)', [0 0.5 0], F_MAX_FFT);

fig_saida_dig = figure('Name', 'Audio filtrado - digital', 'Position', POS_FIG);
plotar_tempo_frequencia(y_dig, fs, 'Filtrado (digital FIR)', [0.49 0.18 0.56], F_MAX_FFT);

% Espectro medio dos tres sinais sobrepostos: mostra quanto cada filtro
% derrubou em cada faixa de frequencia.
P_ana = mean(calcular_stft(y_ana, fs, NFFT) .^ 2, 2);
P_dig = mean(calcular_stft(y_dig, fs, NFFT) .^ 2, 2);

fig_comparacao = figure('Name', 'Comparacao', 'Position', POS_FIG);
subplot(2, 1, 1);
semilogx(f_s(2:end), 10 * log10(P_total(2:end) + eps), 'Color', [0.85 0.33 0.10]);
hold on;
semilogx(f_s(2:end), 10 * log10(P_ana(2:end) + eps), 'Color', [0 0.5 0]);
semilogx(f_s(2:end), 10 * log10(P_dig(2:end) + eps), 'Color', [0.49 0.18 0.56]);
hold off;
grid on;
xlim([20 fs / 2]);
xlabel('Frequencia (Hz)');
ylabel('Potencia (dB)');
title('Espectro medio: antes x depois');
legend('Original (ruidoso)', 'Filtro analogico', 'Filtro digital', 'Location', 'southwest');

% Trecho de 50 ms no meio do audio, para ver a forma de onda de perto.
t = (0:N - 1)' / fs;
janela_zoom = (t >= dur / 2) & (t < dur / 2 + 0.05);
subplot(2, 1, 2);
plot(1000 * t(janela_zoom), x(janela_zoom), 'Color', [0.85 0.33 0.10]);
hold on;
plot(1000 * t(janela_zoom), y_ana(janela_zoom), 'Color', [0 0.5 0]);
plot(1000 * t(janela_zoom), y_dig(janela_zoom), 'Color', [0.49 0.18 0.56]);
hold off;
grid on;
xlabel('Tempo (ms)');
ylabel('Amplitude');
title('Zoom de 50 ms no meio do audio');
legend('Original', 'Analogico', 'Digital');

% Duas medidas para avaliar cada filtro:
%  - reducao do ruido: quanto a potencia do trecho SO de ruido caiu (dB).
%    Quanto maior, melhor.
%  - voz preservada: quanto da potencia na faixa principal da voz
%    (300 a 3400 Hz) continua la depois do filtro (dB). O ideal e ficar
%    perto de 0 dB; muito negativo significa que o filtro "comeu" a voz.
pot = @(s) mean(s .^ 2);
faixa_voz = (f_s >= 300) & (f_s <= 3400);
voz_preservada = @(P) 10 * log10(sum(P(faixa_voz)) / sum(P_total(faixa_voz)));
fprintf('=== Resultados ===\n');
fprintf('                 Reducao do ruido   Voz preservada (300-3400 Hz)\n');
fprintf('Filtro analogico     %6.1f dB          %6.1f dB\n', ...
        10 * log10(pot(x(i_ini:i_fim)) / pot(y_ana(i_ini:i_fim))), voz_preservada(P_ana));
fprintf('Filtro digital       %6.1f dB          %6.1f dB\n\n', ...
        10 * log10(pot(x(i_ini:i_fim)) / pot(y_dig(i_ini:i_fim))), voz_preservada(P_dig));

%% 8. REPRODUCAO ANTES E DEPOIS -------------------------------------------
% Um mesmo fator de escala para os tres sinais: assim nenhum passa de
% +-1 (o que causaria corte/distorcao) e a comparacao de volume e justa.
escala = max([1, max(abs(x)), max(abs(y_ana)), max(abs(y_dig))]) / 0.99;

if TOCAR_AUDIO
  sinais = {x, y_ana, y_dig};
  nomes  = {'original (ruidoso)', 'filtro analogico', 'filtro digital'};
  for i = 1:numel(sinais)
    fprintf('Tocando: %s ...\n', nomes{i});
    try
      player = audioplayer(sinais{i} / escala, fs);
      playblocking(player);           % espera terminar antes do proximo
    catch err
      fprintf('Nao foi possivel tocar o audio: %s\n', err.message);
      break;
    end
    pause(0.5);
  end
  fprintf('\n');
end

%% 9. GRAVACAO DOS RESULTADOS ---------------------------------------------
arq_ana = fullfile(PASTA_SAIDA, 'saida_filtro_analogico.wav');
arq_dig = fullfile(PASTA_SAIDA, 'saida_filtro_digital.wav');
if usar_wav_proprio
  gravar_wav(arq_ana, y_ana / escala, fs);
  gravar_wav(arq_dig, y_dig / escala, fs);
else
  audiowrite(arq_ana, y_ana / escala, fs);
  audiowrite(arq_dig, y_dig / escala, fs);
end
fprintf('Audio salvo: %s\n', arq_ana);
fprintf('Audio salvo: %s\n', arq_dig);

if SALVAR_FIGURAS
  figuras = {fig_entrada, '01_audio_ruidoso'; ...
             fig_analise, '02_analise_ruido'; ...
             fig_filtro_ana, '03_filtro_analogico'; ...
             fig_filtro_dig, '04_filtro_digital'; ...
             fig_saida_ana, '05_saida_analogico'; ...
             fig_saida_dig, '06_saida_digital'; ...
             fig_comparacao, '07_comparacao'};
  for i = 1:size(figuras, 1)
    arq = fullfile(PASTA_SAIDA, [figuras{i, 2} '.png']);
    print(figuras{i, 1}, arq, '-dpng', '-r150');
    fprintf('Figura salva: %s\n', arq);
  end
end

fprintf('\nConcluido.\n');
