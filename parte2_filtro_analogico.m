%% =======================================================================
%  AED - ECM1107 Sinais e Sistemas - PUC Goias
%  Supressao de ruido em audio com filtro analogico e filtro digital
%  -----------------------------------------------------------------------
%  Aluno: Vitor Saddi Ribeiro
%
%  PARTE 2 de 3 - Filtro ANALOGICO
%    Projeto do filtro analogico (Butterworth) e suas respostas
%    Filtragem pelo filtro analogico (simulado no computador)
%    Graficos do audio filtrado e comparacao antes x depois
%    Reproducao do audio antes e depois da filtragem
%
%  O filtro e a CASCATA de dois tipos de Butterworth:
%    - um PASSA-ALTAS, contra o zumbido grave de 60 Hz;
%    - varios REJEITA-FAIXA (um por harmonico), contra o tom da ventoinha.
%
%  Precisa dos resultados da parte 1 (x, fs, P_total...). Se voce rodar so
%  esta parte, ela executa a parte 1 antes.
%% =======================================================================

if ~exist('P_total', 'var')
  parte1_leitura_analise;
end

%% CONFIGURACAO DO FILTRO ANALOGICO ---------------------------------------
% Passa-altas (a analise mostrou zumbido grave, com pico em 60 Hz):
%   ANA_TIPO : 'high' (passa-altas) ou 'low' (passa-baixas)
%   ANA_FP   : a partir daqui o filtro deve deixar passar (Hz)
%   ANA_FR   : daqui para baixo o filtro deve rejeitar (Hz)
%   ANA_RP   : perda maxima aceita na faixa de passagem (dB)
%   ANA_RS   : atenuacao minima exigida na faixa de rejeicao (dB)
ANA_TIPO = 'high';
ANA_FP   = 250;
ANA_FR   = 200;
ANA_RP   = 1;
ANA_RS   = 40;

% Rejeita-faixa nos tons da ventoinha (frequencias TOM_* da parte 1):
%   ANA_NOTCH_ORDEM : ordem de cada rejeita-faixa Butterworth (n = 2 da um
%                     filtro com 2*n = 4 polos). Maior = faixa rejeitada mais
%                     "reta", mas mais componentes.
ANA_NOTCH_ORDEM = 2;

%% PROJETO DO FILTRO ANALOGICO (BUTTERWORTH) ---------------------------
% Escolhi o Butterworth porque a resposta dele e "maximamente plana" na
% faixa de passagem: nao ondula, entao nao colore a voz. O preco e uma
% transicao mais lenta que a de um Chebyshev ou eliptico de mesma ordem.
%
% Um filtro analogico trabalha com frequencia angular em rad/s (w = 2*pi*f).
% A opcao 's' diz ao buttord/butter que o projeto e analogico (plano s).
%
% --- Passa-altas ---
% buttord acha a MENOR ordem n que cumpre as especificacoes:
%   - no maximo ANA_RP dB de perda a partir de ANA_FP;
%   - pelo menos ANA_RS dB de atenuacao de ANA_FR para baixo.
% e devolve wn_a, a frequencia de corte (-3 dB) correspondente.
wp = 2 * pi * ANA_FP;
wr = 2 * pi * ANA_FR;
[n_a, wn_a] = buttord(wp, wr, ANA_RP, ANA_RS, 's');

% butter devolve zeros (z), polos (p) e ganho (k) de
%   H(s) = k * prod(s - z) / prod(s - p)
% Uso zeros e polos em vez dos coeficientes do polinomio porque, com
% w ~ 1e3 rad/s e ordem alta, os coeficientes ficam enormes e imprecisos.
[z_hp, p_hp, k_hp] = butter(n_a, wn_a, ANA_TIPO, 's');

% Guardo cada secao (passa-altas e cada rejeita-faixa) separada, porque, na
% filtragem mais abaixo, cada uma e simulada com a pre-distorcao na PROPRIA
% frequencia.
sec_z = {z_hp(:)};
sec_p = {p_hp(:)};
sec_k = k_hp;
sec_f = wn_a / (2 * pi);          % frequencia de cada secao (Hz)

