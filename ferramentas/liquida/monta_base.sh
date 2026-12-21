#!/bin/bash
# Monta o banco local de testes: um Postgres só desta máquina, com uma imitação mínima do Supabase,
# as 4 partes da homologação (scripts 1 a 60, com dados fictícios) e os scripts 61 a 77.
# O resultado é a base "tbase" (ou o nome passado), de onde cada teste tira uma cópia.
# Uso: ./monta_base.sh [nome-da-base]      (precisa do PostgreSQL 16 instalado)
set -e
AQUI="$(cd "$(dirname "$0")" && pwd)"; RAIZ="$(cd "$AQUI/../.." && pwd)"
PG=/usr/lib/postgresql/16/bin; DIR=/tmp/pgt; PORTA=54329; BASE="${1:-tbase}"
PS="psql -h $DIR -p $PORTA -U postgres -qAt -v ON_ERROR_STOP=0"
if ! $PS -d postgres -c "select 1" >/dev/null 2>&1; then
  mkdir -p $DIR && chown postgres $DIR
  [ -d $DIR/d ] || runuser -u postgres -- $PG/initdb -D $DIR/d -A trust >$DIR/initdb.log
  runuser -u postgres -- $PG/pg_ctl -D $DIR/d -o "-p $PORTA -k $DIR -c listen_addresses=''" -l $DIR/log.txt -w start
fi
$PS -d postgres -c "drop database if exists $BASE with (force)" -c "create database $BASE"
$PS -d postgres -c "alter database $BASE set search_path = public, extensions"
roda() { $PS -d $BASE -f "$1" >/tmp/monta_base.out 2>/tmp/monta_base.err || true; n=$(grep -c "ERROR" /tmp/monta_base.err || true); echo "$(basename "$1"): $n erro(s)"; [ "$n" = "0" ] || { grep -m3 "ERROR" /tmp/monta_base.err; exit 1; }; }
roda "$AQUI/base.sql"
for p in 1 2 3 4; do roda "$RAIZ/homologacao/parte-$p.sql"; done
for n in $(seq 61 77); do roda "$(ls "$RAIZ"/banco/$n-*.sql)"; done
echo "Base $BASE pronta: $($PS -d $BASE -c "select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public'") funções, $($PS -d $BASE -c "select count(*) from lojas") lojas."
