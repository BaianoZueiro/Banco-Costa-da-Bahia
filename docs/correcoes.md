# Atualização de erros e separação das versões

## Validação do banco

- o schema `banco_costa` permanece a fonte única dos dados;
- `sql/01_instalacao.sql` cria 6 tabelas, 3 Views, 6 Triggers, 5 funções de
  Trigger e 3 Stored Procedures;
- `sql/02_testes.sql` mantém 9 grupos de testes e usa `ROLLBACK` nas alterações;
- os nomes reais das colunas das Views foram conferidos para integração:
  `conta`, `cliente`, `agencia`, `nome_agencia` e `titular`;
- não foi necessário alterar as regras SQL já aprovadas pelos testes.

## Organização dos repositórios

- este repositório contém a versão SQL/DBeaver;
- o front e a API estão em
  [Front-Costa-da-Bahia](https://github.com/BaianoZueiro/Front-Costa-da-Bahia);
- os dois projetos usam `db_consultpsi`, schema `banco_costa`, na porta `5437`;
- não existem dois bancos de dados diferentes.

## Correções aplicadas na integração

- aliases da API foram ajustados aos nomes reais das Views;
- credenciais foram removidas do código e mantidas no `.env` local;
- campos de relatórios usam uma lista permitida;
- foram adicionados testes da camada web sem alterar o banco real;
- a documentação e as falas foram atualizadas com os nomes Gabriel Martiniano
  e Rafael Costa.