% --- Rejeita-faixa nos harmonicos do tom da ventoinha ---
% Cada tom vira uma faixa [f*(1 - B/2), f*(1 + B/2)] rejeitada; B = TOM_BANDA.
% O tom varia um pouco (a rotacao da ventoinha oscila ~1%), por isso a faixa
% nao e estreita demais. Como os filtros estao em CASCATA, as respostas se
% multiplicam: H(s) = H_passa-altas * H_rejeita1 * H_rejeita2 * ...
f_tons = TOM_F0 * TOM_HARMONICOS(:)';
for q = 1:numel(f_tons)
  banda = 2 * pi * f_tons(q) * [1 - TOM_BANDA / 2, 1 + TOM_BANDA / 2];
  [zq, pq, kq] = butter(ANA_NOTCH_ORDEM, banda, 'stop', 's');
  sec_z{end + 1} = zq(:);
  sec_p{end + 1} = pq(:);
  sec_k(end + 1) = kq;
  sec_f(end + 1) = f_tons(q);
end

% Filtro total: junto zeros e polos de todas as secoes.
z_a = vertcat(sec_z{:});
p_a = vertcat(sec_p{:});
k_a = prod(sec_k);

fprintf('=== Filtro analogico Butterworth ===\n');
fprintf('Passa-altas (%s): ordem %d (calculada pelo buttord), corte (-3 dB) em %.1f Hz\n', ...
        ANA_TIPO, n_a, wn_a / (2 * pi));
fprintf('Rejeita-faixa: %d filtros de ordem %d, banda de %.0f%% em %s Hz\n', ...
        numel(f_tons), ANA_NOTCH_ORDEM, 100 * TOM_BANDA, mat2str(round(f_tons)));
fprintf('Total: %d polos\n', length(p_a));
fprintf('Todos os polos no semiplano esquerdo (estavel)? %s\n\n', ...
        mat2str(all(real(p_a) < 0)));

% Resposta em frequencia H(jw), em pontos espacados em escala logaritmica de
% 10 Hz ate fs/2 (para o grafico em log). Calculo direto de zeros e polos:
%   |H| = |k| * prod|jw - z| / prod|jw - p|     fase = soma dos angulos
% Somo logaritmos em vez de multiplicar: com ~50 fatores, o produto direto
% e e o freqs (que usa polinomios) perdem precisao.
f_resp = logspace(log10(10), log10(fs / 2), 4000);
s_jw = 1j * 2 * pi * f_resp(:);
log_mod = sum(log(abs(s_jw - z_a.')), 2) - sum(log(abs(s_jw - p_a.')), 2) + log(abs(k_a));
fase_H  = sum(angle(s_jw - z_a.'), 2) - sum(angle(s_jw - p_a.'), 2) + angle(k_a);
H_a = exp(log_mod + 1j * fase_H);

% Resposta ao impulso h(t): H(s) = D + soma de r_i/(s - p_i) (fracoes
% parciais, polos simples), e cada parcela vira uma exponencial no tempo:
%   h(t) = D*delta(t) + soma de r_i * e^(p_i * t)
% O residuo e r_i = k * prod(p_i - z) / prod(p_i - outros polos). Os polos
% vem em pares complexos conjugados, entao a soma sai real.
r_a = zeros(size(p_a));
for i = 1:length(p_a)
  outros = p_a([1:i - 1, i + 1:end]);
  r_a(i) = k_a * prod(p_a(i) - z_a) / prod(p_a(i) - outros);
end
D_a = 0;
if length(z_a) == length(p_a)        % mesmo numero de zeros e polos: ha um impulso em t = 0
  D_a = k_a;
