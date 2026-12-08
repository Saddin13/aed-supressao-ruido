function [x, fs] = ler_wav(arquivo)
%   LER_WAV  Le um arquivo .wav sem depender do audioread.
%
%   Meu windows tava bloqueando.
%
%   [x, fs] = ler_wav(arquivo)
%
%   Usado so como reserva: em alguns Windows o Controle Inteligente de
%   Aplicativos bloqueia a biblioteca do audioread do Octave
%   (audioread.oct). Devolve o mesmo que o audioread: amostras entre -1 e 1
%   (uma coluna por canal) e a frequencia de amostragem fs.
%
%   Formato WAV: um cabecalho "RIFF....WAVE" seguido de blocos (chunks),
%   cada um com 4 letras de identificacao e o tamanho em bytes. O bloco
%   "fmt " diz como as amostras estao codificadas; o bloco "data" contem
%   as amostras, intercaladas por canal (L R L R ...). Tudo em little-endian.
%
%   Aceita PCM inteiro de 8, 16, 24 e 32 bits e ponto flutuante de 32/64 bits.

  fid = fopen(arquivo, 'r', 'l');
  if fid < 0
    error('ler_wav: nao foi possivel abrir "%s".', arquivo);
  end
  fecha_arquivo = onCleanup(@() fclose(fid));

  if ~strcmp(ler_texto(fid, 4), 'RIFF')
    error('ler_wav: "%s" nao e um arquivo WAV (falta RIFF).', arquivo);
  end
  fread(fid, 1, 'uint32');                    % tamanho total (nao usado)
  if ~strcmp(ler_texto(fid, 4), 'WAVE')
    error('ler_wav: "%s" nao e um arquivo WAV (falta WAVE).', arquivo);
  end

  formato = [];
  while true
    id = ler_texto(fid, 4);
    if length(id) < 4
      error('ler_wav: bloco "data" nao encontrado em "%s".', arquivo);
    end
    tamanho = fread(fid, 1, 'uint32');

    if strcmp(id, 'fmt ')
      formato = fread(fid, 1, 'uint16');      % 1 = PCM inteiro, 3 = float
      canais  = fread(fid, 1, 'uint16');
      fs      = fread(fid, 1, 'uint32');
      fread(fid, 1, 'uint32');                % bytes por segundo
      fread(fid, 1, 'uint16');                % bytes por amostra (todos canais)
      bits    = fread(fid, 1, 'uint16');
      lidos = 16;
      if formato == 65534 && tamanho >= 40    % WAVE_FORMAT_EXTENSIBLE
        fread(fid, 8, 'uint8');               % cbSize, validBits, channelMask
        formato = fread(fid, 1, 'uint16');    % subformato (1 ou 3)
        fread(fid, 14, 'uint8');              % resto do GUID
        lidos = 40;
      end
      fseek(fid, tamanho - lidos + mod(tamanho, 2), 'cof');

    elseif strcmp(id, 'data')
      if isempty(formato)
        error('ler_wav: bloco "data" antes do "fmt " em "%s".', arquivo);
      end
      n = floor(tamanho / (bits / 8));
      if formato == 3 && bits == 32
        v = fread(fid, n, 'float32');
      elseif formato == 3 && bits == 64
        v = fread(fid, n, 'float64');
      elseif formato == 1 && bits == 8
        v = (fread(fid, n, 'uint8') - 128) / 128;
      elseif formato == 1 && bits == 16
        v = fread(fid, n, 'int16') / 2^15;
      elseif formato == 1 && bits == 24
        b = fread(fid, 3 * n, 'uint8');
        n = floor(length(b) / 3);
        b = reshape(b(1:3 * n), 3, n);
        v = (b(1, :) + 256 * b(2, :) + 65536 * b(3, :))';
        v(v >= 2^23) = v(v >= 2^23) - 2^24;   % complemento de 2
        v = v / 2^23;
      elseif formato == 1 && bits == 32
        v = fread(fid, n, 'int32') / 2^31;
      else
        error('ler_wav: formato %d com %d bits nao suportado.', formato, bits);
      end
      n_quadros = floor(length(v) / canais);
      x = reshape(v(1:n_quadros * canais), canais, n_quadros)';
      return;

    else
      fseek(fid, tamanho + mod(tamanho, 2), 'cof');   % pula blocos extras
    end
  end
end

function s = ler_texto(fid, n)
  s = char(fread(fid, n, 'uint8')');
end
