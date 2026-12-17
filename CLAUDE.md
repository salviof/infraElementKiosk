# CLAUDE.md

Element Web em modo kiosk (Docker), vendido como SaaS: **uma imagem para todos
os clientes**, um container por cliente no subdomínio dele. Uso, protocolo do
iframe e implantação estão no `README.md` — leia antes de mudar comportamento.

## Regras de trabalho

- **Mudanças aditivas.** Não alterar ids, condições, limites, atrasos ou ações
  de regras/estados existentes sem pedido explícito. Não refatorar, renomear
  nem reformatar código que já funciona.
- **Estilo do `kioskCND.js`:** `function`, `"use strict"`, nomes e comentários
  em português **sem acento**, logs só via `log/depurar/aviso/erro`. Tudo em
  arquivo externo: o `index.html` do Element tem CSP `script-src 'self'`.
- **`navegacaoKiosk.json` é formatado à mão** (listas curtas em uma linha,
  linhas em branco entre blocos). Não regravar com `jq` — editar como texto e
  validar com `jq -e .`.
- **Nada de cliente na imagem.** Origens, SSO padrão, homeserver e marca vêm do
  `.env` (`KIOSK_CND_*`, aplicadas pelo `entrypoint.sh`) ou do JSON do cliente
  montado em `/etc/kiosk-cnd/navegacaoKiosk.json`. Variável nova = documentar
  em `.env.example`, `MODELO_ENV.sh` e na tabela do README.
- **`entrypoint.sh` nunca pode falhar** (o entrypoint do nginx roda com
  `set -e`): toda etapa tem fallback e só registra aviso.
- **Regras só de publicação (`status*`) precisam de `umaVez: true`** e
  `quando.incorporado: true`: regra executada volta o polling a 250 ms, e
  regra repetida o prende nesse ritmo.
- **Segurança do `postMessage`:** nunca `"*"`; ao receber, validar
  `event.source === window.parent` e `event.origin` em `origensPai`.

## Fatos que não estão no código

- O repositório usa a base `vectorim/element-web:v1.12.26`; seletores foram
  conferidos nesse bundle. Ao trocar de versão, conferir os estados com
  `kioskCND.inspecionar(...)`.
- O Element lê o trecho depois de `#/room/` cru: `#/room/#sala:servidor`,
  nunca codificado.
- Mídia autenticada depende do service worker do Element (`sw.js` reescreve
  `/_matrix/media/v3/download` para `/_matrix/client/v1/media` com o token).
  404 em download = página sem `navigator.serviceWorker.controller`.
- Ordem dos hooks: `18` (Element) → `19-kiosk-cnd.sh` (nosso) → `20-envsubst`.
  Hooks `.sh` rodam em processo separado: não exportam variáveis para os
  seguintes. Em execução `/app` é somente leitura; o que é gerado vai para
  `/tmp/element-web-config` e `/tmp/kiosk-cnd`.

## Validação

```bash
jq -e . buildKiosk/navegacaoKiosk.json && node --check buildKiosk/kioskCND.js \
  && sh -n buildKiosk/entrypoint.sh && bash -n compilarEIniciarServico.sh
docker build -t kioskcnd-teste:local ./buildKiosk
```

- Testar em container próprio (nome e porta diferentes); **não** recriar o
  `casanovakiosklab` (laboratório do usuário, porta 8099) sem pedir.
- Protocolo do iframe: servir `exemplos/` por HTTP (o Python local é antigo,
  sem `--directory`: rodar `python3 -m http.server` de dentro da pasta) e abrir
  `pai-teste.html?kiosk=<URL codificada>` com a origem dele em
  `KIOSK_CND_ORIGENS_PAI`. `google-chrome --dump-dom` não espera o Element;
  use CDP (`node --experimental-websocket`, Node 20).
- Sem credenciais de SSO aqui: fluxos depois do login (logado, sala pronta)
  só o usuário consegue testar.
