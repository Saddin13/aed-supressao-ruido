function gravar_wav(arquivo, x, fs)
% GRAVAR_WAV  Grava um arquivo .wav PCM de 16 bits sem depender do audiowrite.
%
%   gravar_wav(arquivo, x, fs)
%
%   Reserva para quando o audiowrite estiver bloqueado (ver ler_wav.m).
%   x deve estar entre -1 e 1, com uma coluna por canal. Valores fora
%   dessa faixa sao limitados (saturados) em -1 e 1.
%
%   Um WAV e um cabecalho de 44 bytes (formato, canais, fs, tamanho dos
%   dados) seguido das amostras como inteiros de 16 bits.

  if isvector(x)
    x = x(:);
  end
  canais = size(x, 2);
  x = max(min(x, 1), -1);
  amostras = int16(round(x * 32767));         % -1..1 vira -32767..32767
  amostras = reshape(amostras.', [], 1);      % intercala os canais
  bytes_dados = 2 * numel(amostras);

  fid = fopen(arquivo, 'w', 'l');             % 'l' = little-endian, como o WAV exige
  if fid < 0
    error('gravar_wav: nao foi possivel criar "%s".', arquivo);
  end
  fecha_arquivo = onCleanup(@() fclose(fid));

  fwrite(fid, 'RIFF', 'uint8');
  fwrite(fid, 36 + bytes_dados, 'uint32');
  fwrite(fid, 'WAVE', 'uint8');
  fwrite(fid, 'fmt ', 'uint8');
  fwrite(fid, 16, 'uint32');                  % tamanho do bloco fmt
  fwrite(fid, 1, 'uint16');                   % 1 = PCM
  fwrite(fid, canais, 'uint16');
  fwrite(fid, fs, 'uint32');
  fwrite(fid, fs * canais * 2, 'uint32');     % bytes por segundo
  fwrite(fid, canais * 2, 'uint16');          % bytes por quadro
  fwrite(fid, 16, 'uint16');                  % bits por amostra
  fwrite(fid, 'data', 'uint8');
  fwrite(fid, bytes_dados, 'uint32');
  fwrite(fid, amostras, 'int16');
end
