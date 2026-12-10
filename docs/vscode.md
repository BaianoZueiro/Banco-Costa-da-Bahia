# Usar o projeto no VS Code

O repositório inclui um workspace e uma configuração do SQLTools para trabalhar
com o mesmo PostgreSQL utilizado no DBeaver.

## Abrir o workspace

Abra `Banco-Costa-da-Bahia.code-workspace` no VS Code. A barra lateral exibirá
as pastas `sql`, `docs` e `output` do projeto.

## Extensões recomendadas

Ao abrir o workspace, o VS Code poderá recomendar:

- `SQLTools`;
- `SQLTools PostgreSQL/Cockroach Driver`.

Essas extensões permitem explorar o PostgreSQL, executar consultas e visualizar
os resultados dentro do próprio VS Code.

## Conexão preparada

A configuração em `.vscode/settings.json` contém apenas dados não secretos:

| Campo | Valor |
|---|---|
| Nome | Banco Costa da Bahia |
| Servidor | localhost |
| Porta | 5437 |
| Banco | db_consultpsi |
| Usuário | postgres |
| Senha | solicitada no momento da conexão |

A senha não é salva no Git. Quando o SQLTools solicitar, utilize a mesma senha
da conexão `ENSINAMENTOPROFWUDSON` do DBeaver.

Se o usuário da sua instalação for diferente de `postgres`, altere somente o
campo `username` em `.vscode/settings.json`.

## Instalar e testar

1. Abra `sql/01_instalacao.sql`.
2. Use a Paleta de Comandos com `Ctrl+Shift+P`.
3. Escolha `SQLTools: Use Connection` e selecione `Banco Costa da Bahia`.
4. Selecione o script inteiro com `Ctrl+A`.
5. Abra novamente a Paleta e escolha `SQLTools: Run Query`.
6. Depois abra `sql/02_testes.sql` e repita a execução.
7. Confira as mensagens `PASSOU` e o resultado final.

O schema já está instalado na conexão atual. Execute o instalador novamente
somente em uma base limpa, pois ele interrompe ao detectar uma instalação
anterior.

## Snippets de demonstração

Em um arquivo SQL, digite um dos prefixos abaixo e confirme a sugestão:

- `banco-costa-demo`: transferência dentro de `BEGIN` e `ROLLBACK`;
- `banco-costa-resumo`: consulta as três Views do projeto.

O primeiro snippet é indicado para a apresentação porque mostra a operação sem
conservar alterações nos dados.
