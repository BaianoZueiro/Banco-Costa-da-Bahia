-- ============================================================================
-- PROJETO FINAL - BANCO DE DADOS II
-- BANCO COSTA DA BAHIA: NUCLEO BANCARIO DIDATICO
-- SGBD: PostgreSQL 11+
--
-- Conteudos aplicados:
--   1. Views (obrigatorio)
--   2. Triggers e funcoes de trigger
--   3. Stored Procedures em PL/pgSQL
--   4. Joins, CTEs, agregacoes, constraints, JSONB e indices
--
-- SEGURANCA: o script nao apaga schemas nem tabelas existentes.
-- Execute uma unica vez em um banco de estudos.
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS banco_costa;
SET search_path TO banco_costa, public;

DO $$
BEGIN
    IF to_regclass('banco_costa.clientes') IS NOT NULL THEN
        RAISE EXCEPTION
            'O schema banco_costa ja esta instalado. Use outro banco ou remova o schema conscientemente antes de reinstalar.';
    END IF;
END;
$$;

-- ============================================================================
-- 1. TABELAS E RESTRICOES
-- ============================================================================

CREATE TABLE clientes (
    id              INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome            VARCHAR(120) NOT NULL,
    cpf             VARCHAR(14) NOT NULL UNIQUE,
    email           VARCHAR(150) NOT NULL UNIQUE,
    telefone        VARCHAR(20),
    data_nascimento DATE NOT NULL,
    ativo           BOOLEAN NOT NULL DEFAULT TRUE,
    criado_em       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    atualizado_em   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_cliente_nome
        CHECK (char_length(trim(nome)) >= 3)
);

CREATE TABLE agencias (
    id          INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo      VARCHAR(10) NOT NULL UNIQUE,
    nome        VARCHAR(100) NOT NULL,
    cidade      VARCHAR(100) NOT NULL,
    uf          CHAR(2) NOT NULL,
    ativa       BOOLEAN NOT NULL DEFAULT TRUE,
    criado_em   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_agencia_uf
        CHECK (uf ~ '^[A-Z]{2}$')
);

CREATE TABLE contas (
    id               INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cliente_id       INTEGER NOT NULL,
    agencia_id       INTEGER NOT NULL,
    numero           VARCHAR(20) NOT NULL UNIQUE,
    tipo             VARCHAR(20) NOT NULL,
    status           VARCHAR(20) NOT NULL DEFAULT 'ATIVA',
    saldo            NUMERIC(14, 2) NOT NULL DEFAULT 0,
    limite_credito   NUMERIC(14, 2) NOT NULL DEFAULT 0,
    criado_em        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    atualizado_em    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_conta_cliente
        FOREIGN KEY (cliente_id) REFERENCES clientes (id),
    CONSTRAINT fk_conta_agencia
        FOREIGN KEY (agencia_id) REFERENCES agencias (id),
    CONSTRAINT chk_conta_tipo
        CHECK (tipo IN ('CORRENTE', 'POUPANCA')),
    CONSTRAINT chk_conta_status
        CHECK (status IN ('ATIVA', 'BLOQUEADA', 'ENCERRADA')),
    CONSTRAINT chk_conta_limite
        CHECK (limite_credito >= 0),
    CONSTRAINT chk_conta_saldo_limite
        CHECK (saldo >= -limite_credito)
);

CREATE TABLE transferencias (
    id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    conta_origem_id    INTEGER NOT NULL,
    conta_destino_id   INTEGER NOT NULL,
    valor              NUMERIC(14, 2) NOT NULL,
    status             VARCHAR(20) NOT NULL DEFAULT 'CONCLUIDA',
    descricao          VARCHAR(250),
    criado_em          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_transferencia_origem
        FOREIGN KEY (conta_origem_id) REFERENCES contas (id),
    CONSTRAINT fk_transferencia_destino
        FOREIGN KEY (conta_destino_id) REFERENCES contas (id),
    CONSTRAINT chk_transferencia_contas
        CHECK (conta_origem_id <> conta_destino_id),
    CONSTRAINT chk_transferencia_valor
        CHECK (valor > 0),
    CONSTRAINT chk_transferencia_status
        CHECK (status IN ('CONCLUIDA', 'ESTORNADA'))
);

