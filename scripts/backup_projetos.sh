#!/bin/bash
# Backup diário dos projetos que não tinham nenhum.
#
# Motivo (2026-07-28): existiam backups automáticos só de hub-fotos e movichat.
# `base_manuais` é CÓPIA ÚNICA — os PDFs vieram do usuário e três deles já
# sumiram do Downloads dele no mesmo dia. Se o disco falhar, não se reconstrói.
#
# Não inclui venv (reconstrói com pip) nem __pycache__.
set -euo pipefail

DESTINO="/home/claude/backups/projetos"
RETENCAO_DIAS=14
HOJE=$(date +%Y-%m-%d)
mkdir -p "$DESTINO"

erros=0

empacotar() {
    local nome="$1"
    local origem="/home/claude/$nome"
    local alvo="$DESTINO/$(basename "$nome")_${HOJE}.tar.gz"

    if [ ! -d "$origem" ]; then
        echo "  $nome: pasta nao existe — pulando"
        return
    fi

    # --ignore-failed-read para não abortar tudo se um arquivo sumir no meio
    # 🚨 `.env` NAO ENTRA NO BACKUP (28/08, decisao dele). Os tars carregavam
    # 7 arquivos `.env` -- movizap, moviserver, fpsl (2), movichat (2) e
    # prospeccao --, e com 15 copias diarias eram ~105 arquivos de credencial
    # parados em disco. O diretorio e `drwx------`, entao o risco nao e leitor
    # local: e o tar SAIR DA MAQUINA (copia, download, restauracao em outro
    # lugar) levando senha de banco e chave de API junto.
    #
    # ⚠️ O QUE ISSO CUSTA, E E PRECISO SABER: restaurar um projeto a partir do
    # backup NAO traz o `.env`. A aplicacao nao sobe ate alguem recriar o
    # arquivo. O segredo passa a existir em UM lugar so -- o `.env` vivo, que e
    # `-rw-------` -- e a recuperacao dele deixou de ser problema do backup.
    #
    # 🚨 `.pgpass` entrou em 31/08: senha de banco em formato
    # host:porta:banco:usuario:senha, que a trava de segredo (gate_segredos.py)
    # NAO detecta -- o padrao dela e KEY=valor ou URL com senha, nao esse
    # formato de dois-pontos. Sem esta exclusao, o tar levaria a senha para
    # fora da VPS -- inclusive para C:\code\BACKUP, que sincroniza sozinho.
    if tar -czf "$alvo.parcial" \
            --exclude='venv' \
            --exclude='__pycache__' \
            --exclude='*.pyc' \
            --exclude='node_modules' \
            --exclude='.git' \
            --exclude='.env' \
            --exclude='.env.*' \
            --exclude='.pgpass' \
            --ignore-failed-read \
            -C /home/claude "$nome" 2>/dev/null; then
        # só promove a definitivo se o tar abrir — backup corrompido é pior que nenhum
        if tar -tzf "$alvo.parcial" >/dev/null 2>&1; then
            mv "$alvo.parcial" "$alvo"
            echo "  $nome: $(du -h "$alvo" | cut -f1)"
        else
            rm -f "$alvo.parcial"
            echo "  $nome: FALHOU — arquivo gerado nao abre"
            erros=$((erros + 1))
        fi
    else
        rm -f "$alvo.parcial"
        echo "  $nome: FALHOU ao empacotar"
        erros=$((erros + 1))
    fi
}

echo "=== backup $(date '+%Y-%m-%d %H:%M:%S') ==="
empacotar base_manuais
empacotar moviserver
empacotar fpsl_weso
empacotar suntech-diag
empacotar IA_agente_Movichat
empacotar movizap_painel
# 25/09 (Plano 5): as gravacoes do MicroSIP. A midia do WhatsApp fica de fora por decisao dele.
empacotar movizap_ligacoes

# 🚨 NOVO EM 07/08: projeto de prospeccao (webhook da Cloud API da Meta).
# Ainda NAO tem repositorio git -- depende de o usuario criar o remoto na
# ISOMOVI, como fez com os outros seis. Ate la, este backup e a UNICA copia:
# app.py, .env e o sqlite com os payloads crus.
# 09/12/2026: `prospeccao` APAGADO por decisão dele ("pode apagar, é lixo");
# arquivo em ~/backups/prospeccao_2026-12-09.tar.gz (sem .env nem venv).

