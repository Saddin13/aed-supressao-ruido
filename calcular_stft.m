function [S, f, t] = calcular_stft(x, fs, nfft)
% CALCULAR_STFT  Transformada de Fourier de tempo curto (STFT).
%
%   [S, f, t] = calcular_stft(x, fs, nfft)
%
%   Divide o sinal x em blocos de nfft amostras, multiplica cada bloco por
%   uma janela de Hann (para reduzir o vazamento espectral) e calcula a FFT
%   de cada bloco. Blocos vizinhos se sobrepoem em 50%.
%
%   Serve para duas coisas no trabalho:
%     - espectrograma: mostra como o espectro muda ao longo do tempo;
%     - espectro medio: media de |X|^2 de todos os blocos, que e bem menos
%       "ruidosa" visualmente do que uma unica FFT do audio inteiro.
%
%   Saidas:
%     S : matriz (nfft/2+1) x (numero de blocos) com |X| de cada bloco
%     f : vetor coluna com a frequencia (Hz) de cada linha de S
%     t : vetor linha com o instante central (s) de cada coluna de S
%
%   Feita a mao (em vez de spectrogram/specgram) para funcionar igual no
%   MATLAB e no Octave.

  x = x(:);
  passo = nfft / 2;                 % 50% de sobreposicao
  janela = hanning(nfft);
  n_blocos = floor((length(x) - nfft) / passo) + 1;
  if n_blocos < 1
    error('calcular_stft: o sinal tem menos de %d amostras.', nfft);
  end

  S = zeros(nfft/2 + 1, n_blocos);
  for m = 1:n_blocos
    inicio = (m - 1) * passo + 1;
    bloco = x(inicio:inicio + nfft - 1) .* janela;
    X = fft(bloco);
    S(:, m) = abs(X(1:nfft/2 + 1));  % so frequencias positivas (0 a fs/2)
  end

  f = (0:nfft/2)' * fs / nfft;
  t = ((0:n_blocos - 1) * passo + nfft/2) / fs;
end
