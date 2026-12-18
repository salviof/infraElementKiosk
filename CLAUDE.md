# CLAUDE.md

Element Web em modo kiosk (Docker), vendido como SaaS: **uma imagem para todos
os clientes**, um container por cliente no subdomínio dele.

## Leia sempre o README.md

**Antes de qualquer resposta ou alteração, leia o `README.md`.** Ele é a
documentação de uso (link de atendimento e parâmetros, iframe, protocolo de
status, instalação, variáveis `KIOSK_CND_*`, console de suporte, solução de
problemas) e não se repete aqui.

- Dúvida de uso: responda a partir do README.
- Mudou algo que o usuário percebe (parâmetro, visual, fase, variável,
  comportamento): atualize o README na mesma alteração, escrito para quem
  usa, sem detalhes de implementação.
- Detalhe de programação vai neste arquivo, não no README.

## Arquivos

| Arquivo | O que faz |
| ------- | --------- |
| `buildKiosk/kioskCND.js` | motor. Lê a intenção da URL (modo, sala, sso, incorporado), guarda no `localStorage` para sobreviver ao SSO, aplica as classes de modo no `<html>`, carrega `/navegacaoKiosk.json`, avalia estados e executa regras em polling com backoff + `MutationObserver`, publica status ao pai (`postMessage`) e expõe `window.kioskCND` no console. Tem uma `CONFIG_MINIMA` interna de fallback |
| `buildKiosk/navegacaoKiosk.json` | regras de navegação declarativas (estados, regras, ações) e configuração do motor. É o que se edita no dia a dia |
| `buildKiosk/kioskCND.css` | visual do kiosk. Tudo escopado em `html.kioskCND--kiosk`: esconde painel esquerdo/space panel e toasts, estiliza o compositor e o botão de enviar (com substituto verde-claro via `:has()` quando o Element não renderiza o botão), estiliza o botão de troca de modo |
| `buildKiosk/config.json` | `config.json` do Element (homeserver, marca, tema) da imagem; sobrescrito em execução pelas variáveis |
| `buildKiosk/entrypoint.sh` | vira `/docker-entrypoint.d/19-kiosk-cnd.sh`. Aplica variáveis no `config.json` servido, monta o `navegacaoKiosk.json` servido (imagem + JSON do cliente + variáveis) e gera o `frame-ancestors` de `KIOSK_CND_ORIGENS_PAI` |
| `buildKiosk/Dockerfile` | build sobre `vectorim/element-web:v1.12.26`: copia os arquivos, valida JSON com `jq`, injeta `<link>`/`<script>` no `<head>` de `index.html` e `mobile_guide/index.html`, adiciona ao template do nginx o `no-cache`, a `location` do JSON por cliente e o `include` dos cabeçalhos |
| `compilarEIniciarServico.sh` | rebuild + recria o container de laboratório `casanovakiosklab` (porta 8099), usando `.env` e `configCliente/navegacaoKiosk.json` se existirem |
| `.env.example`, `MODELO_ENV.sh` | modelos do `.env` (fora da imagem) |
| `configCliente/navegacaoKiosk.json` | (opcional, fora da imagem) JSON parcial do cliente montado em `/etc/kiosk-cnd/` |
| `exemplos/pai-teste.html` | página pai de teste do protocolo de status (fora da imagem) |

## Como o motor funciona

### Intenção, modo e sessão

- Parâmetros da URL (nomes em `parametrosUrl`): `salaConversa`, `modo`,
  `sso`, `incorporado`. Padrões em `padroes` (`modo: "normal"`,
  `sso: "Casanova"`, ou `KIOSK_CND_SSO_PADRAO`).
- A intenção fica no `localStorage` (`sessao.chave`, validade
  `sessao.validadeMs` = 5 min) porque alguns provedores de SSO descartam a
  query string. Com `somenteDuranteLogin`, **modo** e **incorporado** só são
  herdados da sessão enquanto existe a marca `loginIniciado` (posta por
  `loginSsoAutomatico`, apagada por `encerrarFluxoDeLogin`). Fora disso, URL
  sem `modo` = Element normal.
