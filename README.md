# ElementKiosk

Element Web auto-hospedado em **modo kiosk de atendimento**: o cliente abre um
link, o login por SSO acontece sozinho e a sala do chamado abre direto.

A automação é declarativa: `buildKiosk/kioskCND.js` é só o motor, e todas as
regras de navegação ficam em **`buildKiosk/navegacaoKiosk.json`**. Mudar
comportamento normalmente significa editar apenas esse JSON.

> **Vai colocar o kiosk dentro de outro sistema (CRM, portal)?** Leia
> [Incorporando o kiosk em um iframe](#incorporando-o-kiosk-em-um-iframe) e
> [Consumindo o status do kiosk em um iframe](#consumindo-o-status-do-kiosk-em-um-iframe).

---

## URL de atendimento

```
https://chat.casanovadigital.com.br/?salaConversa=%23chamadocliente110_ct%3Acasanovadigital.com.br&modo=kiosk&sso=Casanova
```

| Parâmetro      | Obrigatório | Efeito                                                                 |
| -------------- | ----------- | ---------------------------------------------------------------------- |
| `salaConversa` | não         | sala aberta após o login (apelido `#sala:servidor` ou id `!id:servidor`) |
| `modo`         | não         | `kiosk` (automação + interface reduzida) ou `normal` (Element completo) |
| `sso`          | não         | provedor de SSO; casa com o `aria-label` do botão                      |
| `incorporado`  | não         | nome do sistema que incorpora o kiosk num iframe (ex.: `crm`); liga a publicação de status para a página pai — veja [Consumindo o status do kiosk em um iframe](#consumindo-o-status-do-kiosk-em-um-iframe) |

**Sem `modo` na URL o resultado é o Element normal** (`padroes.modo` =
`normal`): nada é clicado e o CSS do kiosk não vale. O modo kiosk é sempre
explícito, com `&modo=kiosk`. Sem `sso`, vale `padroes.sso` (hoje `Casanova`,
ou o valor de `KIOSK_CND_SSO_PADRAO`).

O valor de `salaConversa` pode ir codificado na URL (`%23` = `#`, `%3A` = `:`) —
o motor decodifica e monta o hash no formato que o Element entende.

### Modo normal

É o padrão: basta abrir a URL sem `modo` (ou com `?modo=normal`). Além disso, o
kiosk mostra um botão discreto no canto inferior direito (**"Entrar sem o modo
kiosk"**) que recarrega a mesma tela sem automação e sem o CSS de kiosk. No modo
normal o botão inverte e oferece voltar ao kiosk. Textos e ativação ficam em
`interface.botaoAlternarModo`. Dentro de um iframe com incorporação efetiva o
`<html>` recebe `kioskCND--incorporado` e o botão é escondido.

### Desativar o CSS

O `kioskCND.css` é o que esconde o painel esquerdo e deixa só o chat, e ele
**só vale no modo kiosk** — todas as regras são escopadas em
`html.kioskCND--kiosk`, classe que o motor aplica apenas quando
`modo=kiosk`. No modo normal o Element aparece inteiro, com menu e lista de
salas.

Para desligar o CSS **também no modo kiosk** (mantendo os cliques automáticos e
a entrada na sala, mas com a interface completa do Element), em
`navegacaoKiosk.json`:

```json
"interface": { "aplicarCss": false }
```

Com isso nenhuma classe de modo entra no `<html>` e o `kioskCND.css` deixa de
ter efeito — só o botão de troca de modo continua estilizado.

### Depuração no terminal de atendimento

No console do navegador:

```js
kioskCND.ajuda()                  // lista os comandos disponíveis
kioskCND.diagnostico()            // modo, sala, origem da config, estados e situação de cada regra
kioskCND.avaliarEstado("logado")  // avalia um estado agora
kioskCND.inspecionar("button")    // o que o seletor encontra, com o nome acessível que o filtro compara
kioskCND.testarRegra("entrarNaSala") // roda a regra já, ignorando umaVez e limite de tentativas
kioskCND.alternarModo("normal")   // recarrega a página no modo indicado ("kiosk" ou "normal")
kioskCND.reiniciar()              // zera contadores e roda as regras de novo
kioskCND.recarregarConfig()       // busca o navegacaoKiosk.json de novo
kioskCND.limparSessao()           // apaga a intenção (modo/sala/sso) guardada
kioskCND.parar()
kioskCND.status()                 // último status publicado para a página pai (iframe)
kioskCND.publicarStatus("login", { teste: true }) // publica uma fase à mão (só se incorporado)
```

O `diagnostico()` traz também `incorporacao`: se está ativa, as origens pai,
se a página está num iframe, o valor de `incorporado`, se a incorporação é
**efetiva**, se o listener de consultas foi registrado e o `statusAtual`.

#### Ajustar regras sem rebuild

Dá para testar mudanças no `navegacaoKiosk.json` direto no terminal, sem
recriar o container:

```js
kioskCND.ajustarConfig({ log: { nivel: "debug" } })  // remendo sobre a config atual
kioskCND.aplicarConfig(objetoOuTextoJson)            // substitui a config inteira
kioskCND.salvarConfig()          // guarda a config atual no localStorage (sobrevive a F5 e ao SSO)
kioskCND.exportarConfig()        // texto pronto para colar em navegacaoKiosk.json
kioskCND.limparConfig()          // descarta a temporária e volta ao arquivo
```

`aplicarConfig`/`ajustarConfig` aceitam `{ persistir: true }` como segundo
argumento. A config persistida fica em `sessao.chaveConfigTemporaria`
(padrão `kioskCND:configTemporaria`) e expira após
`sessao.validadeConfigTemporariaMs` (padrão 24 h). Enquanto ela estiver valendo,
o console mostra um aviso e o `<html>` recebe `data-kiosk-cnd-config="temporaria"`.
Isso fica **por navegador**: lembre de passar a versão final para o arquivo
(`exportarConfig()`) e rodar `limparConfig()` no terminal.

---

## Arquivos

| Arquivo                        | Papel                                                                |
| ------------------------------ | -------------------------------------------------------------------- |
| `buildKiosk/navegacaoKiosk.json` | **regras de navegação** (o que editar no dia a dia)                |
| `buildKiosk/kioskCND.js`       | motor que interpreta o JSON                                          |
| `buildKiosk/kioskCND.css`      | estilo do kiosk (escopado em `html.kioskCND--kiosk`)                 |
| `buildKiosk/config.json`       | configuração do Element (homeserver, marca, tema)                    |
| `buildKiosk/entrypoint.sh`     | hook `/docker-entrypoint.d/19-kiosk-cnd.sh` (variáveis de ambiente e configuração por cliente) |
| `buildKiosk/Dockerfile`        | build sobre `vectorim/element-web`                                   |
| `compilarEIniciarServico.sh`   | rebuild + restart do container de laboratório                        |
| `configCliente/navegacaoKiosk.json` | (opcional, fora da imagem) ajustes do cliente montados no container |
| `exemplos/pai-teste.html`      | página pai de teste do protocolo de status (fora da imagem)          |

---

## navegacaoKiosk.json

### Blocos de configuração

```jsonc
{
  "parametrosUrl": { "sala": "salaConversa", "modo": "modo", "sso": "sso", "incorporado": "incorporado" },
  "padroes":       { "modo": "normal", "sso": "Casanova", "sala": "" },
  "modosValidos":  ["kiosk", "normal"],

  // A intenção (modo/sala/sso) é guardada aqui para sobreviver ao
  // redirecionamento do SSO, caso o provedor descarte a query string.
  // Com somenteDuranteLogin (padrão), o MODO só é herdado da sessão enquanto
  // existe um login em andamento; fora disso, URL sem ?modo= = Element normal.
  "sessao": {
    "armazenamento": "localStorage",
    "chave": "kioskCND:intencao",
    "validadeMs": 300000,
    "somenteDuranteLogin": true,
    // config injetada pelo console (ver "Ajustar regras sem rebuild")
    "chaveConfigTemporaria": "kioskCND:configTemporaria",
    "validadeConfigTemporariaMs": 86400000
  },

  "log": { "ativo": true, "prefixo": "kioskCND", "nivel": "info" },

  "polling": {
    "intervaloInicialMs": 250,   // ritmo após cada ação
    "intervaloMaximoMs": 3000,   // ritmo quando nada acontece
    "fatorBackoff": 1.4,
    "duracaoMaximaMs": 0,        // 0 = sem limite de tempo
    "observarMutacoes": true,    // reage a mudanças de DOM, não só ao timer
    "debounceMutacaoMs": 120
  },

  "interface": {
    "classeBase": "kioskCND",
    "classePorModo": { "kiosk": "kioskCND--kiosk", "normal": "kioskCND--normal" },
    "aplicarCss": true,          // false = kioskCND.css sem efeito, automação intacta
    "botaoAlternarModo": { "ativo": true, "classe": "kioskCND_botaoModo", "porModo": { } }
  },

  // Kiosk dentro de um iframe de outro sistema (ver "Consumindo o status...").
  "incorporacao": {
    "ativo": true,
    "origensPai": [],            // preenchido por KIOSK_CND_ORIGENS_PAI no container
    "canal": "kioskCND"
  }
}
```

`nivel` do log: `silencioso`, `erro`, `aviso`, `info`, `debug`.

`incorporacao`:

| Campo        | Significado |
| ------------ | ----------- |
| `ativo`      | `false` desliga toda a publicação de status, mesmo dentro de iframe |
| `origensPai` | origens exatas (`https://host[:porta]`) autorizadas a receber status e a consultar. Nunca `"*"`. **Não fixe aqui**: o entrypoint preenche com `KIOSK_CND_ORIGENS_PAI`. Lista vazia = incorporação desligada |
| `canal`      | valor do campo `canal` das mensagens; o pai filtra por ele |

A incorporação só é **efetiva** quando tudo vale ao mesmo tempo: `ativo`,
`origensPai` não vazia, `modo=kiosk`, `incorporado` presente na URL (ou na
sessão, durante o login por SSO — mesma regra do `modo`) e a página está dentro
de um iframe. Fora disso o kiosk não registra listener, não envia nada e não
executa as regras de status.

### Estados

Estado = como reconhecer, olhando o DOM/URL, em que ponto o Element está.
Cada estado é verdadeiro quando **todas** as condições declaradas valem:

| Campo                       | Significado                                                      |
| --------------------------- | ---------------------------------------------------------------- |
| `qualquerSeletor`           | pelo menos um desses seletores existe                            |
| `qualquerChaveArmazenamento`| ou pelo menos uma dessas chaves existe no `localStorage`         |
| `todosSeletores`            | todos precisam existir                                           |
| `nenhumSeletor`             | nenhum pode existir                                              |
| `hashContem` / `hashNaoContem` | trecho do hash da URL                                         |

`qualquerSeletor` e `qualquerChaveArmazenamento` formam **uma única** evidência
(basta um dos dois casar). É assim que `logado` funciona: alguma tela interna
visível **ou** credencial guardada, e nenhuma tela de autenticação na frente.

Estados declarados: `logado`, `telaLogin`, `telaBoasVindas`, `naSala`,
`verificacaoPendente` e, para o status do iframe:

| Estado             | Verdadeiro quando |
| ------------------ | ----------------- |
| `salaPronta`       | `.mx_RoomView` + `.mx_RoomView_messagePanel` e um compositor: `.mx_SendMessageComposer`/`.mx_BasicMessageComposer_input`, ou o aviso de sem permissão (`.mx_MessageComposer_noperm_error`) ou de sala substituída (`.mx_MessageComposer_roomReplaced_header`) — assim sala só de leitura não fica esperando para sempre. Sem `.mx_RoomPreviewBar` |
| `salaIndisponivel` | `.mx_RoomView` com `.mx_RoomPreviewBar` sem botão primário e sem spinner (sala inexistente ou sem acesso) |

Classes conferidas no bundle do Element v1.12.26.

### Regras

```jsonc
{
  "id": "entrarNaSala",                  // obrigatório e único
  "descricao": "…",                      // documentação, ignorada pelo motor
  "ativo": true,                          // false = desligada
  "quando": {
    "modos": ["kiosk"],                  // ou "*"
    "requerParametros": ["sala"],        // só roda se a URL/sessão trouxe isso
    "incorporado": true,                 // só com incorporação efetiva (iframe autorizado)
    "estados": { "logado": true, "naSala": false },
    "urlContem": "…", "urlNaoContem": "…",
    "hashContem": "…", "hashNaoContem": "…", "hashIgual": "…",
    "seletorExiste": ".x",               // string ou lista (todos)
    "seletorAusente": ".y",              // string ou lista (nenhum)
    "regrasConcluidas": ["outraRegra"]
  },
  "acoes": [ { "tipo": "navegarHash", "valor": "#/room/{{sala}}", "reemitirSeIgual": true } ],
  "umaVez": false,                        // padrão true
  "atrasoInicialMs": 400,                 // espera após a condição passar a valer
  "tentativasMaximas": 20,
  "esperaEntreTentativasMs": 1500,
  "aoAtingirLimite": [ { "tipo": "publicarStatus", "fase": "falha" } ]
}
```

`aoAtingirLimite` (opcional): ações executadas **uma única vez** quando a regra
esgota `tentativasMaximas` com a condição ainda valendo (no mesmo momento do
aviso "atingiu o limite" no console).

Nos textos valem os marcadores `{{sala}}`, `{{sso}}`, `{{modo}}` e
`{{incorporado}}`.

Ações disponíveis:

| `tipo`             | Campos                                                     | O que faz |
| ------------------ | ---------------------------------------------------------- | --------- |
| `clicar`           | `seletor`, `filtro`, `indice`, `exigirVisivel`             | clica no primeiro alvo |
| `navegarHash`      | `valor`, `reemitirSeIgual`                                 | troca o hash; se já for igual e `reemitirSeIgual`, força o roteador do Element a reprocessar |
| `marcarSessao`     | `dados`                                                    | anota dados na sessão (ex.: `loginIniciado`) |
| `recarregarPagina` | —                                                          | `location.reload()` |
| `log`              | `mensagem`                                                 | escreve no console |
| `parar`            | —                                                          | encerra a automação |
| `publicarStatus`   | `fase`, `detalhe`                                          | publica a fase para a página pai (iframe). Strings de `detalhe` passam pelos marcadores. Sempre "dá certo" (não interrompe a cadeia); sem incorporação efetiva só registra em `debug` |

O `filtro` do `clicar` é o que escolhe o provedor de SSO:

```json
"filtro": { "atributo": "aria-label", "contem": "{{sso}}", "quandoNaoEncontrar": "unico" }
```

- compara sem acentos e sem diferenciar maiúsculas (`Casanova` casa com
  `"Continuar com Casanova Digital"`);
- `contem` (padrão) ou `igual`;
- sem `atributo`, compara o texto do elemento;
- `quandoNaoEncontrar`: `ignorar` (não clica), `unico` (só clica se existir uma
  única opção) ou `primeiro` (clica no primeiro — evite com vários provedores,
  pois loga no provedor errado).

### Regras que já vêm configuradas

| id                            | Para que serve |
| ----------------------------- | -------------- |
| `mobileGuideParaDesktop`      | sai da página "baixe o app" (`/mobile_guide`) |
| `irParaTelaLogin`             | da tela de boas-vindas vai para `#/login`, onde ficam os botões de SSO |
| `loginSsoAutomatico`          | clica no provedor de SSO pedido em `?sso=` |
| `pularVerificacaoDispositivo` | fecha o pedido de verificação de dispositivo |
| `confirmarPularVerificacao`   | confirma "verificar mais tarde" |
| `entrarNaSala`                | abre `?salaConversa=` e insiste se o Element devolver para a home |
| `aceitarConviteDaSala`        | aceita convite / entra na sala quando aparece a barra de prévia |
| `encerrarFluxoDeLogin`        | apaga a marca `loginIniciado` depois do login concluído |
| `fecharDialogosGenericos`     | exemplo desligado (`"ativo": false`) |
| `statusLogin`                 | iframe: publica `login` (tela de login/boas-vindas) |
| `statusLogado`                | iframe: publica `logado` |
| `statusSalaPronta`            | iframe: publica `salaPronta` com `detalhe.sala` |
| `statusSalaIndisponivel`      | iframe: publica `falha` (`detalhe.motivo = "salaIndisponivel"`) após 5 s de sala inexistente/sem acesso |

As regras de status usam `"incorporado": true`, `requerParametros:
["incorporado"]` e **`umaVez: true` obrigatório**: toda regra executada volta o
polling para o intervalo inicial, e uma regra de status repetida deixaria o
kiosk em polling rápido para sempre. Além delas, `loginSsoAutomatico` publica
`redirecionandoSso` depois do clique e `entrarNaSala` publica `entrandoNaSala`
depois de navegar; as duas publicam `falha` (com `detalhe.regra`) em
`aoAtingirLimite`.
---

## Build e execução

```bash
./compilarEIniciarServico.sh          # rebuild + restart em http://localhost:8099
```

O build valida os JSON com `jq` e falha se algum estiver quebrado; também
confere que o `<head>` do Element recebeu o `kioskCND.js`.

A imagem base é a oficial `vectorim/element-web` (roda como usuário `nginx`,
serve `/app`). O `ENTRYPOINT` original é preservado: a customização entra como
hook `/docker-entrypoint.d/19-kiosk-cnd.sh`, e a injeção do JS/CSS acontece no
build — em execução `/app` é somente leitura.

`kioskCND.js`, `kioskCND.css` e `navegacaoKiosk.json` são servidos com
`Cache-Control: no-cache`, então basta recriar o container e dar F5 no terminal.

O `navegacaoKiosk.json` servido é montado pelo entrypoint ao subir o container,
em `/tmp/element-web-config/` (veja [Implantação por cliente](#implantação-por-cliente-saas)).
Se algo der errado, o nginx cai no arquivo original da imagem.

### Variáveis de ambiente (opcionais)

Se existir um `.env` na raiz (veja `MODELO_ENV.sh` / `.env.example`), ele é
passado ao container. Estas sobrescrevem o `config.json` servido:

| Variável                     | Campo do config.json                                |
| ---------------------------- | --------------------------------------------------- |
| `KIOSK_CND_HOME_SERVER_URL`  | `default_server_config."m.homeserver".base_url`     |
| `KIOSK_CND_HOME_SERVER_NAME` | `default_server_config."m.homeserver".server_name`  |
| `KIOSK_CND_BRAND_NAME`       | `brand`                                             |
| `KIOSK_CND_BRAND_IMG_URL`    | `branding.auth_header_logo_url`                     |
| `KIOSK_CND_TEMA`             | `default_theme` (`light` \| `dark`)                  |

E estas, o `navegacaoKiosk.json` servido e o nginx:

| Variável                | Efeito |
| ----------------------- | ------ |
| `KIOSK_CND_ORIGENS_PAI` | origens dos sistemas que incorporam o kiosk em iframe, separadas por vírgula (`https://crm.empresa.com.br,https://outro.empresa.com.br`). Vira `incorporacao.origensPai` **e** o cabeçalho `Content-Security-Policy: frame-ancestors 'self' <origens>`. Aceita só `http(s)://host[:porta]`; o resto (caminho, `*`, lixo) é descartado com aviso no log. Vazia = nenhum cabeçalho e nenhuma publicação de status |
| `KIOSK_CND_SSO_PADRAO`  | `padroes.sso` (provedor quando a URL não traz `?sso=`) |

---

## Implantação por cliente (SaaS)

A imagem é **a mesma para todos os clientes**; nada de cliente fica gravado
nela. Cada cliente tem seu container, num subdomínio dele, e o que muda vem de
fora:

1. **DNS e proxy**: `chat.empresacliente.com.br` (pode haver mais de um host —
   ex.: um para o cliente final e outro para o atendente — apontando para o
   mesmo container; cada host tem login e armazenamento próprios no navegador).
2. **`.env` do container**: homeserver, marca, tema, `KIOSK_CND_ORIGENS_PAI`
   (o CRM do cliente, ex.: `https://crm.empresacliente.com.br`) e, se preciso,
   `KIOSK_CND_SSO_PADRAO`.
3. **Ajustes de navegação do cliente (opcional)**: um `navegacaoKiosk.json`
   parcial montado em `/etc/kiosk-cnd/navegacaoKiosk.json`. Ele é mesclado
   sobre o da imagem: objetos são combinados e listas (como `regras`)
   substituídas inteiras — para mexer numa regra, mande a lista completa
   (`kioskCND.exportarConfig()` ajuda a gerar). O `compilarEIniciarServico.sh`
   monta `./configCliente/navegacaoKiosk.json` automaticamente se existir.

   ```bash
   docker run -d --env-file .env \
     -v /srv/kiosk/empresacliente/navegacaoKiosk.json:/etc/kiosk-cnd/navegacaoKiosk.json:ro \
     -p 8099:80 casanovadigital/elementkiosk
   ```

   Ordem de aplicação: imagem → arquivo do cliente → variáveis. O log do
   container mostra cada passo (`docker logs <container> | grep kioskCND`).

Mantenha o kiosk **no mesmo site** do CRM (`*.empresacliente.com.br`): assim o
iframe não é "de terceiros" e cookies, SSO, armazenamento e o service worker do
Element (que autentica os downloads de mídia) funcionam em todos os
navegadores. Veja [Solução de problemas](#solução-de-problemas).

---

## Incorporando o kiosk em um iframe

Para quem vai exibir o kiosk dentro de outro sistema. Em 3 passos:

1. **Peça a liberação da sua origem** a quem administra o kiosk: a origem
   exata da página que terá o iframe (ex.: `https://crm.empresacliente.com.br`
   — esquema, host e porta, sem caminho) entra em `KIOSK_CND_ORIGENS_PAI` e o
   container é recriado. Sem isso o navegador **não exibe** o iframe e o kiosk
   não envia status.
2. **Monte a URL** do kiosk (abaixo).
3. **Use a tag recomendada** (abaixo), com os atributos de permissão.

> Mantenha o kiosk e o seu sistema **no mesmo domínio**
> (`chat.empresacliente.com.br` e `crm.empresacliente.com.br`). Em domínios
> diferentes o iframe vira "de terceiros": o Safari e o Firefox bloqueiam
> cookies e armazenamento, e o login por SSO e os downloads de arquivo falham.

### A URL

```
https://chat.empresacliente.com.br/?modo=kiosk&incorporado=crm&salaConversa=%23chamado110%3Aempresacliente.com.br
```

| Parâmetro      | Valor | Para quê |
| -------------- | ----- | -------- |
| `modo`         | `kiosk` (obrigatório no iframe) | login automático, entrada na sala e interface reduzida ao chat |
| `incorporado`  | nome curto do seu sistema, ex.: `crm` (obrigatório para receber status) | liga a publicação de status e esconde o botão "Entrar sem o modo kiosk" |
| `salaConversa` | sala do atendimento, **codificada** | sala aberta depois do login |
| `sso`          | opcional | provedor de SSO, se não for o padrão do kiosk |

Codifique a sala, senão o `#` é lido como início do fragmento e a sala se perde:

- JavaScript: `encodeURIComponent("#chamado110:empresacliente.com.br")`
- Java: `URLEncoder.encode("#chamado110:empresacliente.com.br", StandardCharsets.UTF_8)`

Resultado: `%23chamado110%3Aempresacliente.com.br`.

### A tag recomendada

```html
<iframe id="kiosk"
        src="https://chat.empresacliente.com.br/?modo=kiosk&incorporado=crm&salaConversa=%23chamado110%3Aempresacliente.com.br"
        title="Atendimento"
        allow="microphone; camera; autoplay; clipboard-read; clipboard-write; fullscreen; display-capture"
        allowfullscreen="true"
        referrerpolicy="strict-origin-when-cross-origin"
        style="width: 100%; height: 600px; border: 0; background-color: #ffffff;"></iframe>
```

| Atributo | Por quê |
| -------- | ------- |
| `src` | a URL montada acima. Dentro de HTML, `&` pode ficar como `&amp;` |
| `title` | acessibilidade: leitores de tela anunciam o iframe por esse nome |
| `allow` | o kiosk está em **outra origem** que o seu sistema, e o navegador bloqueia estes recursos dentro do iframe se a página pai não delegar: `microphone` (mensagem de voz e chamadas), `camera` (vídeo), `autoplay` (sons de notificação e áudio recebido), `clipboard-read`/`clipboard-write` (copiar e colar), `fullscreen` (vídeo e imagem em tela cheia), `display-capture` (compartilhar tela em chamada). Delegue só o que o seu atendimento usa |
| `allowfullscreen` | o mesmo que `fullscreen` no `allow`, para navegadores mais antigos |
| `referrerpolicy` | envia só a origem (não o caminho com dados do seu sistema) ao abrir o kiosk |
| `style` | o iframe **precisa de altura explícita** (o padrão é 150 px). `border: 0` tira a moldura |

Não faça:

- **Não feche com `/>`** (`<iframe ... />`). Em HTML isso não fecha a tag, e o
  resto da página pode ser engolido. Use sempre `></iframe>`.
- **Não use `sandbox`.** Ele desliga o service worker do Element (os
  downloads de arquivos e áudios passam a dar 404) e o armazenamento (o login
  não persiste). Se for obrigatório, inclua no mínimo
  `allow-same-origin allow-scripts allow-forms allow-popups allow-downloads`.

### Em JSF/Facelets

```xml
<iframe id="canalRC"
        src="#{servicoChatView.urlSala}"
        title="Atendimento"
        allow="microphone; camera; autoplay; clipboard-read; clipboard-write; fullscreen; display-capture"
        allowfullscreen="true"
        referrerpolicy="strict-origin-when-cross-origin"
        style="width: #{paginaAtual.sessao.telaUsuario.umMobile ? '100%' : '90%'}; height: #{cc.attrs.altura}px; border: 0; background-color: #ffffff;"></iframe>
```

`urlSala` deve devolver a URL completa, com `modo=kiosk`, `incorporado=crm` e a
sala codificada com `URLEncoder`. Se `cc.attrs.altura` já vier com unidade
(`600px`, `80vh`), tire o `px` do estilo.

### Conferindo

Abra a página do seu sistema, o DevTools e, no seletor de contexto do console
(o menu "top"), escolha o frame do kiosk:

```js
kioskCND.diagnostico().incorporacao   // "efetiva" precisa ser true
navigator.serviceWorker.controller    // não pode ser null (downloads de mídia)
```

Com o iframe funcionando, o próximo passo é acompanhar em que etapa o kiosk
está — seção seguinte.

---

## Consumindo o status do kiosk em um iframe

Para quem integra o kiosk em outro sistema (ex.: um CRM). Aqui está **só** como
receber e consultar o status; loading, frases, estilo e tempos de espera são
decisão de quem consome.

### Visão geral

O kiosk, dentro de um iframe autorizado, **publica** cada mudança de etapa para
a página pai via `postMessage` e **responde** a consultas de status. Ele não
tem nenhuma interface de loading.

### Pré-requisitos

O iframe configurado como em
[Incorporando o kiosk em um iframe](#incorporando-o-kiosk-em-um-iframe): sua
origem em `KIOSK_CND_ORIGENS_PAI` e a URL com `modo=kiosk` e `incorporado=…`.
Sem esses três itens o kiosk não envia nenhuma mensagem.

### Fases

| `fase`              | Significado | Terminal |
| ------------------- | ----------- | -------- |
| `iniciando`         | o kiosk carregou a configuração (a cada carregamento da página, inclusive na volta do SSO) | não |
| `login`             | tela de login ou de boas-vindas visível | não |
| `redirecionandoSso` | clicou no provedor de SSO; a página vai sair para o provedor | não |
| `logado`            | sessão ativa | não |
| `entrandoNaSala`    | navegou para a sala pedida | não |
| `salaPronta`        | sala aberta e pronta para conversar (inclui sala só de leitura) | **sim** |
| `falha`             | uma etapa essencial desistiu: `detalhe.regra` diz qual (`loginSsoAutomatico`, `entrarNaSala`) | **sim** |

Sequências típicas: deslogado → `iniciando`, `login`, `redirecionandoSso`; na
volta do SSO → `iniciando`, `logado`, `entrandoNaSala`, `salaPronta`. Já logado
→ `iniciando`, `logado`, `entrandoNaSala`, `salaPronta`. `entrandoNaSala` pode
não aparecer se a página já carregar dentro da sala (ex.: F5 no iframe).

### Mensagens

Kiosk → pai:

```js
{
  canal: "kioskCND",
  tipo: "status",
  versaoProtocolo: 1,
  fase: "salaPronta",
  terminal: true,
  detalhe: { sala: "#chamado110:empresacliente.com.br", incorporado: "crm" },
  em: 1734450000000          // Date.now() de quando a fase foi publicada
}
```

Pai → kiosk:

```js
{ canal: "kioskCND", tipo: "consultarStatus" }
```

- `versaoProtocolo`: muda só se o formato mudar de forma incompatível.
  Versão desconhecida = trate como incompatível e ignore.
- `terminal`: `true` em `salaPronta` e `falha`; o pai pode encerrar a espera.
- `detalhe`: informativo e extensível. Sempre traz `incorporado`; conforme a
  fase, `sala`, `regra`, `motivo`, `sso`.
- `em`: identifica a publicação. A resposta a uma consulta repete o último
  status com o mesmo `em` — use `fase + em` para não processar duas vezes.

### Como consumir

- Escute `message` e aceite só se `event.origin` for a origem do kiosk,
  `event.source === iframe.contentWindow` e `data.canal === "kioskCND"`.
- **Consulte no `load` do iframe e repita até ter resposta** (ex.: a cada
  500 ms). O kiosk só responde depois de carregar a própria configuração, e a
  página do iframe recarrega durante o SSO — cada carregamento dispara `load`
  de novo. A consulta também cobre o caso de o listener do pai ser registrado
  depois da primeira publicação.
- `salaPronta` é publicada **uma vez por carregamento de página**. Fases que
  cheguem depois de uma fase terminal (ex.: o usuário recarregou o iframe) são
  informativas.
- O kiosk não publica a mesma fase duas vezes seguidas.

### Exemplo mínimo

```html
<iframe id="kiosk" title="Atendimento"
        allow="microphone; camera; autoplay; clipboard-read; clipboard-write; fullscreen; display-capture"
        allowfullscreen="true"
        referrerpolicy="strict-origin-when-cross-origin"
        style="width: 100%; height: 600px; border: 0;"></iframe>
<script>
  (function () {
    var URL_KIOSK = "https://chat.empresacliente.com.br/?modo=kiosk&incorporado=crm&salaConversa=" +
        encodeURIComponent("#chamado110:empresacliente.com.br");
    var ORIGEM_KIOSK = new URL(URL_KIOSK).origin;
    var iframe = document.getElementById("kiosk");
    var ultimo = "", respondeu = false, repeticao = null;

    window.addEventListener("message", function (evento) {
      if (evento.origin !== ORIGEM_KIOSK || evento.source !== iframe.contentWindow) return;
      var d = evento.data;
      if (!d || d.canal !== "kioskCND" || d.tipo !== "status") return;
      if (d.versaoProtocolo !== 1) return;          // versão desconhecida
      respondeu = true;
      if (d.fase + "@" + d.em === ultimo) return;   // resposta repetida
      ultimo = d.fase + "@" + d.em;
      aoMudarStatus(d);                              // implementada pelo integrador
    });

    iframe.addEventListener("load", function () {
      respondeu = false;
      clearInterval(repeticao);
      repeticao = setInterval(function () {
        if (respondeu) return clearInterval(repeticao);
        iframe.contentWindow.postMessage({ canal: "kioskCND", tipo: "consultarStatus" }, ORIGEM_KIOSK);
      }, 500);
    });

    iframe.src = URL_KIOSK;
  })();
</script>
```

`exemplos/pai-teste.html` é a versão completa para teste: lista cada status na
tela e no console (sirva por HTTP e passe `?kiosk=<URL codificada>`;
`&atrasoOuvinteMs=5000` simula listener atrasado).

### Segurança

- **Validar `origin` e `source`**: qualquer janela pode mandar `postMessage`
  para o pai. Sem a validação, outra página (ou outro iframe) poderia forjar
  um `salaPronta`.
- **O kiosk nunca usa `"*"`**: envia para cada origem de `origensPai` (o
  navegador descarta em silêncio onde não bate) e responde consultas só para a
  origem de quem perguntou, se ela estiver na lista e for o próprio pai. Assim
  um site qualquer que incorpore o kiosk não recebe sala nem etapa.

### Solução de problemas

- **Iframe em branco / "recusou a conexão"**: cabeçalho `frame-ancestors` ou
  `X-Frame-Options`. Confira `KIOSK_CND_ORIGENS_PAI` (log do container: "iframe
  liberado para: …"). Se houver um **proxy na frente** enviando o próprio
  `frame-ancestors`, o navegador aplica os dois: o do proxy também precisa
  incluir o CRM, ou não ser enviado.
- **SSO falha só dentro do iframe**: cookies de terceiros bloqueados
  (principalmente Safari). Mantenha kiosk, homeserver, provedor de SSO e pai
  **no mesmo site** (`*.empresacliente.com.br`). Se o Synapse mostrar a página
  "Continuar para sua conta" em branco, inclua a URL do kiosk em
  `sso.client_whitelist` do Synapse (essa página não pode ser exibida em iframe).
- **Arquivos/áudios não abrem só no iframe** (404 em
  `/_matrix/media/v3/download`): o service worker do Element, que autentica a
  mídia, não está controlando a página. No console do iframe,
  `navigator.serviceWorker.controller` não pode ser `null`. Causas: `sandbox`
  no iframe, kiosk em outro site, ou recarregamento forçado (Shift+F5).
- **Microfone, câmera ou copiar/colar não funcionam só no iframe**: falta o
  atributo `allow` na tag (veja [A tag recomendada](#a-tag-recomendada)).
- **Iframe aparece achatado (150 px de altura)**: falta `height` no estilo.
- **Nenhuma mensagem chega**: confira na URL do iframe `modo=kiosk` e
  `incorporado=…`; a origem exata do pai (esquema, host e porta) em
  `KIOSK_CND_ORIGENS_PAI`; e, no console **do iframe**,
  `kioskCND.diagnostico().incorporacao` — `efetiva` precisa ser `true`.

---

## Notas de implementação

- **Hash da sala:** o Element lê o trecho depois de `#/room/` **cru**, sem
  decodificar. `#/room/%23sala%3Aservidor` não funciona; tem que ser
  `#/room/#sala:servidor`. Era a causa do kiosk logar e ficar parado na home.
- **Voltar do SSO:** o Element monta a URL de retorno a partir da URL atual, e
  os parâmetros do kiosk sobrevivem ao redirecionamento. Como alguns provedores
  descartam a query string, a intenção também fica no `localStorage` por 5
  minutos (`sessao.validadeMs`). Para o padrão continuar sendo o Element normal,
  o *modo* só é retomado da sessão enquanto há login em andamento — marca
  `loginIniciado`, posta pela regra de SSO e apagada por `encerrarFluxoDeLogin`.
- **`screenAfterLogin`:** o Element só considera o fragmento presente no
  carregamento da página, por isso a sala é aberta pelo motor (com repetição)
  em vez de confiar no roteador dele.
- **Seletores conferidos** na versão da imagem base. Ao subir a versão do
  Element, vale rodar `kioskCND.diagnostico()` e checar se algum estado ficou
  falso — costuma ser renomeação de classe.

Testado em navegadores baseados em Chromium.
