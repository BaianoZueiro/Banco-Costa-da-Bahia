-- ============================================================================
-- TESTES AUTOMATIZADOS - BANCO COSTA DA BAHIA
-- Execute depois de sql/01_instalacao.sql.
--
-- Os testes que alteram dados usam transacoes e terminam em ROLLBACK.
-- Se uma regra nao funcionar, o script interrompe com a mensagem FALHOU.
-- Nenhum teste utiliza DELETE.
-- ============================================================================

SET search_path TO banco_costa, public;

-- ============================================================================
-- TESTE 1: VIEWS
-- ============================================================================

DO $$
DECLARE
    v_posicoes INTEGER;
    v_extrato INTEGER;
    v_meses INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_posicoes FROM vw_posicao_contas;
    SELECT COUNT(*) INTO v_extrato FROM vw_extrato_detalhado;
    SELECT COUNT(*) INTO v_meses FROM vw_indicadores_mensais;

    IF v_posicoes <> 5 THEN
        RAISE EXCEPTION
            'FALHOU - vw_posicao_contas deveria ter 5 linhas, encontrou %',
            v_posicoes;
    END IF;

    IF v_extrato <> 9 OR v_meses < 1 THEN
        RAISE EXCEPTION
            'FALHOU - views de extrato ou indicadores com quantidade inesperada';
    END IF;

    RAISE NOTICE 'PASSOU - as tres views retornaram os dados esperados';
END;
$$;

SELECT *
FROM vw_indicadores_mensais
ORDER BY mes;

-- ============================================================================
-- TESTE 2: TRIGGER DE DATA/HORA
-- ============================================================================

BEGIN;

UPDATE clientes
SET telefone = '(71) 90000-0000',
    atualizado_em = TIMESTAMP '2000-01-01 00:00:00'
WHERE id = 1;

DO $$
DECLARE
    v_atualizado_em TIMESTAMP;
BEGIN
    SELECT atualizado_em
    INTO v_atualizado_em
    FROM clientes
    WHERE id = 1;

    IF v_atualizado_em <= TIMESTAMP '2026-01-01 00:00:00' THEN
        RAISE EXCEPTION
            'FALHOU - trigger nao atualizou data e hora automaticamente';
    END IF;

    RAISE NOTICE 'PASSOU - trigger atualizou data e hora automaticamente';
END;
$$;

ROLLBACK;

-- ============================================================================
-- TESTE 3: TRIGGER DE LIMITE DA CONTA
-- ============================================================================

DO $$
DECLARE
    v_bloqueou BOOLEAN := FALSE;
BEGIN
    BEGIN
        UPDATE contas
        SET saldo = -999999.00
        WHERE id = 1;
    EXCEPTION
        WHEN SQLSTATE 'P0001' OR check_violation THEN
            v_bloqueou := TRUE;
            RAISE NOTICE 'Bloqueio esperado: %', SQLERRM;
    END;

    IF NOT v_bloqueou THEN
        RAISE EXCEPTION
            'FALHOU - trigger permitiu saldo abaixo do limite';
    END IF;

    RAISE NOTICE 'PASSOU - trigger protegeu o limite da conta';
END;
$$;

-- ============================================================================
-- TESTE 4: PROCEDURE DE SAQUE SEM SALDO
-- ============================================================================

DO $$
DECLARE
    v_bloqueou BOOLEAN := FALSE;
BEGIN
    BEGIN
        CALL sp_sacar(2, 100000.00, 'Tentativa de saque para teste');
    EXCEPTION
        WHEN SQLSTATE 'P0001' THEN
            v_bloqueou := TRUE;
            RAISE NOTICE 'Bloqueio esperado: %', SQLERRM;
    END;

    IF NOT v_bloqueou THEN
        RAISE EXCEPTION
            'FALHOU - procedure permitiu saque sem saldo';
    END IF;

    RAISE NOTICE 'PASSOU - procedure impediu saque sem saldo';
END;
$$;

-- ============================================================================
-- TESTE 5: TRANSFERENCIA ATOMICA
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_saldo_origem_antes NUMERIC(14, 2);
    v_saldo_destino_antes NUMERIC(14, 2);
    v_saldo_origem_depois NUMERIC(14, 2);
    v_saldo_destino_depois NUMERIC(14, 2);
    v_transferencia_id BIGINT := NULL;
    v_movimentos INTEGER;