- Classes no `<html>`: `kioskCND--kiosk` / `kioskCND--normal`
  (`interface.classePorModo`, omitidas com `interface.aplicarCss: false`) e
  `kioskCND--incorporado` com incorporação efetiva.
- Botão de troca de modo: `interface.botaoAlternarModo` (vem `ativo: false`;
  textos em `porModo`).

### Blocos do navegacaoKiosk.json

```jsonc
{
  "parametrosUrl": { "sala": "salaConversa", "modo": "modo", "sso": "sso", "incorporado": "incorporado" },
  "padroes":       { "modo": "normal", "sso": "Casanova", "sala": "" },
  "modosValidos":  ["kiosk", "normal"],
  "sessao": {
    "armazenamento": "localStorage", "chave": "kioskCND:intencao",
    "validadeMs": 300000, "somenteDuranteLogin": true,
    "chaveConfigTemporaria": "kioskCND:configTemporaria",   // config injetada pelo console
    "validadeConfigTemporariaMs": 86400000
  },
  "log": { "ativo": true, "prefixo": "kioskCND", "nivel": "info" },  // silencioso|erro|aviso|info|debug
  "polling": {
    "intervaloInicialMs": 250,   // ritmo após cada ação
    "intervaloMaximoMs": 3000,   // ritmo quando nada acontece
    "fatorBackoff": 1.4,
    "duracaoMaximaMs": 0,        // 0 = sem limite
    "observarMutacoes": true,
    "debounceMutacaoMs": 120
  },
  "interface": {
    "classeBase": "kioskCND",
    "classePorModo": { "kiosk": "kioskCND--kiosk", "normal": "kioskCND--normal" },
    "aplicarCss": true,
    "botaoAlternarModo": { "ativo": false, "classe": "kioskCND_botaoModo", "porModo": { } }
  },
  "incorporacao": { "ativo": true, "origensPai": [], "canal": "kioskCND" }
}
```

`incorporacao.origensPai` **não se fixa no arquivo**: o entrypoint preenche
com `KIOSK_CND_ORIGENS_PAI`. Incorporação **efetiva** = `ativo` +
`origensPai` não vazia + `modo=kiosk` + `incorporado` (URL, ou sessão durante
o login) + página dentro de iframe. Fora disso não há listener, envio nem
regras de status.

### Estados

Cada estado é verdadeiro quando **todas** as condições declaradas valem:

| Campo | Significado |
| ----- | ----------- |
| `qualquerSeletor` | pelo menos um seletor existe |
| `qualquerChaveArmazenamento` | ou pelo menos uma chave existe no `localStorage` (forma uma única evidência com `qualquerSeletor`) |
| `todosSeletores` | todos existem |
| `nenhumSeletor` | nenhum existe |
| `hashContem` / `hashNaoContem` | trecho do hash |

Declarados: `logado`, `telaLogin`, `telaBoasVindas`, `naSala`,
`verificacaoPendente`, `salaPronta` (RoomView + messagePanel + compositor, ou
aviso de sem permissão / sala substituída, sem `.mx_RoomPreviewBar`) e
`salaIndisponivel` (RoomPreviewBar sem botão primário e sem spinner).

### Regras

```jsonc
{
  "id": "entrarNaSala",                  // obrigatório e único
  "descricao": "…",                      // ignorada pelo motor
  "ativo": true,
  "quando": {
    "modos": ["kiosk"],                  // ou "*"
    "requerParametros": ["sala"],
    "incorporado": true,                 // só com incorporação efetiva
    "estados": { "logado": true, "naSala": false },
    "urlContem": "…", "urlNaoContem": "…",
    "hashContem": "…", "hashNaoContem": "…", "hashIgual": "…",
    "seletorExiste": ".x",               // string ou lista (todos)
    "seletorAusente": ".y",              // string ou lista (nenhum)
    "regrasConcluidas": ["outraRegra"]
  },
  "acoes": [ { "tipo": "navegarHash", "valor": "#/room/{{sala}}", "reemitirSeIgual": true } ],
  "umaVez": false,                        // padrão true
  "atrasoInicialMs": 400,
  "tentativasMaximas": 20,
  "esperaEntreTentativasMs": 1500,
  "aoAtingirLimite": [ { "tipo": "publicarStatus", "fase": "falha" } ]  // uma vez, ao esgotar tentativas
}
```

