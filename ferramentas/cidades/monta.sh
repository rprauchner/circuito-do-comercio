#!/bin/sh
# monta.sh <banco> : copia o banco "igual à produção" (tprod), aplica 54 e 55a, gera 55g/55b e aplica 55b
P="runuser -u postgres -- psql -h /tmp/pgt -p 54329 -At"
$P -d postgres -c "drop database if exists $1" -c "create database $1 template tprod" >/dev/null 2>&1
for f in 54-cidades-base.sql 55a.sql; do $P -d $1 -v ON_ERROR_STOP=1 -f $f 2>&1 | grep -i -A3 "error"; done
python3 gera.py $1 && $P -d $1 -v ON_ERROR_STOP=1 -f 55b.sql 2>&1 | grep -i -B2 -A4 "error" | head -20
