#!/bin/sh
#
# Instalado como /docker-entrypoint.d/19-kiosk-cnd.sh (veja o Dockerfile).
#
# Roda dentro do entrypoint oficial do nginx, depois do script 18 da imagem do
# Element - que copia /app/config*.json para /tmp/element-web-config, de onde o
# config.json e realmente servido.
#
# A injecao do kioskCND.js/kioskCND.css acontece no build, porque /app e
# somente leitura para o usuario nginx. Aqui apenas aplicamos, quando
# informadas, variaveis de ambiente sobre o config.json servido. Todas sao
# opcionais - sem nenhuma delas vale o config.json do build.
#
#   KIOSK_CND_HOME_SERVER_URL   ex.: https://matrix.exemplo.com.br
#   KIOSK_CND_HOME_SERVER_NAME  dominio matrix, ex.: exemplo.com.br
#   KIOSK_CND_BRAND_NAME        nome exibido do servico
#   KIOSK_CND_BRAND_IMG_URL     logo da tela de login
#   KIOSK_CND_TEMA              light | dark
#
# Configuracao do kiosk por cliente (cada cliente tem seu container):
#
#   KIOSK_CND_ORIGENS_PAI       origens dos sistemas que incorporam o kiosk em
#                               iframe, separadas por virgula. Ex.:
#                               https://crm.empresa.com.br
#                               Preenche incorporacao.origensPai e libera o
#                               iframe (Content-Security-Policy frame-ancestors).
#   KIOSK_CND_SSO_PADRAO        provedor de SSO quando a URL nao traz ?sso=
#                               (padroes.sso)
#
# Alem das variaveis, um navegacaoKiosk.json do cliente pode ser montado em
# /etc/kiosk-cnd/navegacaoKiosk.json: ele e mesclado sobre o da imagem
# (objetos combinados, listas como "regras" substituidas inteiras).
#
# Este script nunca deve falhar: o entrypoint do nginx roda com "set -e" e
# abortaria a subida do container.

CONFIG="/tmp/element-web-config/config.json"

# navegacaoKiosk.json servido (o nginx procura aqui antes de /app).
NAVEGACAO_IMAGEM="/app/navegacaoKiosk.json"
NAVEGACAO_CLIENTE="/etc/kiosk-cnd/navegacaoKiosk.json"
NAVEGACAO_SERVIDA="/tmp/element-web-config/navegacaoKiosk.json"
# Cabecalhos extras incluidos pelo nginx (veja o Dockerfile).
CABECALHOS="/tmp/kiosk-cnd/cabecalhos.conf"

registrar() {
    echo "kioskCND: $*"
}

# Origens validas, uma por linha: http(s)://host[:porta], sem caminho e sem
# curinga. O valor vai para o nginx e para o JSON, por isso o filtro e estrito.
origens_validas() {
    printf '%s\n' "$KIOSK_CND_ORIGENS_PAI" | tr ',' '\n' | while IFS= read -r origem; do
        origem=$(printf '%s' "$origem" | tr -d ' \t\r' | tr 'A-Z' 'a-z')
        origem="${origem%/}"
        [ -z "$origem" ] && continue
        if printf '%s' "$origem" | grep -Eq '^https?://[a-z0-9]([a-z0-9.-]*[a-z0-9])?(:[0-9]{1,5})?$'; then
            printf '%s\n' "$origem"
        else
            registrar "aviso: origem pai invalida ignorada: $origem" >&2
        fi
    done
}

# Libera o iframe apenas para as origens informadas. Sem a variavel o arquivo
# fica vazio e nenhum cabecalho e enviado (comportamento anterior).
preparar_cabecalhos() {
    mkdir -p "$(dirname "$CABECALHOS")" 2> /dev/null || return 0
    : > "$CABECALHOS" 2> /dev/null || return 0
    origens=$(origens_validas | tr '\n' ' ')
    origens="${origens% }"
    [ -z "$origens" ] && return 0
    printf '%s\n' "add_header Content-Security-Policy \"frame-ancestors 'self' $origens\" always;" > "$CABECALHOS"
    registrar "iframe liberado para: $origens"
}