Marcadores nos textos: `{{sala}}`, `{{sso}}`, `{{modo}}`, `{{incorporado}}`.

| Ação | Campos | O que faz |
| ---- | ------ | --------- |
| `clicar` | `seletor`, `filtro`, `indice`, `exigirVisivel` | clica no primeiro alvo |
| `navegarHash` | `valor`, `reemitirSeIgual` | troca o hash; se igual e `reemitirSeIgual`, força o roteador a reprocessar |
| `marcarSessao` | `dados` | anota na sessão (ex.: `loginIniciado`) |
| `recarregarPagina` | — | `location.reload()` |
| `log` | `mensagem` | escreve no console |
| `parar` | — | encerra a automação |
| `publicarStatus` | `fase`, `detalhe` | publica para o pai; nunca interrompe a cadeia; sem incorporação efetiva só loga em `debug` |

`filtro` do `clicar`: compara sem acento e sem caixa; `contem` (padrão) ou
`igual`; sem `atributo` usa o nome acessível (com 2+ provedores o Element põe
"Continuar com X" num span de `aria-labelledby`); `quandoNaoEncontrar`:
`ignorar`, `unico` (só se houver uma opção) ou `primeiro` (evitar: loga no
provedor errado). `sso` **não** aceita índice numérico.

Regras configuradas: `mobileGuideParaDesktop`, `irParaTelaLogin`,
`loginSsoAutomatico` (publica `redirecionandoSso`), `pularVerificacaoDispositivo`,
`confirmarPularVerificacao`, `entrarNaSala` (publica `entrandoNaSala`),
`aceitarConviteDaSala`, `encerrarFluxoDeLogin`, `fecharDialogosGenericos`
(desligada, exemplo), `statusLogin`, `statusLogado`, `statusSalaPronta`,
`statusSalaIndisponivel` (`falha` após 5 s). `loginSsoAutomatico` e
`entrarNaSala` publicam `falha` com `detalhe.regra` em `aoAtingirLimite`.

### Console de desenvolvimento

Além dos comandos do README: `avaliarEstado(nome)`, `inspecionar(seletor)`
(com o nome acessível que o filtro compara), `testarRegra(id)` (ignora
`umaVez` e limite), `recarregarConfig()`, `parar()`,
`publicarStatus(fase, detalhe)`, e para testar regras sem rebuild:
`ajustarConfig(remendo)`, `aplicarConfig(objOuTexto)`, ambos com
`{ persistir: true }`; `salvarConfig()`, `exportarConfig()` (texto para colar
no JSON), `limparConfig()`. Config temporária vale por navegador, 24 h, e
marca `<html data-kiosk-cnd-config="temporaria">`.

### Build e execução

- Imagem oficial roda como `nginx` e serve `/app`; o `ENTRYPOINT` original é
  mantido. Injeção de JS/CSS e mudanças no template do nginx são feitas no
  build; em execução `/app` é somente leitura.
- `kioskCND.js`, `kioskCND.css` e `navegacaoKiosk.json` com
  `Cache-Control: no-cache`.
- `/navegacaoKiosk.json` é servido de `/tmp/element-web-config/` (gerado pelo
  entrypoint) com fallback para o de `/app`. Ordem: imagem → JSON do cliente
  (merge: objetos combinados, listas substituídas) → variáveis.
