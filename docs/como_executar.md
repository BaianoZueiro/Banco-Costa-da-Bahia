# Como executar e testar

## Instalação

1. Abra o DBeaver e conecte-se a um PostgreSQL de estudos.
2. Abra `sql/01_instalacao.sql`.
3. Confirme na barra superior que o editor está associado à conexão correta.
4. Execute o script inteiro com `Alt+X`.
5. No painel de saída, verifique os avisos de depósito, saque e transferência.
6. No último resultado, confirme:
   - `INSTALACAO CONCLUIDA`;
   - 4 clientes;
   - 5 contas;
   - 9 movimentações.
7. Atualize a árvore da conexão com `F5`.
8. Acesse `Schemas > banco_costa`.

O script não executa `DROP`. Se o schema já estiver instalado, ele interrompe
antes de modificar a estrutura. A reinstalação deve ser feita somente em um
banco descartável e com decisão consciente sobre a remoção anterior.

## Testes automatizados

1. Abra `sql/02_testes.sql` na mesma conexão.
2. Execute o arquivo inteiro com `Alt+X`.
3. Verifique no painel de saída as mensagens:
   - Views retornaram os dados esperados;
   - data e hora foram atualizadas;
   - limite da conta foi protegido;
   - saque sem saldo foi impedido;
   - transferência atualizou os dois saldos;
   - auditoria registrou a alteração;
   - extrato permaneceu imutável;
   - conta bloqueada recusou operação.
4. Confirme `TODOS OS TESTES FORAM EXECUTADOS`.

As alterações temporárias utilizam `BEGIN` e `ROLLBACK`. Os testes de bloqueio
capturam a exceção esperada dentro de um bloco PL/pgSQL. Nenhum teste usa
`DELETE`.

## Demonstração manual segura

```sql
SET search_path TO banco_costa, public;

BEGIN;

CALL sp_transferir(
    1,
    2,
    100.00,
    'Demonstração durante a apresentação',
    NULL
);

SELECT *
FROM vw_posicao_contas
WHERE conta_id IN (1, 2)
ORDER BY conta_id;

SELECT *
FROM vw_extrato_detalhado
ORDER BY movimentacao_id DESC
LIMIT 2;

ROLLBACK;
```

## Consultas de apoio

```sql
-- Ver os indicadores mensais.
SELECT * FROM banco_costa.vw_indicadores_mensais;

-- Ver as últimas auditorias.
SELECT conta_id, operacao, usuario_banco, data_hora
FROM banco_costa.auditoria_contas
ORDER BY id DESC
LIMIT 10;

-- Inventariar Procedures.
SELECT routine_name, routine_type
FROM information_schema.routines
WHERE routine_schema = 'banco_costa'
ORDER BY routine_name;
```

