# Roteiro de apresentação - Banco Costa da Bahia

**Integrantes:** Gabriel Martiniano e Rafael Costa

**Tempo sugerido:** 10 a 12 minutos

**Divisão:** Gabriel explica a parte técnica; Rafael executa os testes e encerra.

## Gabriel Martiniano - parte técnica - 6 a 7 minutos

### 1. Abertura - 40 segundos

> Boa noite. Nosso projeto se chama Banco Costa da Bahia. É um banco fictício
> desenvolvido para a disciplina Banco de Dados II. A proposta foi centralizar
> no PostgreSQL as principais regras de contas, saldos, movimentações,
> transferências e auditoria. Além do acesso pelo DBeaver, criamos um painel web
> no VS Code que utiliza exatamente a mesma base de dados.

### 2. Arquitetura e modelagem - 1 minuto

> A arquitetura tem três camadas. No navegador temos HTML, CSS e JavaScript. A
> API foi feita em Python com Flask e Psycopg. E no centro está o PostgreSQL,
> no schema banco_costa. O DBeaver e o painel web não são bancos diferentes:
> são duas interfaces acessando o mesmo schema.

> Na modelagem, um cliente pode ter várias contas e cada conta pertence a uma
> agência. Uma transferência liga uma conta de origem e uma de destino. Ela
> gera duas movimentações, uma de débito e outra de crédito. A tabela de
> auditoria registra os estados anterior e novo da conta em JSONB.

Mostre rapidamente as seis tabelas: `clientes`, `agencias`, `contas`,
`transferencias`, `movimentacoes` e `auditoria_contas`.

### 3. Views - 1 minuto e 10 segundos

> Views eram requisito obrigatório. Criamos três. A vw_posicao_contas reúne
> cliente, conta e agência e calcula o saldo disponível. A
> vw_extrato_detalhado mostra o histórico com saldo anterior, saldo posterior e
> contraparte. A vw_indicadores_mensais usa CTE, agregações e FILTER para
> resumir créditos, débitos, saques e transferências.

```sql
SET search_path TO banco_costa, public;

SELECT *
FROM vw_posicao_contas
ORDER BY conta_id;
```

> O painel consulta essas Views. Assim, o front não repete JOINs complexos e a
> mesma consulta pode ser usada no DBeaver, VS Code ou em outra aplicação.

### 4. Triggers - 1 minuto e 20 segundos

> Também usamos Triggers para garantir regras independentemente da interface.
> A Trigger de validação impede saldo abaixo do limite, limite em conta poupança
> e encerramento com saldo diferente de zero. Outra atualiza automaticamente a
> data e a hora. A auditoria usa OLD e NEW em JSONB. Também bloqueamos a
> exclusão de contas movimentadas e tornamos o extrato imutável.

> A vantagem é que uma chamada pelo painel web não consegue ignorar essas
> regras, porque a validação acontece no próprio PostgreSQL.

### 5. Stored Procedures e transação - 1 minuto e 20 segundos

> As três Procedures são depósito, saque e transferência. Depósito e saque
> bloqueiam a conta com FOR UPDATE, validam o status, alteram o saldo e gravam o
> extrato. A transferência bloqueia as duas contas em ordem fixa para reduzir
> deadlock. Depois atualiza os dois saldos, cria a transferência e registra o
> débito e o crédito na mesma transação. Se qualquer etapa falhar, nada é
> confirmado.

```sql
CALL sp_transferir(
    1,
    2,
    100.00,
    'Transferência de demonstração',
    NULL
);
```

### 6. Painel web e CRUD - 1 minuto

> No VS Code criamos um front simples e funcional. O painel mostra indicadores,
> oferece CRUD de clientes, consulta contas, executa depósito, saque e
> transferência e gera um relatório personalizado com exportação CSV. A API
> aceita somente campos permitidos no relatório, evitando que o usuário injete
> nomes arbitrários na consulta.

> A senha fica apenas no arquivo .env local, ignorado pelo Git. O front chama as
> Procedures e consulta as Views; ele não duplica as regras financeiras.

Mostre a tela inicial, depois as abas **Clientes**, **Operações** e
**Relatórios**.

### 7. Passagem para Rafael - 30 segundos

