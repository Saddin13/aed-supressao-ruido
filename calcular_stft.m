function [S, f, t] = calcular_stft(x, fs, nfft)
% CALCULAR_STFT  Espectro de curta duracao: FFT de varios pedacos do sinal.
%
%   [S, f, t] = calcular_stft(x, fs, nfft)
%
%   A FFT do audio inteiro diz QUAIS frequencias existem, mas nao QUANDO.
%   Aqui cortei o audio em blocos de nfft amostras, fiz a FFT de cada
%   bloco e guardei uma coluna por bloco:
%     S : modulo da FFT, matriz (nfft/2+1) linhas x (numero de blocos) colunas
%     f : frequencias das linhas (Hz), de 0 ate fs/2
%     t : instante central de cada bloco (s)
%
%   - Cada bloco e multiplicado por uma janela de Hann: sem ela, o corte
%     brusco nas pontas do bloco "vaza" energia para frequencias vizinhas.
%   - Os blocos se sobrepoem em 50%, para nao perder o que cai na emenda.
%   - Compromisso: bloco longo = frequencias bem separadas (resolucao
%     fs/nfft Hz), mas o tempo fica borrado; bloco curto = o contrario.

  x = x(:);
  janela = hanning(nfft);
  passo = nfft / 2;                              % 50% de sobreposicao
  n_blocos = floor((length(x) - nfft) / passo) + 1;

  S = zeros(nfft / 2 + 1, n_blocos);
  t = zeros(1, n_blocos);
  for k = 1:n_blocos
    ini = (k - 1) * passo + 1;
    bloco = x(ini:ini + nfft - 1) .* janela;     % pedaco do sinal com janela
    F = abs(fft(bloco));
    S(:, k) = F(1:nfft / 2 + 1);                 % so de 0 ate fs/2
    t(k) = (ini - 1 + nfft / 2) / fs;
  end
  f = (0:nfft / 2)' * fs / nfft;
end
