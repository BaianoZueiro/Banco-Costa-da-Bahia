# Banco Costa da Bahia

Projeto final de Banco de Dados II desenvolvido em PostgreSQL. O sistema
representa o núcleo didático de um banco fictício da Bahia, com clientes,
agências, contas, saldos, movimentações, transferências e auditoria.

O foco do projeto é demonstrar como regras bancárias podem ser centralizadas
no próprio banco de dados, independentemente da aplicação que o utilize.

> Todos os nomes, CPFs, e-mails, contas e valores são fictícios e foram
> criados exclusivamente para fins acadêmicos.

## Conteúdos da disciplina

| Conteúdo | Aplicação no projeto |
|---|---|
| Views | Posição das contas, extrato detalhado e indicadores mensais |
| Triggers | Data/hora automática, validação, auditoria, bloqueio de exclusão e extrato imutável |
| Stored Procedures | Depósito, saque e transferência atômica |
| Joins | Integração entre clientes, agências, contas e movimentações |
| CTE e agregações | Indicadores de créditos, débitos, saques e transferências |
| Constraints e índices | Integridade dos dados e desempenho das consultas |
| JSONB | Armazenamento dos estados anterior e novo na auditoria |

O requisito de utilizar no mínimo dois assuntos, sendo Views obrigatório, é
atendido com **Views, Triggers e Stored Procedures**, além dos demais recursos.

## Estrutura

```text
Banco-Costa-da-Bahia/
|-- README.md
|-- sql/
|   |-- 01_instalacao.sql
|   `-- 02_testes.sql
|-- docs/
|   |-- modelagem.md
|   |-- roteiro_apresentacao.md
|   |-- correcoes.md
|   `-- como_executar.md
`-- output/
    `-- pdf/
```

## Requisitos

- PostgreSQL 11 ou superior;
- DBeaver, pgAdmin ou outro cliente SQL;
- permissão para criar schemas no banco escolhido.

O projeto utiliza somente o schema `banco_costa`. O script de instalação é
conservador: ele não executa `DROP` nem apaga objetos existentes. Se detectar
uma instalação anterior, interrompe com uma mensagem de segurança.

## Execução no DBeaver

1. Abra uma conexão PostgreSQL de estudos.
2. Abra [`sql/01_instalacao.sql`](sql/01_instalacao.sql).
3. Execute o arquivo inteiro com **Alt+X**.
4. Confirme a mensagem `INSTALACAO CONCLUIDA` e as cinco contas da View.
5. Abra [`sql/02_testes.sql`](sql/02_testes.sql).
6. Execute o arquivo inteiro com **Alt+X**.
7. Confira as mensagens `PASSOU` e o resultado final.

Os testes que alteram dados são executados em transações finalizadas com
`ROLLBACK`. Nenhum teste utiliza `DELETE`, portanto os dados de demonstração
permanecem inalterados.

## Regras de negócio

- apenas contas ativas podem receber operações;
- saques e transferências não podem ultrapassar saldo mais limite;
- conta poupança não possui limite de crédito;
- conta somente pode ser encerrada com saldo zero;
- transferência exige contas diferentes e valor positivo;
- as duas contas são bloqueadas em ordem fixa durante a transferência;
- débito, crédito, transferência e extrato são gravados na mesma transação;
- movimentações do extrato não podem ser alteradas ou excluídas;
- contas movimentadas não podem ser excluídas;
- toda inclusão, alteração ou exclusão de conta gera auditoria em JSONB;
- campos de atualização recebem data e hora automaticamente.

## Demonstração rápida

```sql
SET search_path TO banco_costa, public;

-- View obrigatória: posição consolidada das contas.
SELECT *
FROM vw_posicao_contas
ORDER BY conta_id;

-- View com CTE e agregações.
SELECT *
FROM vw_indicadores_mensais
ORDER BY mes;

-- Procedure: transferência atômica e retorno do ID pelo parâmetro INOUT.
CALL sp_transferir(
    1,
    2,
    100.00,
    'Transferência de demonstração',
    NULL
);
```

Para uma demonstração sem conservar alterações, envolva o `CALL` com `BEGIN`
e `ROLLBACK`.

## Objetos criados

- 6 tabelas;
- 3 Views;
- 6 Triggers;
- 5 funções de Trigger;
- 3 Stored Procedures;
- 5 índices auxiliares;
- dados fictícios de demonstração;
- 9 grupos de testes automatizados.

Consulte a [modelagem](docs/modelagem.md), o
[roteiro de apresentação](docs/roteiro_apresentacao.md) e o
[guia de execução](docs/como_executar.md) para os detalhes.

O material consolidado para a apresentação está em
[Banco_Costa_da_Bahia_Manual_Apresentacao.pdf](output/pdf/Banco_Costa_da_Bahia_Manual_Apresentacao.pdf).

O guia atualizado com as falas da dupla está em
[Banco_Costa_da_Bahia_Guia_Final_e_Roteiro.pdf](output/pdf/Banco_Costa_da_Bahia_Guia_Final_e_Roteiro.pdf).

## VS Code

O arquivo [`Banco-Costa-da-Bahia.code-workspace`](Banco-Costa-da-Bahia.code-workspace)
abre o projeto já organizado no VS Code. O workspace recomenda o SQLTools e o
driver PostgreSQL, prepara a conexão local sem armazenar senha e inclui snippets
para a demonstração segura. Consulte o [guia do VS Code](docs/vscode.md).

## Interface web em repositório separado

O painel funcional do VS Code está no repositório
[Front-Costa-da-Bahia](https://github.com/BaianoZueiro/Front-Costa-da-Bahia).
Ele consulta este mesmo schema PostgreSQL e chama as Procedures já definidas
aqui. Consulte também o [registro de correções](docs/correcoes.md).

## Integrantes

- Integrante 1: Gabriel Martiniano
- Integrante 2: Rafael Costa

Conforme a regra da atividade, os dois integrantes devem entregar o projeto e
manter seus nomes identificados no repositório.
