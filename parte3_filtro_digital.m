%% =======================================================================
%  AED - ECM1107 Sinais e Sistemas - PUC Goias
%  Supressao de ruido em audio com filtro analogico e filtro digital
%  -----------------------------------------------------------------------
%  Aluno: Vitor Saddi Ribeiro
%
%  PARTE 3 de 3 - Filtro DIGITAL
%    Projeto, respostas e filtragem do filtro digital (FIR)
%    Graficos do audio filtrado e comparacao antes x depois
%    Reproducao do audio antes e depois da filtragem
%    Gravacao do audio filtrado (saida_filtro_digital.wav)
%
%  O filtro e UM FIR, so com as faixas rejeitadas:
%    - tudo abaixo de DIG_FC (zumbido grave de 60 Hz);
%    - uma faixa estreita em cada harmonico do tom da ventoinha.
%
%  Precisa dos resultados da parte 1 (x, fs, P_total...). Se voce rodar so
%  esta parte, ela executa a parte 1 antes.
%% =======================================================================

if ~exist('P_total', 'var')
  parte1_leitura_analise;
end

%% CONFIGURACAO DO FILTRO DIGITAL -----------------------------------------
%   DIG_FC    : abaixo dessa frequencia o filtro rejeita (passa-altas), em Hz
%   DIG_ORDEM : ordem do filtro (numero de coeficientes = ordem + 1). Use valor
%               PAR. Quanto maior, mais estreita a transicao entre rejeitar e
%               passar (largura ~ 3.3*fs/ordem Hz com a janela de Hamming),
%               mas maior o atraso (ordem/2 amostras). Precisa ser alta
%               porque as faixas rejeitadas do tom da ventoinha sao estreitas
%               (~18 Hz em 352 Hz): com ordem 8000 a transicao e de ~20 Hz.
% As frequencias dos tons (TOM_*) vem da parte 1.
DIG_FC    = 200;
DIG_ORDEM = 8000;

%% PROJETO E APLICACAO DO FILTRO DIGITAL (FIR) -------------------------
% FIR (resposta finita ao impulso): cada amostra da saida e uma media
% ponderada das ultimas DIG_ORDEM+1 amostras da entrada,
%   y[n] = soma de b[k] * x[n - k]
% Os coeficientes b[k] SAO a resposta ao impulso h[n]. O fir1 calcula esses
% coeficientes pelo metodo da janela: pega a resposta ao impulso do filtro
% ideal (somas de sinc), corta em DIG_ORDEM+1 pontos e multiplica pela
% janela de Hamming para suavizar o corte.
%
% Por que FIR: nao tem realimentacao, entao e sempre estavel; e tem FASE
% LINEAR, ou seja, todas as frequencias atrasam o mesmo tempo e a forma de
% onda da voz nao e distorcida.
%
% No projeto digital a frequencia e normalizada por fs/2 (Nyquist): 1 = fs/2.
%
% Varias faixas num FIR so: dou ao fir1 a lista de bordas, e com a opcao
% 'DC-0' a primeira faixa (de 0 Hz ate a primeira borda) e REJEITADA, a
% seguinte e passada, a seguinte rejeitada, e assim por diante:
%   0 ... DIG_FC            rejeitada (zumbido grave)
%   DIG_FC ... 1o tom       passada
%   faixa do 1o tom         rejeitada
%   ... e assim ate a ultima faixa, que passa ate fs/2.
f_tons = TOM_F0 * TOM_HARMONICOS(:)';
bordas = DIG_FC;
for q = 1:numel(f_tons)
  bordas = [bordas, f_tons(q) * (1 - TOM_BANDA / 2), f_tons(q) * (1 + TOM_BANDA / 2)];
end
b_d = fir1(DIG_ORDEM, bordas / (fs / 2), 'DC-0');

% Resposta em frequencia H(e^jW) com freqz, em pontos espacados em escala
% logaritmica de 10 Hz ate fs/2 (para o grafico em log).
f_resp = logspace(log10(10), log10(fs / 2), 4000);
[H_d, f_d] = freqz(b_d, 1, f_resp, fs);

% Filtragem. Um FIR de fase linear atrasa o sinal em ORDEM/2 amostras.
% Completo o final com zeros e descarto as primeiras ORDEM/2 amostras da
% saida, para o audio filtrado ficar alinhado com o original.
% Uso fftfilt no lugar de filter: faz a mesma conta (convolucao com b_d),
% mas pela FFT, que e muito mais rapida com 8001 coeficientes.
atraso = DIG_ORDEM / 2;
y_tmp = fftfilt(b_d, [x; zeros(atraso, 1)]);
y_dig = y_tmp(atraso + 1:end);

fprintf('=== Filtro digital FIR (janela de Hamming) ===\n');
fprintf('Ordem: %d (%d coeficientes)\n', DIG_ORDEM, DIG_ORDEM + 1);
fprintf('Passa-altas com corte em %d Hz\n', DIG_FC);
fprintf('Rejeita-faixa: %d faixas de %.0f%% em %s Hz\n', ...
        numel(f_tons), 100 * TOM_BANDA, mat2str(round(f_tons)));