> Portanto, atendemos Views, Triggers e Stored Procedures, além de constraints,
> índices, joins, CTE, agregações, JSONB, CRUD e pesquisa interativa. Agora o
> Rafael vai executar os testes e mostrar que as regras realmente são aplicadas.

## Rafael Costa - testes e demonstração - 4 a 5 minutos

### 1. Abertura - 25 segundos

> Os testes foram separados do script de instalação. Eles verificam tanto os
> resultados esperados quanto as operações que o banco deve rejeitar. Os testes
> que alteram dados usam transações com ROLLBACK, por isso a base de
> demonstração continua consistente.

### 2. Testes no DBeaver - 2 minutos

Abra `sql/02_testes.sql`, execute o arquivo inteiro com **Alt+X** e mostre as
mensagens `PASSOU`.

Fala durante a execução:

> Primeiro validamos as três Views. Depois confirmamos a atualização automática
> de data e hora e a auditoria. Também tentamos ultrapassar o limite da conta,
> sacar sem saldo, movimentar conta bloqueada e alterar o extrato. Nesses casos,
> passar no teste significa que o PostgreSQL recusou a operação. O teste de
> transferência confirma os dois saldos e as duas movimentações.

Mostre o resultado `TODOS OS TESTES FORAM EXECUTADOS`.

### 3. Demonstração integrada - 1 minuto e 20 segundos

No painel web:

1. confirme `schema online`;
2. abra **Operações** e faça um depósito de valor pequeno;
3. atualize a lista de contas;
4. abra **Relatórios**, selecione alguns campos e gere o resultado;
5. exporte o CSV se houver tempo.

Fala:

> Esta operação veio do navegador, passou pela API e chamou a Procedure no
> PostgreSQL. Agora vou consultar o extrato no DBeaver. Como as duas interfaces
> usam a mesma base, a movimentação aparece imediatamente na View.

```sql
SELECT *
FROM banco_costa.vw_extrato_detalhado
ORDER BY movimentacao_id DESC
LIMIT 5;
```

### 4. Fechamento - 30 segundos

> O inventário final confirma seis tabelas, três Views, seis Triggers, cinco
> funções de Trigger e três Procedures. Os testes mostram que as regras não
> estão apenas documentadas: elas são executadas pelo banco. Esse foi o projeto
> Banco Costa da Bahia, desenvolvido por Gabriel Martiniano e Rafael Costa.

## Ordem de telas para não perder tempo

1. DBeaver: schema `banco_costa` expandido.
2. DBeaver: `vw_posicao_contas`.
3. Navegador: dashboard do painel.
4. Navegador: uma operação e um relatório.
5. DBeaver: `vw_extrato_detalhado`.
6. DBeaver: execução completa de `02_testes.sql`.

## Perguntas prováveis e respostas curtas

**Por que usar Trigger?**  
Para que a regra seja obrigatória em qualquer cliente que acesse o banco.

**Por que usar Procedure?**  
Para encapsular operações compostas e executá-las de forma transacional.

**Por que `FOR UPDATE`?**

Para impedir duas alterações simultâneas no mesmo saldo.

**DBeaver e VS Code usam bancos diferentes?**

Não. Os dois acessam `db_consultpsi`, schema `banco_costa`, em `localhost:5437`.

**O que acontece se a transferência falhar no meio?**

A transação é revertida e nenhum saldo ou movimento parcial permanece.

**Por que o extrato é imutável?**  
Porque histórico financeiro deve ser preservado; a correção deve ser outra
movimentação.

**Como a senha foi protegida?**

Ela fica no `.env` local, que está no `.gitignore` e não é enviado ao GitHub.

**Os dados são reais?**

Não. Todos os dados são fictícios e exclusivamente acadêmicos.

## Checklist de 15 minutos antes da apresentação

- PostgreSQL e DBeaver abertos;
- senha preenchida em `DB_PASSWORD` no `.env`;
- tarefa `Banco Costa: iniciar front-end` executada;
- página `http://127.0.0.1:5000` aberta;
- arquivos `01_instalacao.sql` e `02_testes.sql` abertos;
- zoom do editor e do navegador legível;
- PDF aberto como plano B;
- Gabriel inicia; Rafael testa e encerra.
