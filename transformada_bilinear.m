function [zd, pd, kd] = transformada_bilinear(z, p, k, fs, f0)
% TRANSFORMADA_BILINEAR  Converte um filtro analogico H(s) em digital H(z).
%
%   [zd, pd, kd] = transformada_bilinear(z, p, k, fs, f0)
%
%   Entradas:
%     z, p, k : zeros, polos (rad/s) e ganho do filtro analogico
%               H(s) = k * prod(s - z) / prod(s - p)
%     fs      : frequencia de amostragem (Hz)
%     f0      : frequencia (Hz) que deve ficar exatamente no lugar certo
%               depois da conversao (pre-distorcao, ou "prewarping")
%   Saidas:
%     zd, pd, kd : zeros, polos e ganho do filtro digital equivalente
%
%   POR QUE ISSO E NECESSARIO
%   Um filtro analogico e um circuito (resistores, capacitores...) que age
%   sobre um sinal continuo. O audio no computador e uma sequencia de
%   amostras, entao a unica forma de "passar o audio pelo filtro analogico"
%   no Octave e simular o circuito em tempo discreto. A transformada
%   bilinear faz essa simulacao trocando
%
%            s  ->  K * (z - 1) / (z + 1)
%
%   Ela leva todo o eixo jw do plano s para o circulo unitario do plano z,
%   entao um filtro analogico estavel vira um filtro digital estavel.
%   O custo e uma distorcao no eixo de frequencia (w_analogica =
%   K * tan(W_digital / 2)). Escolhendo K = 2*pi*f0 / tan(pi*f0/fs), a
%   frequencia f0 (a de corte) fica exatamente igual nos dois filtros.
%   Com K = 2*fs teriamos a bilinear "pura", sem pre-distorcao.
%
%   CONTA FEITA AQUI
%   Substituindo s em cada fator (s - a):
%       s - a = [ (K - a) z - (K + a) ] / (z + 1)
%             = (K - a) * (z - (K + a)/(K - a)) / (z + 1)
%   Logo cada polo/zero analogico a vira (K + a)/(K - a) no plano z, o
%   ganho e multiplicado por prod(K - z) / prod(K - p), e os zeros que
%   estavam no infinito (diferenca entre numero de polos e de zeros) caem
%   em z = -1 (frequencia de Nyquist).

  z = z(:);
  p = p(:);

  K = 2 * pi * f0 / tan(pi * f0 / fs);

  zd = (K + z) ./ (K - z);
  pd = (K + p) ./ (K - p);
  zd = [zd; -ones(length(p) - length(z), 1)];
  kd = real(k * prod(K - z) / prod(K - p));
end
