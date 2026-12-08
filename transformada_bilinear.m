function [zd, pd, kd] = transformada_bilinear(z, p, k, fs, f0)
% TRANSFORMADA_BILINEAR  Converte um filtro analogico H(s) em um digital H(z).
%
%   [zd, pd, kd] = transformada_bilinear(z, p, k, fs, f0)
%
%   Entrada: zeros z, polos p e ganho k do filtro analogico
%              H(s) = k * prod(s - z) / prod(s - p)
%            fs = frequencia de amostragem (Hz)
%            f0 = frequencia (Hz) onde o filtro digital deve coincidir
%                 exatamente com o analogico (use a frequencia de corte)
%   Saida:   zeros zd, polos pd e ganho kd de
%              H(z) = kd * prod(z - zd) / prod(z - pd)
%
%   Por que isso existe: um circuito analogico trabalha com sinais
%   continuos, mas o computador so tem amostras. Para "rodar" o filtro
%   analogico no audio, troco  s  por  K*(z-1)/(z+1)  (transformada
%   bilinear). Ela leva o semiplano esquerdo do plano s para dentro do
%   circulo unitario do plano z, entao um filtro analogico estavel continua
%   estavel depois da conversao.
%
%   Custo: a bilinear "dobra" o eixo de frequencias (o infinito analogico
%   vira fs/2 no digital), deformando a resposta perto de fs/2. Para
%   consertar na frequencia que importa (f0), uso K = 2*pi*f0 / tan(pi*f0/fs)
%   em vez de K = 2*fs: e a pre-distorcao (prewarping).

  z = z(:);
  p = p(:);

  K = 2 * pi * f0 / tan(pi * f0 / fs);

  zd = (K + z) ./ (K - z);          % cada zero analogico vira um zero digital
  pd = (K + p) ./ (K - p);          % cada polo analogico vira um polo digital

  % Se o filtro analogico tem mais polos que zeros (passa-baixas), os zeros
  % que faltam estao "no infinito" em s, que a bilinear leva para z = -1.
  excesso = length(p) - length(z);
  zd = [zd; -ones(excesso, 1)];

  kd = real(k * prod(K - z) / prod(K - p));   % ajusta o ganho
end