# 🚨 NOVO EM 07/08: Evolution dedicada a prospecao. O .env dela guarda a chave
# global QUE FOI ENTREGUE ao servico externo e a senha do banco -- perder isso
# e perder o acesso ao proprio container. Nao tem git ainda.
empacotar evolution_prosp

# 🚨 NOVOS EM 31/08: os tres projetos remixados do Lovable, em migracao para
# a VPS. Cada um ja tem banco Postgres real provisionado (.env.db/.pgpass,
# excluidos acima) e docs/DB_SCHEMA.sql testado. Ainda sem servico proprio
# rodando -- so codigo + documentacao + credencial de banco.
empacotar imagohub/lead-king
empacotar imagohub/diagnostico-vibe
empacotar imagohub/concorrentes
empacotar imagohub/jurisprudencia

# 🚨 NOVOS EM 12/11: o SAC. Ele virou o DNS de sac.movisat.com.br para esta
# VPS e disse *"o sac antigo nao ira mais existir nunca"* -- e com isso
# `sac_clone_fonte` passou a ser a UNICA copia do SAC da Movisat: o export do
# Bitrix24, os dois scripts que o transformam em site e as 11 imagens.
#
# ⚠️ AS DUAS PASTAS, e nao so a fonte: `sac_clone` e o que o nginx serve, e e
# producao desde a virada. Regerar da fonte funciona -- foi provado em 12/11 --
# mas depender de reconstruir no dia ruim nao vale os 932K economizados.
#
# 🚨 Nenhuma das duas tem git, pelo mesmo motivo da `prospeccao`: depende de
# ele criar o remoto. Ate la, este backup e a unica rede.
empacotar sac_clone_fonte
empacotar sac_clone

# 🚨 A rede de protecao tambem precisa de rede. `scripts/` guarda o gate de
# segredo, este proprio backup e as ferramentas de auditoria; `docs/` guarda a
# documentacao transversal.
#
# 🚨 MUDOU EM 06/08: as duas pastas foram MOVIDAS para movisat-operacao (6o
# repositorio), e /home/claude/docs e /home/claude/scripts viraram LINKS
# SIMBOLICOS. `tar` nao segue link: `empacotar docs` passaria a guardar o link
# e nao o conteudo -- um backup de 21 arquivos viraria um backup de 2 bytes,
# sem erro nenhum. Empacotar a pasta real resolve os dois de uma vez.
empacotar movisat-operacao

# Bancos SQLite: cópia consistente com .backup, não cp — cp durante escrita
# pode gerar arquivo corrompido.
for db in /home/claude/moviserver/data/moviserver.db /home/claude/fpsl_weso/data/fpsl.db; do
    if [ -f "$db" ]; then
        nome=$(basename "$db" .db)
        alvo="$DESTINO/${nome}_${HOJE}.db"
        if sqlite3 "$db" ".backup '$alvo'" 2>/dev/null; then
            # confirma que o backup abre e responde
            if sqlite3 "$alvo" "PRAGMA integrity_check;" 2>/dev/null | grep -q '^ok$'; then
                echo "  $nome.db: $(du -h "$alvo" | cut -f1) (integridade ok)"
            else
                echo "  $nome.db: FALHOU integrity_check"
                erros=$((erros + 1))
            fi
        else
            echo "  $nome.db: FALHOU no .backup"
            erros=$((erros + 1))
        fi
    fi
done

# retenção
apagados=$(find "$DESTINO" -type f \( -name '*.tar.gz' -o -name '*.db' \) \
    -mtime +$RETENCAO_DIAS -print -delete | wc -l)
[ "$apagados" -gt 0 ] && echo "  retencao: $apagados arquivo(s) com mais de ${RETENCAO_DIAS}d removido(s)"

echo "  total em disco: $(du -sh "$DESTINO" | cut -f1)"
if [ "$erros" -gt 0 ]; then
    echo "=== CONCLUIDO COM $erros ERRO(S) ==="
    exit 1
fi
echo "=== ok ==="
