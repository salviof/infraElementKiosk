# ElementKiosk

Chat de atendimento (Element Web) em **modo kiosk**: o cliente abre um link, o
login por SSO acontece sozinho e a sala do chamado abre direto, mostrando só a
conversa. Pode ser aberto como página própria ou dentro de outro sistema (CRM,
portal) por um iframe.

Este README explica **como usar**. A parte de programação (como o código
funciona, papel de cada arquivo, convenções) está no [`CLAUDE.md`](CLAUDE.md).

## Sumário

1. [O link de atendimento](#1-o-link-de-atendimento)
2. [Usando dentro de um iframe](#2-usando-dentro-de-um-iframe)
3. [Acompanhando o status do kiosk no iframe](#3-acompanhando-o-status-do-kiosk-no-iframe)
4. [Instalação e configuração (administrador)](#4-instalação-e-configuração-administrador)
5. [Console do navegador (suporte)](#5-console-do-navegador-suporte)
6. [Solução de problemas](#6-solução-de-problemas)

---

## 1. O link de atendimento

### Formato

```
https://<host do kiosk>/?modo=kiosk&sso=<nome do provedor>&salaConversa=<sala codificada>
```

Exemplo pronto:

```
https://chatatendimento.casanovadigital.com.br/?modo=kiosk&sso=Casanova&salaConversa=%23chamadocliente214_ct%3Acasanovadigital.com.br
```

### Parâmetros

| Parâmetro | Como preencher | Se faltar |
| --------- | -------------- | --------- |
| `modo` | `modo=kiosk` | abre o **Element normal**, com menu e lista de salas, sem nenhuma automação |
| `sso` | **nome** do provedor de SSO, ou parte dele: `Casanova` casa com o botão "Continuar com Casanova Digital" (maiúsculas e acentos não importam) | usa o provedor padrão configurado no kiosk |
| `salaConversa` | sala do chamado, **codificada**: `#chamado214:servidor` vira `%23chamado214%3Aservidor`. Aceita apelido (`#sala:servidor`) ou id (`!id:servidor`) | faz o login e para na tela inicial |
| `incorporado` | só dentro de iframe: nome curto do sistema que incorpora, ex.: `crm` | o sistema pai não recebe o status (seção 3) |

A ordem dos parâmetros não importa.

### Codificando a sala

O `#` precisa ir como `%23` e o `:` como `%3A`. Sem isso o navegador corta a
URL no `#` e a sala se perde.

- JavaScript: `encodeURIComponent("#chamado214:servidor")`
- Java: `URLEncoder.encode("#chamado214:servidor", StandardCharsets.UTF_8)`

Resultado: `%23chamado214%3Aservidor`.

### Erros comuns

| Errado | Certo | O que acontece |
| ------ | ----- | -------------- |
| `modokiosk=true` | `modo=kiosk` | o parâmetro se chama `modo`; com outro nome abre o Element normal e **o menu à esquerda aparece** |
| `sso=1` | `sso=Casanova` | `sso` é o **nome** do provedor, não a posição. Um número só "funciona" quando há um único provedor (o kiosk clica nele por falta de opção); com dois ou mais, o login automático não acontece |
| `salaConversa=#chamado214:servidor` | `salaConversa=%23chamado214%3Aservidor` | sem codificar, a sala se perde e o kiosk para na tela inicial |

### O que o usuário vê

1. Tela de login → o kiosk clica sozinho no provedor de SSO.
2. Página do provedor (se ainda não houver sessão lá) → o usuário se
   identifica e volta.
3. O kiosk pula a verificação de dispositivo e abre a sala.
4. Fica só a conversa: sem lista de salas, sem menu lateral, sem avisos. O
   campo de digitação é arredondado e o botão de enviar fica **sempre
   visível** — verde-claro com o campo vazio, verde forte quando há texto.

Já logado, o passo 1 e o 2 não acontecem: a sala abre direto.

### Element completo (modo normal)

Para abrir o Element com todas as telas, use o link **sem** `modo=kiosk`
(ou com `modo=normal`). Nada é clicado automaticamente e o visual não muda.

---

## 2. Usando dentro de um iframe

### Passo a passo

| # | Quem faz | O quê |
| - | -------- | ----- |
| 1 | administrador do kiosk | colocar a origem exata do sistema pai (ex.: `https://crm.empresacliente.com.br` — esquema, host e porta, sem caminho) em `KIOSK_CND_ORIGENS_PAI` e recriar o container ([seção 4](#variáveis-de-ambiente)). Sem isso o navegador **não exibe** o iframe |
| 2 | integrador | montar o link da [seção 1](#1-o-link-de-atendimento) acrescentando `&incorporado=crm` |
| 3 | integrador | usar a [tag recomendada](#a-tag-recomendada) |
| 4 | integrador | (opcional) acompanhar as etapas pelo [status](#3-acompanhando-o-status-do-kiosk-no-iframe) |
| 5 | ambos | [conferir](#conferindo) no console do iframe |

> Mantenha o kiosk e o sistema pai **no mesmo domínio**
> (`chat.empresacliente.com.br` e `crm.empresacliente.com.br`). Em domínios
> diferentes o iframe vira "de terceiros": Safari e Firefox bloqueiam cookies
> e armazenamento, e o login por SSO e os downloads de arquivo falham.

### A tag recomendada

```html
<iframe id="kiosk"
        src="https://chat.empresacliente.com.br/?modo=kiosk&incorporado=crm&sso=Casanova&salaConversa=%23chamado110%3Aempresacliente.com.br"
        title="Atendimento"
        allow="microphone; camera; autoplay; clipboard-read; clipboard-write; fullscreen; display-capture"
        allowfullscreen="true"
        referrerpolicy="strict-origin-when-cross-origin"
        style="width: 100%; height: 600px; border: 0; background-color: #ffffff;"></iframe>
```

| Atributo | Por quê |
| -------- | ------- |
| `src` | o link de atendimento com `incorporado`. Dentro de HTML, `&` pode ficar como `&amp;` |
| `title` | acessibilidade: leitores de tela anunciam o iframe por esse nome |
| `allow` | o navegador bloqueia estes recursos no iframe se a página pai não delegar: `microphone` (mensagem de voz e chamadas), `camera` (vídeo), `autoplay` (sons de notificação e áudio recebido), `clipboard-read`/`clipboard-write` (copiar e colar), `fullscreen` (vídeo e imagem em tela cheia), `display-capture` (compartilhar tela). Delegue só o que o atendimento usa |
| `allowfullscreen` | o mesmo que `fullscreen` no `allow`, para navegadores antigos |
| `referrerpolicy` | envia só a origem (não o caminho com dados do seu sistema) ao abrir o kiosk |
| `style` | o iframe **precisa de altura explícita** (o padrão é 150 px). `border: 0` tira a moldura |

Não faça:

- **Não feche com `/>`** (`<iframe ... />`). Em HTML isso não fecha a tag e o
  resto da página pode ser engolido. Use sempre `></iframe>`.
- **Não use `sandbox`.** Ele desliga o service worker do Element (downloads
  de arquivos e áudios dão 404) e o armazenamento (o login não persiste). Se
  for obrigatório, inclua no mínimo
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

O bean monta a URL completa (Java 10+):

```java
public String getUrlSala() {
    String sala = "#chamado" + idChamado + ":empresacliente.com.br";
    return "https://chat.empresacliente.com.br/?modo=kiosk&incorporado=crm&sso=Casanova&salaConversa="
            + URLEncoder.encode(sala, StandardCharsets.UTF_8);
}
```

O Facelets escapa o `&` da URL vinda do bean; não monte a URL concatenando no
XHTML. Se `cc.attrs.altura` já vier com unidade (`600px`, `80vh`), tire o `px`
do estilo.

### Trocando de sala

Troque o `src` do iframe pela URL da nova sala. A página do kiosk recarrega, o
login continua valendo e a sala nova abre. Se você acompanha o status, espere
um `salaPronta` com `detalhe.sala` igual à sala pedida (não reaproveite o
status da sala anterior).

O usuário pode sair da sala clicando dentro do Element; o kiosk não avisa
isso. Se o sistema precisa garantir a sala, reatribua o `src`.

### Conferindo

Abra a página do seu sistema e o DevTools; no seletor de contexto do console
(o menu "top"), escolha o frame do kiosk:

```js
kioskCND.diagnostico().incorporacao   // "efetiva" precisa ser true
navigator.serviceWorker.controller    // não pode ser null (downloads de mídia)
```

---

## 3. Acompanhando o status do kiosk no iframe

O kiosk, dentro de um iframe autorizado, **avisa a página pai** a cada etapa
(via `postMessage`) e **responde** quando ela pergunta o status. Ele não tem
tela de carregamento: loading, mensagens e tempos de espera são decididos pelo
sistema pai.

Requisitos: origem do pai em `KIOSK_CND_ORIGENS_PAI` e link com `modo=kiosk`
e `incorporado=…`. Sem os três, nenhuma mensagem é enviada.

### Fases

| `fase`              | Significado | Terminal |
| ------------------- | ----------- | -------- |
| `iniciando`         | o kiosk carregou (a cada carregamento da página, inclusive na volta do SSO) | não |
| `login`             | tela de login ou de boas-vindas visível | não |
| `redirecionandoSso` | clicou no provedor de SSO; a página vai sair para o provedor | não |
| `logado`            | sessão ativa | não |
| `entrandoNaSala`    | navegou para a sala pedida | não |
| `salaPronta`        | sala aberta e pronta para conversar (inclui sala só de leitura) | **sim** |
| `falha`             | uma etapa desistiu: `detalhe.regra` (`loginSsoAutomatico`, `entrarNaSala`) ou `detalhe.motivo` (`salaIndisponivel`: sala inexistente ou sem acesso) | **sim** |

Sequências típicas:

```
deslogado:          iniciando → login → redirecionandoSso
volta do SSO:       iniciando → logado → entrandoNaSala → salaPronta
já logado:          iniciando → logado → entrandoNaSala → salaPronta
```

`entrandoNaSala` pode não aparecer se a página já carregar dentro da sala
(ex.: F5 no iframe).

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

Pai → kiosk (pergunta o status atual):

```js
{ canal: "kioskCND", tipo: "consultarStatus" }
```

- `versaoProtocolo`: só muda se o formato mudar de forma incompatível. Versão
  desconhecida = ignore a mensagem.
- `terminal`: `true` em `salaPronta` e `falha`; o pai pode encerrar a espera.
- `detalhe`: sempre traz `incorporado`; conforme a fase, `sala`, `regra`,
  `motivo`, `sso`. Pode ganhar campos novos.
- `em`: identifica a publicação. A resposta a uma consulta repete o último
  status com o mesmo `em` — use `fase + em` para não processar duas vezes.

### Regras para consumir

- Aceite a mensagem só se `event.origin` for a origem do kiosk,
  `event.source === iframe.contentWindow` e `data.canal === "kioskCND"`.
  Sem isso, outra página poderia forjar um `salaPronta`.
- **No `load` do iframe, consulte a cada 500 ms até ter resposta.** O kiosk só
  responde depois de carregar, e a página do iframe recarrega durante o SSO
  (cada carregamento dispara `load` de novo).
- `salaPronta` é publicada uma vez por carregamento de página; a mesma fase
  nunca é publicada duas vezes seguidas.
- Fases que cheguem depois de uma terminal (ex.: o usuário recarregou o
  iframe) são informativas.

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

`aoMudarStatus(d)` é sua: por exemplo, mostrar um loading até `d.terminal` e,
em `d.fase === "falha"`, uma mensagem de erro.

Para ver o protocolo funcionando, `exemplos/pai-teste.html` é uma página pai
de teste que lista cada status recebido. Sirva a pasta por HTTP
(`cd exemplos && python3 -m http.server 8000`) e abra
`http://localhost:8000/pai-teste.html?kiosk=<link do kiosk codificado>`; a
origem `http://localhost:8000` precisa estar em `KIOSK_CND_ORIGENS_PAI`.

---

## 4. Instalação e configuração (administrador)

### Subindo

Requisitos: Docker e um homeserver Matrix com login por SSO.

```bash
cp .env.example .env              # ajuste homeserver, marca e origens do iframe
./compilarEIniciarServico.sh      # build + container em http://localhost:8099
```

Depois de qualquer mudança de configuração, recrie o container e dê F5 no
navegador (os arquivos do kiosk não ficam em cache).

### Um container por cliente

A imagem é **a mesma para todos os clientes**; nada de cliente fica gravado
nela. Cada cliente tem seu container, no subdomínio dele:

1. **DNS e proxy**: `chat.empresacliente.com.br` apontando para o container.
   Pode haver mais de um host (ex.: cliente final e atendente) para o mesmo
   container; cada host tem login próprio no navegador.
2. **`.env` do container**: homeserver, marca, tema, origens do iframe e, se
   preciso, o provedor de SSO padrão (tabela abaixo).
3. **Ajustes do cliente (opcional)**: um `navegacaoKiosk.json` parcial montado
   em `/etc/kiosk-cnd/navegacaoKiosk.json`, mesclado sobre o da imagem
   (objetos são combinados; listas, como `regras`, substituídas inteiras).

```bash
docker run -d --env-file .env \
  -v /srv/kiosk/empresacliente/navegacaoKiosk.json:/etc/kiosk-cnd/navegacaoKiosk.json:ro \
  -p 8099:80 casanovadigital/elementkiosk
```

O `compilarEIniciarServico.sh` usa `./.env` e monta
`./configCliente/navegacaoKiosk.json` automaticamente, se existirem. O log do
container mostra o que foi aplicado: `docker logs <container> | grep kioskCND`.

### Variáveis de ambiente

Todas opcionais. Modelo comentado em `.env.example`. O `docker --env-file` não
interpreta aspas: escreva os valores crus.

| Variável | Efeito |
| -------- | ------ |
| `KIOSK_CND_HOME_SERVER_URL`  | URL do homeserver Matrix |
| `KIOSK_CND_HOME_SERVER_NAME` | domínio Matrix (`server_name`), não a URL |
| `KIOSK_CND_BRAND_NAME`       | nome exibido do serviço |
| `KIOSK_CND_BRAND_IMG_URL`    | logo da tela de login |
| `KIOSK_CND_TEMA`             | `light` ou `dark` |
| `KIOSK_CND_ORIGENS_PAI`      | origens dos sistemas que podem exibir o kiosk em iframe, separadas por vírgula (`https://crm.empresa.com.br,https://outro.empresa.com.br`). Libera o iframe no navegador **e** o envio de status. Só `http(s)://host[:porta]`, sem caminho e sem `*` (o resto é descartado com aviso no log). Vazia = nenhum iframe externo |
| `KIOSK_CND_SSO_PADRAO`       | provedor de SSO quando o link não traz `sso=` |

### Ajustes comuns no JSON do cliente

| Quero… | No `navegacaoKiosk.json` do cliente |
| ------ | ----------------------------------- |
| mostrar o botão "Entrar sem o modo kiosk" (vem desligado) | `{ "interface": { "botaoAlternarModo": { "ativo": true } } }` |
| manter a automação mas com o visual completo do Element | `{ "interface": { "aplicarCss": false } }` |
| mais detalhes no console para investigar | `{ "log": { "nivel": "debug" } }` |

Mudanças nas regras de navegação são trabalho de desenvolvimento — veja o
[`CLAUDE.md`](CLAUDE.md).

---

## 5. Console do navegador (suporte)

No terminal de atendimento, abra o DevTools (F12) → Console. Dentro de um
iframe, escolha antes o frame do kiosk no menu "top".

```js
kioskCND.diagnostico()            // modo, sala, estados da tela, situação de cada regra e do iframe
kioskCND.alternarModo("normal")   // recarrega no modo indicado ("kiosk" ou "normal")
kioskCND.reiniciar()              // roda a automação de novo do zero
kioskCND.limparSessao()           // esquece modo/sala/sso guardados do último link
kioskCND.status()                 // último status enviado à página pai (iframe)
kioskCND.ajuda()                  // lista todos os comandos
```

O que olhar no `diagnostico()`: `intencao.modo` precisa ser `kiosk`; `intencao.sala` precisa ser
a sala do link; em iframe, `incorporacao.efetiva` precisa ser `true`.

---

## 6. Solução de problemas

| Sintoma | Causa provável | O que fazer |
| ------- | -------------- | ----------- |
| Menu à esquerda e lista de salas aparecendo | link sem `modo=kiosk` (ex.: `modokiosk=true`) | corrija o link; `kioskCND.diagnostico().intencao.modo` deve ser `kiosk` |
| Fica na tela de login sem clicar no SSO | `sso=` não casa com o nome de nenhum provedor (ex.: `sso=1` com vários provedores) | use o nome do provedor ou retire `sso=` |
| Loga mas fica na tela inicial | `salaConversa` ausente ou não codificada | codifique a sala (`%23…%3A…`) |
| `falha` com `motivo: salaIndisponivel` | sala não existe ou o usuário não tem acesso | confira o endereço da sala e o convite |
| Iframe em branco / "recusou a conexão" | origem do pai fora de `KIOSK_CND_ORIGENS_PAI` | confira o log ("iframe liberado para: …"). Se um **proxy na frente** envia o próprio `frame-ancestors`, ele também precisa incluir o pai, ou não ser enviado |
| SSO falha só dentro do iframe | cookies de terceiros bloqueados (principalmente Safari) | kiosk, homeserver, provedor de SSO e pai **no mesmo site** (`*.empresacliente.com.br`). Se o Synapse mostrar "Continuar para sua conta" em branco, inclua a URL do kiosk em `sso.client_whitelist` do Synapse |
| Arquivos/áudios não abrem só no iframe (404 em `/_matrix/media/v3/download`) | service worker do Element sem controlar a página | no console do iframe, `navigator.serviceWorker.controller` não pode ser `null`. Causas: `sandbox`, kiosk em outro site, Shift+F5 |
| Microfone, câmera ou copiar/colar não funcionam só no iframe | falta o atributo `allow` | use a [tag recomendada](#a-tag-recomendada) |
| Iframe achatado (150 px) | falta `height` no estilo | defina a altura |
| No celular aparece "The desktop site does not work on mobile, please download the app" | link sem `modo=kiosk` (o Element normal manda celulares para a página de baixar o app) | use o link com `modo=kiosk`; no modo kiosk essa página é pulada e a sala abre no navegador do celular. Se ela aparecer até 5 minutos depois de abrir um link `modo=kiosk`, o kiosk volta sozinho para esse link. Se continuar aparecendo, confira se o servidor está com a imagem atualizada (veja abaixo) e abra o link de novo, em vez de reabrir a aba ou o endereço sugerido pelo navegador |
| Conferir se o servidor está com a correção do celular | — | abra `https://<subdomínio>/kioskCND.js` e procure `resgatarDoGuiaMobile`; se não achar, a imagem publicada é anterior à correção |
| Nenhuma mensagem de status chega | falta `modo=kiosk` ou `incorporado=` no link, ou origem do pai não liberada | no console do iframe, `kioskCND.diagnostico().incorporacao.efetiva` deve ser `true` |

Testado em navegadores baseados em Chromium.
