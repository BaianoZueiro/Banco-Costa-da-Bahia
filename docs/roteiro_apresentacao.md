# Roteiro de apresentação - dupla

**Integrantes:** Gabriel Martiniano e Rafael Costa.

Tempo sugerido: 9 a 11 minutos.

## Apresentador 1 - parte técnica - 6 a 7 minutos

### 1. Problema e objetivo - 40 segundos

> O Banco Costa da Bahia é um banco fictício criado para demonstrar como o
> PostgreSQL pode centralizar regras financeiras. O sistema controla clientes,
> agências, contas, saldos, movimentações, transferências e auditoria.

### 2. Modelagem - 1 minuto

- cliente pode possuir várias contas;
- agência administra várias contas;
- transferência liga origem e destino;
- transferência gera duas movimentações;
- auditoria preserva as alterações da conta.

> A tabela de contas concentra saldo, limite e status. A movimentação funciona
> como extrato e armazena o saldo anterior e posterior.

### 3. Views - 1 minuto e 20 segundos

```sql
SET search_path TO banco_costa, public;

SELECT *
FROM vw_posicao_contas
ORDER BY conta_id;
```

> A View reúne contas, clientes e agências. Ela também calcula saldo disponível
> somando saldo e limite. A aplicação consulta uma interface simples sem repetir
> os JOINs.

Depois cite `vw_extrato_detalhado` e `vw_indicadores_mensais`, destacando CTE,
agregações e `FILTER`.

### 4. Triggers - 1 minuto e 40 segundos

> A Trigger de validação executa BEFORE INSERT ou UPDATE e FOR EACH ROW. Ela
> impede saldo abaixo do limite, limite em poupança e encerramento com saldo.

Explique também:

- atualização automática de data e hora;
- auditoria AFTER INSERT, UPDATE ou DELETE com `OLD`, `NEW` e JSONB;
- bloqueio de exclusão de conta movimentada;
- extrato imutável.

### 5. Stored Procedures - 1 minuto e 40 segundos

> As Procedures de depósito e saque bloqueiam a conta com FOR UPDATE, validam o
> status e registram o extrato. A transferência bloqueia as duas contas em ordem
> fixa, atualiza os saldos, cria a transferência e gera débito e crédito na mesma
> transação.

```sql
CALL sp_transferir(
    1,
    2,
    100.00,
    'Transferência de demonstração',
    NULL
);
```

### 6. Encerramento e passagem - 40 segundos

> O projeto aplica três Views, Triggers com diferentes eventos e momentos, três
> Stored Procedures, constraints, índices, CTE, agregações e auditoria. Agora
> minha dupla vai executar os testes e comprovar essas regras na prática.

## Apresentador 2 - testes - 3 a 4 minutos

### Abertura

> Os testes foram separados do script de instalação. Eles verificam tanto o
> resultado correto quanto as situações que o banco deve bloquear.

### Demonstração

Execute `sql/02_testes.sql` com `Alt+X` e mostre as mensagens `PASSOU`.

Explique os principais testes:

1. as três Views retornam os dados esperados;
2. Trigger atualiza data e hora;
3. saldo abaixo do limite é bloqueado;
4. saque sem saldo é rejeitado;
5. transferência altera os dois saldos e cria dois movimentos;
6. auditoria registra o `UPDATE`;
7. movimentação não pode ser alterada;
8. conta bloqueada recusa depósito;
9. inventário confirma Views, Triggers e Procedures.

### Segurança dos testes

> Os testes que alteram dados utilizam transações finalizadas com ROLLBACK. As
> exceções esperadas são capturadas em blocos PL/pgSQL. Nenhum teste usa DELETE,
> então os dados de demonstração continuam iguais depois da execução.

### Fechamento

> O resultado final confirma que todos os testes foram executados. Isso mostra
> que as regras não estão apenas documentadas: elas são realmente aplicadas pelo
> PostgreSQL.

## Perguntas prováveis

**Por que usar Trigger?**  
Para garantir a regra independentemente do cliente que acessa o banco.

**Por que usar Procedure?**  
Para encapsular uma operação composta em uma única chamada reutilizável.

**Por que usar `FOR UPDATE`?**  
Para impedir alterações simultâneas da mesma conta durante uma operação.

**Por que existem duas movimentações na transferência?**  
Porque uma conta recebe débito e a outra recebe crédito, mantendo o extrato de
cada titular.

**Por que o extrato é imutável?**  
Registros financeiros devem ser preservados; uma correção deve ser outra
movimentação, não uma edição do histórico.

**Os dados são reais?**  
Não. Todos são fictícios e exclusivamente acadêmicos.