# Monta o navegacaoKiosk.json servido: imagem + arquivo do cliente + variaveis.
# Qualquer falha cai na copia da imagem - o kiosk nunca fica sem configuracao.
preparar_navegacao() {
    mkdir -p "$(dirname "$NAVEGACAO_SERVIDA")" 2> /dev/null || return 0
    cp "$NAVEGACAO_IMAGEM" "$NAVEGACAO_SERVIDA" 2> /dev/null || return 0

    if ! command -v jq > /dev/null 2>&1; then
        registrar "aviso: jq indisponivel; navegacaoKiosk.json da imagem sem ajustes"
        return 0
    fi

    if [ -f "$NAVEGACAO_CLIENTE" ]; then
        if jq -s '.[0] * .[1]' "$NAVEGACAO_SERVIDA" "$NAVEGACAO_CLIENTE" > "$NAVEGACAO_SERVIDA.novo" 2> /dev/null; then
            mv "$NAVEGACAO_SERVIDA.novo" "$NAVEGACAO_SERVIDA"
            registrar "navegacaoKiosk.json: mesclado com $NAVEGACAO_CLIENTE"
        else
            rm -f "$NAVEGACAO_SERVIDA.novo"
            registrar "aviso: $NAVEGACAO_CLIENTE invalido; usando o da imagem"
        fi
    fi

    if [ -n "$KIOSK_CND_ORIGENS_PAI" ]; then
        lista=$(origens_validas | jq -R . | jq -s -c .)
        if jq --argjson v "$lista" '.incorporacao.origensPai = $v' "$NAVEGACAO_SERVIDA" > "$NAVEGACAO_SERVIDA.novo" 2> /dev/null; then
            mv "$NAVEGACAO_SERVIDA.novo" "$NAVEGACAO_SERVIDA"
            registrar "navegacaoKiosk.json: incorporacao.origensPai = $lista"
        else
            rm -f "$NAVEGACAO_SERVIDA.novo"
            registrar "aviso: falha ao aplicar KIOSK_CND_ORIGENS_PAI"
        fi
    fi

    if [ -n "$KIOSK_CND_SSO_PADRAO" ]; then
        if jq --arg v "$KIOSK_CND_SSO_PADRAO" '.padroes.sso = $v' "$NAVEGACAO_SERVIDA" > "$NAVEGACAO_SERVIDA.novo" 2> /dev/null; then
            mv "$NAVEGACAO_SERVIDA.novo" "$NAVEGACAO_SERVIDA"
            registrar "navegacaoKiosk.json: padroes.sso = $KIOSK_CND_SSO_PADRAO"
        else
            rm -f "$NAVEGACAO_SERVIDA.novo"
            registrar "aviso: falha ao aplicar KIOSK_CND_SSO_PADRAO"
        fi
    fi
}

preparar_cabecalhos
preparar_navegacao

if [ ! -f "$CONFIG" ]; then
    registrar "aviso: $CONFIG nao existe; nenhum ajuste aplicado"
    exit 0
fi

if ! command -v jq > /dev/null 2>&1; then
    registrar "aviso: jq indisponivel; variaveis de ambiente ignoradas"
    exit 0
fi

# aplicar <caminho jq> <valor>
aplicar() {
    caminho="$1"
    valor="$2"
    [ -z "$valor" ] && return 0
    if jq --arg v "$valor" "$caminho = \$v" "$CONFIG" > "$CONFIG.novo" 2> /dev/null; then
        mv "$CONFIG.novo" "$CONFIG"
        registrar "config.json: $caminho = $valor"
    else
        rm -f "$CONFIG.novo"
        registrar "aviso: falha ao aplicar $caminho"
    fi
}

aplicar '.default_server_config["m.homeserver"].base_url' "$KIOSK_CND_HOME_SERVER_URL"
aplicar '.default_server_config["m.homeserver"].server_name' "$KIOSK_CND_HOME_SERVER_NAME"
aplicar '.brand' "$KIOSK_CND_BRAND_NAME"
aplicar '.branding.auth_header_logo_url' "$KIOSK_CND_BRAND_IMG_URL"
aplicar '.default_theme' "$KIOSK_CND_TEMA"

registrar "customizacao pronta"
exit 0