CREATE TABLE movimentacoes (
    id                    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    conta_id              INTEGER NOT NULL,
    conta_contraparte_id  INTEGER,
    transferencia_id      BIGINT,
    tipo                  VARCHAR(30) NOT NULL,
    valor                 NUMERIC(14, 2) NOT NULL,
    saldo_anterior        NUMERIC(14, 2) NOT NULL,
    saldo_posterior       NUMERIC(14, 2) NOT NULL,
    descricao             VARCHAR(250),
    criado_em             TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_movimentacao_conta
        FOREIGN KEY (conta_id) REFERENCES contas (id),
    CONSTRAINT fk_movimentacao_contraparte
        FOREIGN KEY (conta_contraparte_id) REFERENCES contas (id),
    CONSTRAINT fk_movimentacao_transferencia
        FOREIGN KEY (transferencia_id) REFERENCES transferencias (id),
    CONSTRAINT chk_movimentacao_tipo
        CHECK (tipo IN (
            'DEPOSITO',
            'SAQUE',
            'TRANSFERENCIA_ENVIADA',
            'TRANSFERENCIA_RECEBIDA'
        )),
    CONSTRAINT chk_movimentacao_valor
        CHECK (valor > 0)
);

CREATE TABLE auditoria_contas (
    id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    conta_id          INTEGER NOT NULL,
    operacao          VARCHAR(10) NOT NULL,
    usuario_banco     VARCHAR(100) NOT NULL,
    data_hora         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    dados_anteriores  JSONB,
    dados_novos       JSONB,
    CONSTRAINT chk_auditoria_operacao
        CHECK (operacao IN ('INSERT', 'UPDATE', 'DELETE'))
);

-- Indices alinhados com as consultas de saldo, extrato e transferencia.
CREATE INDEX idx_contas_cliente
    ON contas (cliente_id, status);

CREATE INDEX idx_movimentacoes_conta_data
    ON movimentacoes (conta_id, criado_em DESC);

CREATE INDEX idx_transferencias_origem_data
    ON transferencias (conta_origem_id, criado_em DESC);

CREATE INDEX idx_transferencias_destino_data
    ON transferencias (conta_destino_id, criado_em DESC);

CREATE INDEX idx_auditoria_conta_data
    ON auditoria_contas (conta_id, data_hora DESC);

-- ============================================================================
-- 2. FUNCOES DE TRIGGER E TRIGGERS
-- ============================================================================

-- 2.1 Atualiza automaticamente data e hora em cada UPDATE.
CREATE OR REPLACE FUNCTION fn_atualizar_data_hora()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.atualizado_em := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_clientes_atualizar_data_hora
BEFORE UPDATE ON clientes
FOR EACH ROW
EXECUTE FUNCTION fn_atualizar_data_hora();

CREATE TRIGGER trg_contas_atualizar_data_hora
BEFORE UPDATE ON contas
FOR EACH ROW
EXECUTE FUNCTION fn_atualizar_data_hora();

-- 2.2 Valida regras bancarias antes de inserir ou atualizar uma conta.
CREATE OR REPLACE FUNCTION fn_validar_conta()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.tipo = 'POUPANCA' AND NEW.limite_credito <> 0 THEN
        RAISE EXCEPTION
            'Conta poupanca nao pode possuir limite de credito'
            USING ERRCODE = 'P0001';
    END IF;

    IF NEW.saldo < -NEW.limite_credito THEN
        RAISE EXCEPTION
            'Saldo % ultrapassa o limite disponivel de %',
            NEW.saldo,
            NEW.limite_credito
            USING ERRCODE = 'P0001';
    END IF;

    IF NEW.status = 'ENCERRADA' AND NEW.saldo <> 0 THEN
        RAISE EXCEPTION
            'Conta so pode ser encerrada com saldo igual a zero'
            USING ERRCODE = 'P0001';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_contas_validar
BEFORE INSERT OR UPDATE ON contas
FOR EACH ROW
EXECUTE FUNCTION fn_validar_conta();