BEGIN
    SELECT saldo INTO v_saldo_origem_antes FROM contas WHERE id = 1;
    SELECT saldo INTO v_saldo_destino_antes FROM contas WHERE id = 2;

    CALL sp_transferir(
        1,
        2,
        100.00,
        'Transferencia temporaria do teste',
        v_transferencia_id
    );

    SELECT saldo INTO v_saldo_origem_depois FROM contas WHERE id = 1;
    SELECT saldo INTO v_saldo_destino_depois FROM contas WHERE id = 2;
    SELECT COUNT(*)
    INTO v_movimentos
    FROM movimentacoes
    WHERE transferencia_id = v_transferencia_id;

    IF v_saldo_origem_depois <> v_saldo_origem_antes - 100.00
       OR v_saldo_destino_depois <> v_saldo_destino_antes + 100.00
       OR v_movimentos <> 2 THEN
        RAISE EXCEPTION
            'FALHOU - transferencia nao atualizou os dois saldos e o extrato';
    END IF;

    RAISE NOTICE
        'PASSOU - transferencia atualizou os dois saldos e gerou dois movimentos';
END;
$$;

ROLLBACK;

-- ============================================================================
-- TESTE 6: AUDITORIA DE CONTAS
-- ============================================================================

BEGIN;

DO $$
DECLARE
    v_antes INTEGER;
    v_depois INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO v_antes
    FROM auditoria_contas
    WHERE conta_id = 1
      AND operacao = 'UPDATE';

    UPDATE contas
    SET limite_credito = limite_credito + 50.00
    WHERE id = 1;

    SELECT COUNT(*)
    INTO v_depois
    FROM auditoria_contas
    WHERE conta_id = 1
      AND operacao = 'UPDATE';

    IF v_depois <> v_antes + 1 THEN
        RAISE EXCEPTION
            'FALHOU - auditoria nao registrou o UPDATE da conta';
    END IF;

    RAISE NOTICE 'PASSOU - auditoria registrou a alteracao da conta';
END;
$$;

ROLLBACK;

-- ============================================================================
-- TESTE 7: EXTRATO IMUTAVEL
-- ============================================================================

DO $$
DECLARE
    v_bloqueou BOOLEAN := FALSE;
BEGIN
    BEGIN
        UPDATE movimentacoes
        SET descricao = 'Alteracao proibida pelo teste'
        WHERE id = 1;
    EXCEPTION
        WHEN SQLSTATE 'P0001' THEN
            v_bloqueou := TRUE;
            RAISE NOTICE 'Bloqueio esperado: %', SQLERRM;
    END;

    IF NOT v_bloqueou THEN
        RAISE EXCEPTION
            'FALHOU - trigger permitiu alterar uma movimentacao';
    END IF;

    RAISE NOTICE 'PASSOU - trigger manteve o extrato imutavel';
END;
$$;

-- ============================================================================
-- TESTE 8: CONTA BLOQUEADA
-- ============================================================================

DO $$
DECLARE
    v_bloqueou BOOLEAN := FALSE;
BEGIN
    BEGIN
        CALL sp_depositar(5, 100.00, 'Deposito temporario do teste');
    EXCEPTION
        WHEN SQLSTATE 'P0001' THEN
            v_bloqueou := TRUE;
            RAISE NOTICE 'Bloqueio esperado: %', SQLERRM;
    END;

    IF NOT v_bloqueou THEN
        RAISE EXCEPTION
            'FALHOU - procedure operou uma conta bloqueada';
    END IF;

    RAISE NOTICE 'PASSOU - procedure respeitou o status da conta';
END;
$$;

-- ============================================================================
-- TESTE 9: INVENTARIO DOS OBJETOS
-- ============================================================================

SELECT table_name AS view_criada
FROM information_schema.views
WHERE table_schema = 'banco_costa'
ORDER BY table_name;

SELECT trigger_name AS trigger_criada,
       event_object_table AS tabela
FROM information_schema.triggers
WHERE trigger_schema = 'banco_costa'
ORDER BY trigger_name;

SELECT routine_name AS rotina_criada,
       routine_type AS tipo
FROM information_schema.routines
WHERE routine_schema = 'banco_costa'
ORDER BY routine_type, routine_name;

SELECT 'TODOS OS TESTES FORAM EXECUTADOS' AS resultado_final;