end
t_max = min(12 / min(abs(real(p_a))), 0.4);   % ~12 constantes de tempo do polo mais lento
t_h = linspace(0, t_max, 20000)';
h_a = real(exp(t_h * p_a.') * r_a);

%% FILTRAGEM PELO FILTRO ANALOGICO -------------------------------------
% O computador so tem amostras, entao simulo o circuito analogico pela
% transformada bilinear (ver transformada_bilinear.m). A pre-distorcao e feita
% em cada secao na frequencia dela (corte do passa-altas, centro de cada
% rejeita-faixa), para o filtro simulado cortar exatamente onde o analogico corta.
z_ad = []; p_ad = []; k_ad = 1;
for q = 1:numel(sec_z)
  [zq, pq, kq] = transformada_bilinear(sec_z{q}, sec_p{q}, sec_k(q), fs, sec_f(q));
  z_ad = [z_ad; zq];
  p_ad = [p_ad; pq];
  k_ad = k_ad * kq;
end

% Conferencia: resposta em frequencia do equivalente digital,
% H(e^jW) = k * prod(e^jW - z) / prod(e^jW - p). Tem que ficar em cima da
% curva do analogico no grafico.
e_jW = exp(1j * 2 * pi * f_resp(:) / fs);
H_ad = k_ad * prod(e_jW - z_ad.', 2) ./ prod(e_jW - p_ad.', 2);

% Aplico o filtro em secoes de segunda ordem (cascata de filtros pequenos).
% E matematicamente o mesmo filtro, mas bem mais estavel numericamente do
% que filter(b, a, x) com um polinomio de ordem alta.
[sos_a, g_a] = zp2sos(z_ad, p_ad, k_ad);
y_ana = g_a * sosfilt(sos_a, x);

% Grafico: modulo (dB), fase e resposta ao impulso.
fig_filtro_ana = figure('Name', 'Filtro analogico', 'Position', POS_FIG);

subplot(3, 1, 1);
semilogx(f_resp, 20 * log10(abs(H_a) + eps), 'b', ...
         f_resp, 20 * log10(abs(H_ad) + eps), 'r--');
hold on;
plot([ANA_FP ANA_FP], [-100 10], 'k:');   % bordas da especificacao do passa-altas
plot([ANA_FR ANA_FR], [-100 10], 'k:');
hold off;
grid on;
ylim([-100 5]);
xlim([10 fs / 2]);
xlabel('Frequencia (Hz)');
ylabel('|H| (dB)');
title(sprintf('Filtro analogico Butterworth: passa-altas ordem %d + %d rejeita-faixa - modulo', ...
              n_a, numel(f_tons)));
legend('Analogico H(j\omega)', 'Simulado (bilinear)', 'Location', 'southeast');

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
title(sprintf('Resposta ao impulso h(t) (+ impulso de area %.3g em t = 0)', D_a));

print(fig_filtro_ana, '03_filtro_analogico.png', '-dpng', '-r150');

%% AUDIO FILTRADO E COMPARACAO (ANALOGICO) -----------------------------
% Mesmo grafico de plotar_tempo_frequencia.m (tempo + FFT), agora para o audio filtrado.
fig_saida_ana = figure('Name', 'Audio filtrado - analogico', 'Position', POS_FIG);
plotar_tempo_frequencia(y_ana, fs, 'Filtrado (analogico Butterworth)', [0 0.5 0], F_MAX_FFT);
print(fig_saida_ana, '04_saida_analogico.png', '-dpng', '-r150');

% Comparacao: espectro medio antes x depois (mostra quanto o filtro derrubou
% em cada faixa) e, embaixo, um zoom na forma de onda de um trecho com fala.
P_ana = mean(calcular_stft(y_ana, fs, NFFT) .^ 2, 2);

fig_comp_ana = figure('Name', 'Comparacao - analogico', 'Position', POS_FIG);
subplot(2, 1, 1);
semilogx(f_s(2:end), 10 * log10(P_total(2:end) + eps), 'Color', [0.85 0.33 0.10]);
hold on;
semilogx(f_s(2:end), 10 * log10(P_ana(2:end) + eps), 'Color', [0 0.5 0]);
hold off;
grid on;
xlim([20 fs / 2]);
xlabel('Frequencia (Hz)');
ylabel('Potencia (dB)');
title('Espectro medio: antes x depois do filtro analogico');
legend('Original (ruidoso)', 'Filtro analogico', 'Location', 'northeast');

% Trecho de 50 ms no meio do audio (la tem fala), para ver de perto.
t = (0:N - 1)' / fs;
janela_zoom = (t >= dur / 2) & (t < dur / 2 + 0.05);
subplot(2, 1, 2);
plot(1000 * t(janela_zoom), x(janela_zoom), 'Color', [0.85 0.33 0.10]);
hold on;
plot(1000 * t(janela_zoom), y_ana(janela_zoom), 'Color', [0 0.5 0]);
hold off;
grid on;
xlabel('Tempo (ms)');
ylabel('Amplitude');
title('Zoom de 50 ms no meio do audio');
legend('Original', 'Analogico');

print(fig_comp_ana, '05_comparacao_analogico.png', '-dpng', '-r150');

% Tres medidas para avaliar o filtro:
%  - reducao do ruido: quanto a potencia do trecho SO de ruido caiu (dB).
%  - reducao PERCEBIDA: o mesmo, mas com a ponderacao A (como o ouvido
%    escuta). E a medida que mais se parece com "o ruido ficou menor?".
%  - voz preservada: quanto da potencia na faixa principal da voz
%    (300 a 3400 Hz) continua la depois do filtro (dB). O ideal e ~0 dB;
%    muito negativo significa que o filtro "comeu" a voz.
reducao_ana   = 10 * log10(pot(x(i_ini:i_fim))   / pot(y_ana(i_ini:i_fim)));
reducao_ana_A = 10 * log10(pot_A(x(i_ini:i_fim)) / pot_A(y_ana(i_ini:i_fim)));
voz_ana = 10 * log10(sum(P_ana(faixa_voz)) / sum(P_total(faixa_voz)));
fprintf('=== Resultado do filtro analogico ===\n');
fprintf('Reducao do ruido:                    %6.1f dB\n', reducao_ana);
fprintf('Reducao do ruido PERCEBIDA (ponder. A): %6.1f dB\n', reducao_ana_A);
fprintf('Voz preservada (300-3400 Hz):        %6.1f dB\n\n', voz_ana);

%% REPRODUCAO ANTES E DEPOIS -------------------------------------------
% Divido o audio por um fator para ele nao passar de +-1 (o que causaria
% corte/distorcao ao salvar e tocar). Aqui o fator e 1/0,99, ou seja, o
% volume cai apenas ~0,1 dB. Se o filtro criasse um pico maior que 1, o
% fator cresceria para trazer o pico de volta para 0,99.
escala = max([1, max(abs(x)), max(abs(y_ana))]) / 0.99;

if TOCAR_AUDIO
  sinais = {x, y_ana};
  nomes  = {'original (ruidoso)', 'filtro analogico'};
  for i = 1:numel(sinais)
    fprintf('Tocando: %s ...\n', nomes{i});
    try
      player = audioplayer(sinais{i} / escala, fs);
      playblocking(player);           % espera terminar antes de tocar o proximo
    catch err
      fprintf('Nao foi possivel tocar o audio: %s\n', err.message);
      break;
    end
    pause(0.5);
  end
  fprintf('\n');
end

%% GRAVACAO DO AUDIO FILTRADO ------------------------------------------
% Se a leitura precisou do plano B (ler_wav), a gravacao tambem usa o
% plano B (gravar_wav), porque o audiowrite tambem esta bloqueado.
arq_ana = 'saida_filtro_analogico.wav';
if usar_wav_proprio
  gravar_wav(arq_ana, y_ana / escala, fs);
else
  audiowrite(arq_ana, y_ana / escala, fs);
end
fprintf('Audio salvo: %s\n\n', arq_ana);
