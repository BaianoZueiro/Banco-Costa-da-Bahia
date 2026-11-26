# Modelagem e dicionário de dados

## Diagrama entidade-relacionamento

```mermaid
erDiagram
    CLIENTES ||--o{ CONTAS : possui
    AGENCIAS ||--o{ CONTAS : administra
    CONTAS ||--o{ MOVIMENTACOES : registra
    CONTAS ||--o{ TRANSFERENCIAS : envia
    CONTAS ||--o{ TRANSFERENCIAS : recebe
    TRANSFERENCIAS ||--|{ MOVIMENTACOES : gera
    CONTAS ||--o{ AUDITORIA_CONTAS : possui

    CLIENTES {
        integer id PK
        varchar nome
        varchar cpf UK
        varchar email UK
        boolean ativo
        timestamp atualizado_em
    }

    AGENCIAS {
        integer id PK
        varchar codigo UK
        varchar nome
        varchar cidade
        char uf
        boolean ativa
    }

    CONTAS {
        integer id PK
        integer cliente_id FK
        integer agencia_id FK
        varchar numero UK
        varchar tipo
        varchar status
        numeric saldo
        numeric limite_credito
    }

    TRANSFERENCIAS {
        bigint id PK
        integer conta_origem_id FK
        integer conta_destino_id FK
        numeric valor
        varchar status
        timestamp criado_em
    }

    MOVIMENTACOES {
        bigint id PK
        integer conta_id FK
        integer conta_contraparte_id FK
        bigint transferencia_id FK
        varchar tipo
        numeric valor
        numeric saldo_anterior
        numeric saldo_posterior
    }

    AUDITORIA_CONTAS {
        bigint id PK
        integer conta_id
        varchar operacao
        varchar usuario_banco
        timestamp data_hora
        jsonb dados_anteriores
        jsonb dados_novos
    }
```

## Dicionário resumido

| Tabela | Finalidade |
|---|---|
| `clientes` | Cadastro dos titulares das contas |
| `agencias` | Unidades do banco responsáveis pelas contas |
| `contas` | Tipo, status, saldo e limite de crédito |
| `transferencias` | Operação lógica entre conta de origem e destino |
| `movimentacoes` | Extrato imutável com saldo anterior e posterior |
| `auditoria_contas` | Histórico automático das mudanças em contas |

## Decisões de modelagem

- uma pessoa pode possuir várias contas;
- cada conta pertence a uma única agência;
- uma transferência possui uma origem e um destino diferentes;
- cada transferência concluída gera duas movimentações: débito e crédito;
- o extrato registra o saldo antes e depois para facilitar conferência;
- a auditoria não possui chave estrangeira para `contas`, pois precisa
  preservar o histórico mesmo se uma conta sem movimentações for removida;
- valores monetários utilizam `NUMERIC(14,2)`, evitando erros de ponto
  flutuante.

## Views

- `vw_posicao_contas`: reúne conta, titular, agência, saldo e limite;
- `vw_extrato_detalhado`: apresenta movimentações e contraparte;
- `vw_indicadores_mensais`: usa CTE, `GROUP BY`, `FILTER` e somas.

## Triggers

- `trg_clientes_atualizar_data_hora`;
- `trg_contas_atualizar_data_hora`;
- `trg_contas_validar`;
- `trg_contas_auditar`;
- `trg_contas_bloquear_exclusao`;
- `trg_movimentacoes_imutaveis`.

As duas primeiras Triggers reutilizam a mesma função de atualização de data e
hora.

## Stored Procedures

- `sp_depositar`: valida a conta, atualiza saldo e cria movimentação;
- `sp_sacar`: respeita saldo e limite de crédito;
- `sp_transferir`: bloqueia as contas em ordem fixa, atualiza os dois saldos,
  cria a transferência e registra duas movimentações na mesma transação.