-- 2.3 Gera historico de INSERT, UPDATE e DELETE em JSONB.
CREATE OR REPLACE FUNCTION fn_auditar_contas()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO auditoria_contas (
            conta_id,
            operacao,
            usuario_banco,
            dados_anteriores,
            dados_novos
        ) VALUES (
            NEW.id,
            TG_OP,
            CURRENT_USER,
            NULL,
            to_jsonb(NEW)
        );
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO auditoria_contas (
            conta_id,
            operacao,
            usuario_banco,
            dados_anteriores,
            dados_novos
        ) VALUES (
            NEW.id,
            TG_OP,
            CURRENT_USER,
            to_jsonb(OLD),
            to_jsonb(NEW)
        );
        RETURN NEW;
    ELSE
        INSERT INTO auditoria_contas (
            conta_id,
            operacao,
            usuario_banco,
            dados_anteriores,
            dados_novos
        ) VALUES (
            OLD.id,
            TG_OP,
            CURRENT_USER,
            to_jsonb(OLD),
            NULL
        );
        RETURN OLD;
    END IF;
END;
$$;

CREATE TRIGGER trg_contas_auditar
AFTER INSERT OR UPDATE OR DELETE ON contas
FOR EACH ROW
EXECUTE FUNCTION fn_auditar_contas();

-- 2.4 Uma conta com movimentacoes nao pode ser excluida.
CREATE OR REPLACE FUNCTION fn_bloquear_exclusao_conta_movimentada()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM movimentacoes
        WHERE conta_id = OLD.id
    ) THEN
        RAISE EXCEPTION
            'Conta % possui movimentacoes e nao pode ser excluida',
            OLD.numero
            USING ERRCODE = 'P0001';
    END IF;

    RETURN OLD;
END;
$$;

CREATE TRIGGER trg_contas_bloquear_exclusao
BEFORE DELETE ON contas
FOR EACH ROW
EXECUTE FUNCTION fn_bloquear_exclusao_conta_movimentada();

-- 2.5 O extrato financeiro e imutavel: ajustes exigem nova movimentacao.
CREATE OR REPLACE FUNCTION fn_movimentacoes_imutaveis()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION
        'Movimentacoes nao podem ser alteradas ou excluidas; registre uma operacao compensatoria'
        USING ERRCODE = 'P0001';
END;
$$;

CREATE TRIGGER trg_movimentacoes_imutaveis
BEFORE UPDATE OR DELETE ON movimentacoes
FOR EACH ROW
EXECUTE FUNCTION fn_movimentacoes_imutaveis();

-- ============================================================================
-- 3. STORED PROCEDURES
-- ============================================================================

