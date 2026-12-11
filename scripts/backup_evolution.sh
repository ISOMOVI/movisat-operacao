#!/bin/bash
# 10/12/2026, autorizado por ele (item 3): dump diario do banco da Evolution
# (WhatsApp do atendimento) — mensagens, contatos, conversas, configuracao.
# SEM os dados da tabela "Session" (a credencial de pareamento): restaurar
# sessao velha nao reconecta (as chaves giram) e a copia no PC nao pode servir
# para alguem se passar pelo numero. Reconectar e sempre pelo QR.
# A Nina (evolution_nina_db) fica de fora: outro painel, "nao mexer".
set -euo pipefail
DEST=/home/claude/backups/db
TS=$(date +%Y%m%d_%H%M)
F="$DEST/evolution_${TS}.sql.gz"
docker exec movisat_postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d evolution_db --exclude-table-data="\"Session\""' | gzip -6 > "$F.tmp"
gzip -t "$F.tmp"
mv "$F.tmp" "$F"
chmod 600 "$F"
find "$DEST" -name 'evolution_*.sql.gz' -mtime +14 -delete
echo "$(date '+%F %T') ok $(du -h "$F" | cut -f1) $(basename "$F")"