fprintf('Largura da transicao (~3,3*fs/ordem): %.0f Hz\n', 3.3 * fs / DIG_ORDEM);
fprintf('Atraso compensado: %d amostras (%.1f ms)\n\n', atraso, 1000 * atraso / fs);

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
% Fase linear: H(e^jW) = A(W) * e^(-jW*ORDEM/2), isto e, o filtro so atrasa o
% sinal em ORDEM/2 amostras. A fase bruta e uma reta gigante que nao da para
% ler; multiplicando por e^(+jW*ORDEM/2) tiro esse atraso e sobra a fase de
% A(W): 0 grau na faixa de passagem (nenhuma distorcao de fase).
% Onde |H| < -40 dB o sinal ja foi praticamente zerado e a fase vira ruido
% numerico sem significado, entao esses pontos nao sao desenhados.
fase_sem_atraso = angle(H_d(:) .* exp(1j * 2 * pi * f_d(:) / fs * atraso));
fase_sem_atraso(20 * log10(abs(H_d(:)) + eps) < -40) = NaN;
semilogx(f_d, fase_sem_atraso * 180 / pi, 'b');
grid on;
xlim([10 fs / 2]);
ylim([-200 200]);
xlabel('Frequencia (Hz)');
ylabel('Fase (graus)');
title(sprintf('Filtro digital - fase (atraso de %d amostras descontado)', atraso));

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

print(fig_filtro_dig, '06_filtro_digital.png', '-dpng', '-r150');

%% AUDIO FILTRADO E COMPARACAO (DIGITAL) -------------------------------
% Mesmo grafico de plotar_tempo_frequencia.m (tempo + FFT), agora para o audio filtrado.
fig_saida_dig = figure('Name', 'Audio filtrado - digital', 'Position', POS_FIG);
plotar_tempo_frequencia(y_dig, fs, 'Filtrado (digital FIR)', [0.49 0.18 0.56], F_MAX_FFT);
print(fig_saida_dig, '07_saida_digital.png', '-dpng', '-r150');

% Comparacao: espectro medio antes x depois (mostra quanto o filtro derrubou
% em cada faixa) e, embaixo, um zoom na forma de onda de um trecho com fala.
P_dig = mean(calcular_stft(y_dig, fs, NFFT) .^ 2, 2);

fig_comp_dig = figure('Name', 'Comparacao - digital', 'Position', POS_FIG);
subplot(2, 1, 1);
semilogx(f_s(2:end), 10 * log10(P_total(2:end) + eps), 'Color', [0.85 0.33 0.10]);
hold on;
semilogx(f_s(2:end), 10 * log10(P_dig(2:end) + eps), 'Color', [0.49 0.18 0.56]);
hold off;
grid on;
xlim([20 fs / 2]);
xlabel('Frequencia (Hz)');
ylabel('Potencia (dB)');
title('Espectro medio: antes x depois do filtro digital');
legend('Original (ruidoso)', 'Filtro digital', 'Location', 'northeast');

% Trecho de 50 ms no meio do audio (la tem fala), para ver de perto.
t = (0:N - 1)' / fs;
janela_zoom = (t >= dur / 2) & (t < dur / 2 + 0.05);
subplot(2, 1, 2);
plot(1000 * t(janela_zoom), x(janela_zoom), 'Color', [0.85 0.33 0.10]);
hold on;
plot(1000 * t(janela_zoom), y_dig(janela_zoom), 'Color', [0.49 0.18 0.56]);
hold off;
grid on;
xlabel('Tempo (ms)');
ylabel('Amplitude');
title('Zoom de 50 ms no meio do audio');
legend('Original', 'Digital');

print(fig_comp_dig, '08_comparacao_digital.png', '-dpng', '-r150');

% Mesmas tres medidas do filtro analogico: reducao do ruido no trecho so de
% ruido, reducao PERCEBIDA (ponderacao A) e voz preservada em 300 a 3400 Hz.
reducao_dig   = 10 * log10(pot(x(i_ini:i_fim))   / pot(y_dig(i_ini:i_fim)));
reducao_dig_A = 10 * log10(pot_A(x(i_ini:i_fim)) / pot_A(y_dig(i_ini:i_fim)));
voz_dig = 10 * log10(sum(P_dig(faixa_voz)) / sum(P_total(faixa_voz)));
fprintf('=== Resultado do filtro digital ===\n');
fprintf('Reducao do ruido:                    %6.1f dB\n', reducao_dig);
fprintf('Reducao do ruido PERCEBIDA (ponder. A): %6.1f dB\n', reducao_dig_A);
fprintf('Voz preservada (300-3400 Hz):        %6.1f dB\n\n', voz_dig);

%% REPRODUCAO ANTES E DEPOIS -------------------------------------------
% Divido o audio por um fator para ele nao passar de +-1 (o que causaria
% corte/distorcao ao salvar e tocar). Aqui o fator e 1/0,99, ou seja, o
% volume cai apenas ~0,1 dB. Se o filtro criasse um pico maior que 1, o
% fator cresceria para trazer o pico de volta para 0,99.
escala = max([1, max(abs(x)), max(abs(y_dig))]) / 0.99;

if TOCAR_AUDIO
  sinais = {x, y_dig};
  nomes  = {'original (ruidoso)', 'filtro digital'};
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
arq_dig = 'saida_filtro_digital.wav';
if usar_wav_proprio
  gravar_wav(arq_dig, y_dig / escala, fs);
else
  audiowrite(arq_dig, y_dig / escala, fs);
end
fprintf('Audio salvo: %s\n\n', arq_dig);