-- 3.1 Deposita em uma conta ativa e registra o extrato.
CREATE OR REPLACE PROCEDURE sp_depositar (
    IN p_conta_id INTEGER,
    IN p_valor NUMERIC,
    IN p_descricao VARCHAR(250)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status contas.status%TYPE;
    v_saldo_anterior contas.saldo%TYPE;
    v_saldo_posterior contas.saldo%TYPE;
BEGIN
    IF p_valor <= 0 THEN
        RAISE EXCEPTION 'Valor do deposito deve ser positivo'
            USING ERRCODE = 'P0001';
    END IF;

    SELECT status, saldo
    INTO v_status, v_saldo_anterior
    FROM contas
    WHERE id = p_conta_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Conta % nao encontrada', p_conta_id
            USING ERRCODE = 'P0001';
    END IF;

    IF v_status <> 'ATIVA' THEN
        RAISE EXCEPTION 'Conta % nao esta ativa; status atual: %', p_conta_id, v_status
            USING ERRCODE = 'P0001';
    END IF;

    v_saldo_posterior := v_saldo_anterior + p_valor;

    UPDATE contas
    SET saldo = v_saldo_posterior
    WHERE id = p_conta_id;

    INSERT INTO movimentacoes (
        conta_id,
        tipo,
        valor,
        saldo_anterior,
        saldo_posterior,
        descricao
    ) VALUES (
        p_conta_id,
        'DEPOSITO',
        p_valor,
        v_saldo_anterior,
        v_saldo_posterior,
        p_descricao
    );

    RAISE NOTICE 'Deposito de R$ % realizado na conta %', p_valor, p_conta_id;
END;
$$;

-- 3.2 Saca respeitando saldo e limite de credito.
CREATE OR REPLACE PROCEDURE sp_sacar (
    IN p_conta_id INTEGER,
    IN p_valor NUMERIC,
    IN p_descricao VARCHAR(250)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status contas.status%TYPE;
    v_saldo_anterior contas.saldo%TYPE;
    v_limite contas.limite_credito%TYPE;
    v_saldo_posterior contas.saldo%TYPE;
BEGIN
    IF p_valor <= 0 THEN
        RAISE EXCEPTION 'Valor do saque deve ser positivo'
            USING ERRCODE = 'P0001';
    END IF;

    SELECT status, saldo, limite_credito
    INTO v_status, v_saldo_anterior, v_limite
    FROM contas
    WHERE id = p_conta_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Conta % nao encontrada', p_conta_id
            USING ERRCODE = 'P0001';
    END IF;

    IF v_status <> 'ATIVA' THEN
        RAISE EXCEPTION 'Conta % nao esta ativa; status atual: %', p_conta_id, v_status
            USING ERRCODE = 'P0001';
    END IF;

    v_saldo_posterior := v_saldo_anterior - p_valor;

    IF v_saldo_posterior < -v_limite THEN
        RAISE EXCEPTION
            'Saldo insuficiente: disponivel R$ %, solicitado R$ %',
            v_saldo_anterior + v_limite,
            p_valor
            USING ERRCODE = 'P0001';
    END IF;

    UPDATE contas
    SET saldo = v_saldo_posterior
    WHERE id = p_conta_id;

    INSERT INTO movimentacoes (
        conta_id,
        tipo,
        valor,
        saldo_anterior,
        saldo_posterior,
        descricao
    ) VALUES (
        p_conta_id,
        'SAQUE',
        p_valor,
        v_saldo_anterior,
        v_saldo_posterior,
        p_descricao
    );

    RAISE NOTICE 'Saque de R$ % realizado na conta %', p_valor, p_conta_id;
END;
$$;

-- 3.3 Transfere de forma atomica e devolve o id da transferencia.
CREATE OR REPLACE PROCEDURE sp_transferir (
    IN p_conta_origem_id INTEGER,
    IN p_conta_destino_id INTEGER,
    IN p_valor NUMERIC,
    IN p_descricao VARCHAR(250),
    INOUT p_transferencia_id BIGINT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status_origem contas.status%TYPE;
    v_status_destino contas.status%TYPE;
    v_saldo_origem contas.saldo%TYPE;
    v_saldo_destino contas.saldo%TYPE;
    v_limite_origem contas.limite_credito%TYPE;
BEGIN
    IF p_conta_origem_id = p_conta_destino_id THEN
        RAISE EXCEPTION 'Conta de origem e destino devem ser diferentes'
            USING ERRCODE = 'P0001';
    END IF;

    IF p_valor <= 0 THEN
        RAISE EXCEPTION 'Valor da transferencia deve ser positivo'
            USING ERRCODE = 'P0001';
    END IF;

    -- Ordem fixa de bloqueio reduz risco de deadlock entre transferencias.
    PERFORM id
    FROM contas
    WHERE id IN (p_conta_origem_id, p_conta_destino_id)
    ORDER BY id
    FOR UPDATE;

    SELECT status, saldo, limite_credito
    INTO v_status_origem, v_saldo_origem, v_limite_origem
    FROM contas
    WHERE id = p_conta_origem_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Conta de origem % nao encontrada', p_conta_origem_id
            USING ERRCODE = 'P0001';
    END IF;

    SELECT status, saldo
    INTO v_status_destino, v_saldo_destino
    FROM contas
    WHERE id = p_conta_destino_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Conta de destino % nao encontrada', p_conta_destino_id
            USING ERRCODE = 'P0001';
    END IF;

    IF v_status_origem <> 'ATIVA' OR v_status_destino <> 'ATIVA' THEN
        RAISE EXCEPTION
            'As duas contas devem estar ativas; origem %, destino %',
            v_status_origem,
            v_status_destino
            USING ERRCODE = 'P0001';
    END IF;

    IF v_saldo_origem - p_valor < -v_limite_origem THEN
        RAISE EXCEPTION
            'Saldo insuficiente para transferencia: disponivel R$ %, solicitado R$ %',
            v_saldo_origem + v_limite_origem,
            p_valor
            USING ERRCODE = 'P0001';
    END IF;

    UPDATE contas
    SET saldo = saldo - p_valor
    WHERE id = p_conta_origem_id;

    UPDATE contas
    SET saldo = saldo + p_valor
    WHERE id = p_conta_destino_id;

    INSERT INTO transferencias (
        conta_origem_id,
        conta_destino_id,
        valor,
        status,
        descricao
    ) VALUES (
        p_conta_origem_id,
        p_conta_destino_id,
        p_valor,
        'CONCLUIDA',
        p_descricao
    )
    RETURNING id INTO p_transferencia_id;

    INSERT INTO movimentacoes (
        conta_id,
        conta_contraparte_id,
        transferencia_id,
        tipo,
        valor,
        saldo_anterior,
        saldo_posterior,
        descricao
    ) VALUES
        (
            p_conta_origem_id,
            p_conta_destino_id,
            p_transferencia_id,
            'TRANSFERENCIA_ENVIADA',
            p_valor,
            v_saldo_origem,
            v_saldo_origem - p_valor,
            p_descricao
        ),
        (
            p_conta_destino_id,
            p_conta_origem_id,
            p_transferencia_id,
            'TRANSFERENCIA_RECEBIDA',
            p_valor,
            v_saldo_destino,
            v_saldo_destino + p_valor,
            p_descricao
        );

    RAISE NOTICE
        'Transferencia % concluida: conta % -> conta %, valor R$ %',
        p_transferencia_id,
        p_conta_origem_id,
        p_conta_destino_id,
        p_valor;
END;
$$;

-- ============================================================================
-- 4. VIEWS
-- ============================================================================

-- 4.1 Posicao consolidada das contas com cliente e agencia.
CREATE OR REPLACE VIEW vw_posicao_contas AS
SELECT
    c.id AS conta_id,
    c.numero AS conta,
    c.tipo,
    c.status,
    c.saldo,
    c.limite_credito,
    c.saldo + c.limite_credito AS saldo_disponivel,
    cl.id AS cliente_id,
    cl.nome AS cliente,
    cl.cpf,
    a.codigo AS agencia,
    a.nome AS nome_agencia,
    a.cidade,
    a.uf,
    c.atualizado_em
FROM contas AS c
INNER JOIN clientes AS cl
        ON cl.id = c.cliente_id
INNER JOIN agencias AS a
        ON a.id = c.agencia_id;

COMMENT ON VIEW vw_posicao_contas IS
    'Posicao consolidada de contas, titulares, agencias, saldos e limites.';

-- 4.2 Extrato detalhado com contraparte e transferencia relacionada.
CREATE OR REPLACE VIEW vw_extrato_detalhado AS
SELECT
    m.id AS movimentacao_id,
    m.criado_em,
    m.tipo,
    m.valor,
    m.saldo_anterior,
    m.saldo_posterior,
    m.descricao,
    c.id AS conta_id,
    c.numero AS conta,
    cl.nome AS titular,
    cc.numero AS conta_contraparte,
    clc.nome AS titular_contraparte,
    m.transferencia_id
FROM movimentacoes AS m
INNER JOIN contas AS c
        ON c.id = m.conta_id
INNER JOIN clientes AS cl
        ON cl.id = c.cliente_id
LEFT JOIN contas AS cc
       ON cc.id = m.conta_contraparte_id
LEFT JOIN clientes AS clc
       ON clc.id = cc.cliente_id;

COMMENT ON VIEW vw_extrato_detalhado IS
    'Extrato com saldo antes/depois e dados da contraparte.';

-- 4.3 Indicadores mensais com CTE, filtros e agregacoes.
CREATE OR REPLACE VIEW vw_indicadores_mensais AS
WITH resumo AS (
    SELECT
        date_trunc('month', criado_em)::DATE AS mes,
        COUNT(*) AS total_movimentacoes,
        COUNT(*) FILTER (WHERE tipo = 'DEPOSITO') AS depositos,
        COUNT(*) FILTER (WHERE tipo = 'SAQUE') AS saques,
        COUNT(*) FILTER (
            WHERE tipo IN ('TRANSFERENCIA_ENVIADA', 'TRANSFERENCIA_RECEBIDA')
        ) AS movimentos_transferencia,
        COALESCE(
            SUM(valor) FILTER (
                WHERE tipo IN ('DEPOSITO', 'TRANSFERENCIA_RECEBIDA')
            ),
            0
        ) AS total_creditos,
        COALESCE(
            SUM(valor) FILTER (
                WHERE tipo IN ('SAQUE', 'TRANSFERENCIA_ENVIADA')
            ),
            0
        ) AS total_debitos
    FROM movimentacoes
    GROUP BY date_trunc('month', criado_em)::DATE
)
SELECT
    mes,
    total_movimentacoes,
    depositos,
    saques,
    movimentos_transferencia,
    total_creditos,
    total_debitos,
    total_creditos - total_debitos AS fluxo_liquido
FROM resumo;

COMMENT ON VIEW vw_indicadores_mensais IS
    'Indicadores mensais de volume, creditos, debitos e transferencias.';

-- ============================================================================
-- 5. DADOS DE DEMONSTRACAO
-- ============================================================================

INSERT INTO clientes (
    nome,
    cpf,
    email,
    telefone,
    data_nascimento
) VALUES
    ('Marina Costa', '111.111.111-11', 'marina.costa@exemplo.com',
     '(71) 99999-1101', DATE '1991-05-14'),
    ('Joao Almeida', '222.222.222-22', 'joao.almeida@exemplo.com',
     '(71) 99999-2202', DATE '1986-08-09'),
    ('Larissa Santos', '333.333.333-33', 'larissa.santos@exemplo.com',
     '(73) 99999-3303', DATE '1997-11-21'),
    ('Rafael Oliveira', '444.444.444-44', 'rafael.oliveira@exemplo.com',
     '(75) 99999-4404', DATE '1982-02-03');

INSERT INTO agencias (codigo, nome, cidade, uf) VALUES
    ('0001', 'Agencia Salvador Centro', 'Salvador', 'BA'),
    ('0002', 'Agencia Costa do Cacau', 'Ilheus', 'BA');

INSERT INTO contas (
    cliente_id,
    agencia_id,
    numero,
    tipo,
    status,
    limite_credito
) VALUES
    (1, 1, '10001-1', 'CORRENTE', 'ATIVA', 500.00),
    (1, 1, '10001-2', 'POUPANCA', 'ATIVA', 0.00),
    (2, 1, '20002-1', 'CORRENTE', 'ATIVA', 1000.00),
    (3, 2, '30003-1', 'CORRENTE', 'ATIVA', 250.00),
    (4, 2, '40004-1', 'CORRENTE', 'BLOQUEADA', 300.00);

CALL sp_depositar(1, 2000.00, 'Deposito inicial');
CALL sp_depositar(2, 3500.00, 'Aplicacao inicial em poupanca');
CALL sp_depositar(3, 5000.00, 'Deposito inicial');
CALL sp_depositar(4, 1200.00, 'Deposito inicial');

CALL sp_transferir(
    1,
    3,
    450.00,
    'Pagamento de servico',
    NULL
);

CALL sp_sacar(3, 300.00, 'Saque em caixa eletronico');
CALL sp_sacar(4, 150.00, 'Saque em caixa eletronico');
CALL sp_depositar(1, 250.00, 'Credito de reembolso');

-- ============================================================================
-- 6. CONFIRMACAO DA INSTALACAO
-- ============================================================================

SELECT
    'INSTALACAO CONCLUIDA' AS resultado,
    (SELECT COUNT(*) FROM clientes) AS clientes,
    (SELECT COUNT(*) FROM contas) AS contas,
    (SELECT COUNT(*) FROM movimentacoes) AS movimentacoes;

SELECT *
FROM vw_posicao_contas
ORDER BY conta_id;