- Variáveis → `config.json`: `KIOSK_CND_HOME_SERVER_URL` →
  `default_server_config."m.homeserver".base_url`, `..._NAME` → `server_name`,
  `KIOSK_CND_BRAND_NAME` → `brand`, `KIOSK_CND_BRAND_IMG_URL` →
  `branding.auth_header_logo_url`, `KIOSK_CND_TEMA` → `default_theme`.
  `KIOSK_CND_ORIGENS_PAI` → `incorporacao.origensPai` + `add_header
  Content-Security-Policy "frame-ancestors 'self' …"` em
  `/tmp/kiosk-cnd/cabecalhos.conf` (incluído também na `location =
  /index.html`, porque `add_header` de location anula os do server).
  Com a variável vazia **nenhum** cabeçalho é enviado (nem o Element nem o
  nginx da base mandam `X-Frame-Options`/`frame-ancestors`): qualquer site
  consegue exibir o kiosk em iframe, só não há incorporação efetiva (status).
  Preenchida, só as origens listadas exibem; quem já usava iframe sem estar na
  lista fica em branco.
  `KIOSK_CND_SSO_PADRAO` → `padroes.sso`.

## Regras de trabalho

- **Git:** trabalha-se direto na `main`, que é a branch de produção (o build
  de produção sai dela). Não criar branch nem worktree sem perguntar; ao
  commitar, dizer em qual branch vai. Commit e push só quando o usuário pedir.
  A `origin/desenvolvimento` é antiga e já está mesclada na `main`.

- **Mudanças aditivas.** Não alterar ids, condições, limites, atrasos ou ações
  de regras/estados existentes sem pedido explícito. Não refatorar, renomear
  nem reformatar código que já funciona.
- **Estilo do `kioskCND.js`:** `function`, `"use strict"`, nomes e comentários
  em português **sem acento**, logs só via `log/depurar/aviso/erro`. Tudo em
  arquivo externo: o `index.html` do Element tem CSP `script-src 'self'`
  (`img-src` aceita `data:`).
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
  `kioskCND.diagnostico()` / `kioskCND.inspecionar(...)` em cada tela e os
  downloads de mídia.
- O Element lê o trecho depois de `#/room/` cru: `#/room/#sala:servidor`,
  nunca codificado.
- O Element só usa o fragmento presente no carregamento (`screenAfterLogin`),
  por isso a sala é aberta pelo motor, com repetição.
- O botão de enviar (`.mx_MessageComposer_sendMessage`) só é renderizado pelo
  React com texto ou gravação; com o campo vazio ele não existe no DOM.
- Em iOS/Android o Element (`src/vector/index.ts`) redireciona para
  `mobile_guide/` toda URL sem fragmento, salvo
  `sessionStorage.skip_mobile_redirect === "true"`. O link "desktop site" do
  guia volta para `../` **sem a query string**. Por isso o `kioskCND.js`
  (`evitarGuiaMobile`, no passo síncrono, antes do bundle) grava essa marca
  em modo kiosk. Rede de segurança: `resgatarDoGuiaMobile` (primeira coisa
  em `iniciar`, antes de `resolverIntencao`, que regravaria a sessão como
  `normal`) detecta `/mobile_guide` sem `modo` na URL com intenção `kiosk`
  ainda válida na sessão, grava a marca e faz `location.replace` para a raiz
  com `modo`/`sala`/`sso`/`incorporado` da sessão. Se o `sessionStorage` não
  aceitar a marca, não redireciona (evita laço).
- Na volta do SSO o Element usa `getSSOCallbackUrl` = `window.location.href`
  com o hash trocado: a query string do link (`modo=kiosk`, sala…) volta
  junto com `loginToken`, sem fragmento.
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
  `KIOSK_CND_ORIGENS_PAI` (`&atrasoOuvinteMs=5000` simula listener atrasado).
  `google-chrome --dump-dom` não espera o Element; use CDP
  (`node --experimental-websocket`, Node 20).
- Celular: no CDP, `Emulation.setUserAgentOverride` com UA Android antes do
  `Page.navigate`. Sem SSO o kiosk sai para o provedor (`crm…`) em poucos
  segundos: `Runtime.evaluate` depois disso roda na origem do provedor (não
  dá para limpar o `localStorage` do kiosk assim). Para testar sem
  intenção salva, use um `--user-data-dir` novo.
- Sem credenciais de SSO aqui: fluxos depois do login (logado, sala pronta,
  compositor) só o usuário consegue testar.
