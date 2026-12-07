# AED ECM1107: supressão de ruído em áudio

Trabalho de Sinais e Sistemas (PUC Goiás). O script lê um áudio ruidoso, analisa onde está o ruído, projeta um filtro **analógico** (Butterworth)
e um filtro **digital** (FIR por janelamento), filtra o áudio com os dois, plota
tudo, toca antes/depois e salva os resultados.

Roda no **GNU Octave** (pacote `signal`).

## Estrutura

```
aed-supressao-ruido/
├── supressao_ruido.m          script principal (etapas 0 a 9)
├── plotar_tempo_frequencia.m  gráfico tempo + espectro (FFT)
├── calcular_stft.m            espectrograma e espectro médio
├── transformada_bilinear.m    simula o filtro analógico no computador
├── ler_wav.m / gravar_wav.m   reserva se audioread/audiowrite estiverem bloqueados
├── converter_para_wav.ps1     converte a gravação .m4a para .wav
├── audio/
│   ├── EstouFalandoDoLadoDoArcondicionado.m4a   gravação original (celular)
│   └── entrada.wav            mesma gravação em WAV 48 kHz mono, lida pelo script
└── resultados/                gerado pelo script (wav + png)
```

## Como rodar

1. Instale o [GNU Octave](https://octave.org/download). No Windows o instalador já
   traz o pacote `signal`; se faltar, rode no Octave:
   ```octave
   pkg install -forge signal
   ```
2. Grave o áudio ruidoso e coloque em `audio/entrada.wav`. **Fique em silêncio no
   começo da gravação**: o script usa esse trecho (`TRECHO_RUIDO`) para medir o ruído.
   O Octave não lê `.m4a` (formato do gravador do celular/Windows); para converter,
   rode no PowerShell, dentro desta pasta:
   ```powershell
   powershell -ExecutionPolicy Bypass -File converter_para_wav.ps1 audio\gravacao.m4a audio\entrada.wav
   ```
3. No Octave, abra esta pasta (`cd` até ela) e execute:
   ```octave
   supressao_ruido
   ```

> **Windows com Controle Inteligente de Aplicativos ligado:** o Windows bloqueia o
> `audioread.oct` do Octave ("An Application Control policy has blocked this file").
> O script percebe e usa `ler_wav.m` / `gravar_wav.m` no lugar, então funciona do
> mesmo jeito. Reprodução de áudio e gráficos não são afetados.

## Ajustando os filtros

Todos os parâmetros ficam na seção `0. CONFIGURACAO` do `supressao_ruido.m`.

1. Rode uma vez e olhe a figura **02_analise_ruido**: onde a curva vermelha (só ruído)
   encosta na azul (voz + ruído), o ruído domina.
2. Escolha o tipo de filtro conforme o ruído:

| Ruído                                   | Tipo        | Exemplo                       |
|-----------------------------------------|-------------|-------------------------------|
| Chiado / ventilador (agudos)            | `low`       | passa até ~3 kHz              |
| Zumbido da rede (60 Hz) / vento (graves)| `high`      | corta abaixo de ~100–150 Hz   |
| Os dois                                 | `bandpass`  | `[100 3400]`                  |
| Apito em uma frequência fixa            | `stop`      | faixa estreita em volta do tom|

3. Confira no terminal a *redução do ruído* e a *voz preservada* (300–3400 Hz) de cada filtro.

## Saídas (em `resultados/`)

| Arquivo                         | Conteúdo                                                  |
|---------------------------------|-----------------------------------------------------------|
| `01_audio_ruidoso.png`          | áudio original no tempo e na frequência                    |
| `02_analise_ruido.png`          | espectro médio (voz × ruído) e espectrograma               |
| `03_filtro_analogico.png`       | módulo, fase e resposta ao impulso h(t) do Butterworth     |
| `04_filtro_digital.png`         | módulo, fase e resposta ao impulso h[n] do FIR             |
| `05_saida_analogico.png`        | áudio filtrado (analógico) no tempo e na frequência        |
| `06_saida_digital.png`          | áudio filtrado (digital) no tempo e na frequência          |
| `07_comparacao.png`             | espectros antes × depois e zoom na forma de onda           |
| `saida_filtro_analogico.wav`    | áudio filtrado pelo filtro analógico                       |
| `saida_filtro_digital.wav`      | áudio filtrado pelo filtro digital                         |

## Entrega no Teams

Compactar em um único `.zip`: `audio/entrada.wav`, os `.wav` de `resultados/`, todos
os arquivos `.m` e os slides da apresentação.
