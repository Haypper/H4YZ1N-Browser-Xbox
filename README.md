# H4Browser — navegador gamer para Xbox One S (DevMode)

Por **H4YZ1N** · @XzFelipeZs

Navegador UWP para instalar pelo Device Portal do DevMode: abas reais, favoritos,
histórico, zoom, tela cheia, bloqueio leve de rastreadores, presets de user agent
e **H4 DevTools** injetado na página (inspecionar elemento com highlight, árvore
DOM, estilos computados, console com execução de JS, rede fetch/XHR, storage,
performance/FPS e tela de suporte real do motor).

## Controles
- D-pad: navegar na interface · A: confirmar · B: fechar painel / voltar
- LB/RB: trocar de aba · X: nova aba · Y: barra de endereço · Menu: tela cheia
- Teclado: Ctrl+T/W/L/R, F11 tela cheia, F12 DevTools

## Instalar (Device Portal)
1. Xbox em DevMode → abra o Device Portal no navegador.
2. **Add / Install app** → selecione o `.appx` do zip.
3. Instale também as dependências de `Dependencies/x64` se pedir.
4. Se pedir certificado, use o `.cer` do zip.
5. Abra o **H4Browser** no Xbox.

## Limites reais da plataforma
- O motor é o **WebView do sistema UWP** — não dá para embutir Chromium próprio
  num app DevMode isolado.
- **RAM quem limita é o Xbox/DevMode**; o app não remove esse limite. Para
  economizar, ligue "Suspender abas inativas" nos ajustes.
- **WebAssembly depende do motor**: a página inicial e a aba Suporte do
  DevTools detectam e mostram o suporte real (WASM, SIMD, threads, WebGL2).
- Preset de user agent vale na navegação feita pela barra de endereço; cliques
  internos do site voltam ao UA padrão do sistema.
- A página inicial vem do GitHub Pages deste repo (atualiza sem reinstalar),
  com cópia local de reserva se estiver offline.
