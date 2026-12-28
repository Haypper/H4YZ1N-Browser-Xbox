# H4Browser iOS

Navegador gamer para iPhone, por **H4YZ1N · @XzFelipeZs**. Versão iOS do H4Browser (Xbox DevMode fica na raiz deste repo).

## Instalar

1. Baixe o artifact **H4Browser-iOS-IPA** na aba Actions (workflow "Build H4Browser iOS IPA").
2. Assine/instale `H4Browser-iOS-unsigned.ipa` no **ESign** (IPA sem assinatura).

## Funções

- Visual gamer preto/verde Xbox/roxo, portrait e landscape
- Barra de endereço com busca, voltar/avançar/recarregar/parar, home
- Abas reais (WKWebView por aba): nova, fechar, trocar; popup abre em aba nova
- Favoritos e histórico salvos no aparelho
- Zoom da página, tela cheia (esconde as barras), compartilhar/copiar link
- Home gamer embutida (offline): atalhos Xbox Cloud/YouTube/Google/GitHub/Twitch + detecção real de suporte (WebAssembly, SIMD, threads/SharedArrayBuffer, WebGL2, núcleos, memória)
- **H4 DevTools**: inspecionar elemento por toque com highlight, DOM, estilos computados, console capturado + executar JS, rede fetch/XHR, storage/cookies, performance (FPS, tempos, memória JS se exposta)
- Bloqueio leve de rastreadores (ligável/desligável), suspender abas inativas opcional
- **Presets de user agent que funcionam de verdade no iOS** (`customUserAgent`): iPhone Safari, Xbox One S, Smart TV Samsung Tizen 10.0, Desktop Chrome
- Controle Bluetooth/MFi: o gamepad dentro da página vem do WebKit (jogos web que suportam, funcionam)

## Limites reais

- Motor é o **WebKit do iOS** (WKWebView) — sem Chromium embutido.
- Quem limita RAM e JIT é o iOS; app nenhum remove isso.
- WebAssembly depende do WebKit — a tela inicial mostra o suporte real do teu iPhone.
- Console/rede do DevTools capturam a partir do momento em que ele é aberto na página.

© H4YZ1N · @XzFelipeZs
