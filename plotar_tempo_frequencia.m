function plotar_tempo_frequencia(x, fs, titulo, cor, fmax)
% PLOTAR_TEMPO_FREQUENCIA  Plota um sinal no dominio do tempo e da frequencia.
%
%   plotar_tempo_frequencia(x, fs, titulo)
%   plotar_tempo_frequencia(x, fs, titulo, cor)
%   plotar_tempo_frequencia(x, fs, titulo, cor, fmax)
%
%   Desenha, na figura atual, dois graficos:
%     1) amplitude x tempo (s);
%     2) modulo do espectro unilateral |X(f)|, de 0 Hz ate fs/2 (Nyquist),
%        calculado com a FFT do sinal inteiro. Se fmax for dado, o eixo
%        de frequencia vai so ate fmax Hz (zoom na parte que interessa).

  if nargin < 4 || isempty(cor)
    cor = [0 0.447 0.741];
  end
  if nargin < 5 || isempty(fmax)
    fmax = fs / 2;
  end

  x = x(:);
  N = length(x);
  t = (0:N - 1)' / fs;                    % eixo do tempo: n / fs

  subplot(2, 1, 1);
  plot(t, x, 'Color', cor);
  grid on;
  xlim([0 t(end)]);
  % Eixo vertical simetrico em torno de 0: o zero fica no meio do grafico
  % (sem isso o Octave escolhe os limites sozinho, ex.: de -0.4 a 0.2).
  lim_y = 1.1 * max(abs(x));
  ylim([-lim_y lim_y]);
  xlabel('Tempo (s)');
  ylabel('Amplitude');
  title([titulo ' - dominio do tempo']);

  % Espectro unilateral:
  %  - a FFT devolve N pontos de 0 a fs (o lado de fs/2 a fs e o espelho
  %    das frequencias negativas), entao guardei so a primeira metade;
  %  - dividir por N deixa a amplitude independente da duracao do audio;
  %  - multiplicar por 2 (menos o termo DC) soma a energia que estava na
  %    metade negativa do espectro.
  X = fft(x);
  metade = floor(N / 2) + 1;
  A = abs(X(1:metade)) / N;
  A(2:end - 1) = 2 * A(2:end - 1);
  f = (0:metade - 1)' * fs / N;           % resolucao em frequencia: fs / N

  subplot(2, 1, 2);
  plot(f, A, 'Color', cor);
  grid on;
  xlim([0 min(fmax, fs / 2)]);
  xlabel('Frequencia (Hz)');
  ylabel('|X(f)|');
  title([titulo ' - dominio da frequencia (FFT)']);
end
