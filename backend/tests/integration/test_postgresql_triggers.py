import os
from pathlib import Path
from uuid import uuid4

import psycopg
import pytest
from psycopg import sql


TEST_URL_ENV = "POSTGRES_TEST_URL"
TEST_DATABASE_PREFIX = "fdc02_"
pytestmark = pytest.mark.postgresql


@pytest.fixture(scope="module")
def database():
    test_url = os.environ.get(TEST_URL_ENV)
    if not test_url:
        pytest.fail(
            f"{TEST_URL_ENV} is required; run scripts/test-postgresql.ps1 "
            "to create an isolated PostgreSQL 16 instance"
        )

    with psycopg.connect(test_url, autocommit=True) as connection:
        database_name = connection.execute("SELECT current_database()").fetchone()[0]
        if connection.info.host not in {"127.0.0.1", "localhost", "::1"}:
            pytest.fail(f"{TEST_URL_ENV} must target localhost, not {connection.info.host!r}")
        if not database_name.startswith(TEST_DATABASE_PREFIX):
            pytest.fail(
                f"{TEST_URL_ENV} database must start with {TEST_DATABASE_PREFIX!r}, "
                f"not {database_name!r}"
            )
        if connection.info.server_version // 10000 != 16:
            pytest.fail(
                "PostgreSQL 16 is required, got server version "
                f"{connection.info.server_version}"
            )

        schema_name = f"fdc02_{uuid4().hex}"
        connection.execute(sql.SQL("CREATE SCHEMA {}").format(sql.Identifier(schema_name)))
        connection.execute(
            sql.SQL("SET search_path TO {}").format(sql.Identifier(schema_name))
        )
        schema_sql = (
            Path(__file__).resolve().parents[3] / "database" / "schema.sql"
        ).read_text(encoding="utf-8")

        try:
            connection.execute(schema_sql)
            yield connection
        finally:
            connection.execute("SET search_path TO public")
            connection.execute(
                sql.SQL("DROP SCHEMA {} CASCADE").format(sql.Identifier(schema_name))
            )


def _insert_id(connection, statement, parameters):
    return connection.execute(statement, parameters).fetchone()[0]


def _seed_conflicting_proposals(connection):
    user_id = _insert_id(
        connection,
        "INSERT INTO usuario (email, password_hash) VALUES (%s, %s) RETURNING id",
        ("fdc02@example.test", "not-a-real-password-hash"),
    )
    bank_source_id = _insert_id(
        connection,
        """
        INSERT INTO fuente_datos (tipo_origen, codigo, nombre)
        VALUES ('BANCO', 'FDC02_BANK', 'FDC-02 bank') RETURNING id
        """,
        (),
    )
    receipt_source_id = _insert_id(
        connection,
        """
        INSERT INTO fuente_datos (tipo_origen, codigo, nombre)
        VALUES ('COMPROBANTES', 'FDC02_RECEIPTS', 'FDC-02 receipts') RETURNING id
        """,
        (),
    )
    movement_template_id = _insert_id(
        connection,
        """
        INSERT INTO plantilla_importacion (fuente_id, nombre, tipo, version)
        VALUES (%s, 'FDC-02 movement', 'MOVIMIENTO', 1) RETURNING id
        """,
        (bank_source_id,),
    )
    receipt_template_id = _insert_id(
        connection,
        """
        INSERT INTO plantilla_importacion (fuente_id, nombre, tipo, version)
        VALUES (%s, 'FDC-02 receipt', 'COMPROBANTE', 1) RETURNING id
        """,
        (receipt_source_id,),
    )

    batch_sql = """
        INSERT INTO lote_carga (
            fuente_id, plantilla_id, plantilla_solicitada, usuario_id, tipo,
            nombre_archivo, huella_archivo, contenido_archivo, estado, finalizado_en
        ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, 'PROCESADO', now())
        RETURNING id
    """
    movement_batch_id = _insert_id(
        connection,
        batch_sql,
        (
            bank_source_id,
            movement_template_id,
            "FDC-02 movement",
            user_id,
            "MOVIMIENTO",
            "movement.csv",
            b"m" * 32,
            b"movement",
        ),
    )
    receipt_batch_id = _insert_id(
        connection,
        batch_sql,
        (
            receipt_source_id,
            receipt_template_id,
            "FDC-02 receipt",
            user_id,
            "COMPROBANTE",
            "receipts.csv",
            b"r" * 32,
            b"receipts",
        ),
    )

    record_sql = """
        INSERT INTO registro_importado (
            lote_id, fuente_id, numero_fila, tipo, estado, clave_duplicado,
            datos_originales
        ) VALUES (%s, %s, %s, %s, 'PENDIENTE', %s, '{}'::jsonb)
        RETURNING id
    """
    movement_id = _insert_id(
        connection,
        record_sql,
        (movement_batch_id, bank_source_id, 2, "MOVIMIENTO", b"m" * 32),
    )
    receipt_one_id = _insert_id(
        connection,
        record_sql,
        (receipt_batch_id, receipt_source_id, 2, "COMPROBANTE", b"1" * 32),
    )
    receipt_two_id = _insert_id(
        connection,
        record_sql,
        (receipt_batch_id, receipt_source_id, 3, "COMPROBANTE", b"2" * 32),
    )
    connection.execute(
        """
        INSERT INTO movimiento_bancario
            (registro_id, fecha, monto, moneda, es_credito)
        VALUES (%s, DATE '2026-11-30', 100.00, 'ARS', true)
        """,
        (movement_id,),
    )
    with connection.cursor() as cursor:
        cursor.executemany(
            """
            INSERT INTO comprobante (registro_id, fecha, monto, moneda, clase)
            VALUES (%s, DATE '2026-11-30', 100.00, 'ARS', 'COBRO')
            """,
            [(receipt_one_id,), (receipt_two_id,)],
        )

    proposal_sql = """
        INSERT INTO propuesta_conciliacion (
            movimiento_id, comprobante_id, normalizador_version, version_regla,
            huella_evaluacion, origen_tipo, lote_origen_id, score_referencia,
            coincidencia_exacta, diferencia_dias, explicacion
        ) VALUES (%s, %s, 'v1', 'FDC-02', %s, 'LOTE', %s, 1, true, 0, '{}'::jsonb)
        RETURNING id
    """
    selected_proposal_id = _insert_id(
        connection,
        proposal_sql,
        (movement_id, receipt_one_id, b"a" * 32, movement_batch_id),
    )
    conflicting_proposal_id = _insert_id(
        connection,
        proposal_sql,
        (movement_id, receipt_two_id, b"b" * 32, movement_batch_id),
    )
    return {
        "user_id": user_id,
        "movement_id": movement_id,
        "receipt_id": receipt_one_id,
        "selected_proposal_id": selected_proposal_id,
        "conflicting_proposal_id": conflicting_proposal_id,
    }


def test_active_reconciliation_requires_confirmation_and_expires_conflict(database):
    with database.transaction():
        ids = _seed_conflicting_proposals(database)

    reconciliation_sql = """
        INSERT INTO conciliacion
            (propuesta_id, movimiento_id, comprobante_id, confirmada_por)
        VALUES (%s, %s, %s, %s)
    """
    reconciliation_parameters = (
        ids["selected_proposal_id"],
        ids["movement_id"],
        ids["receipt_id"],
        ids["user_id"],
    )

    with pytest.raises(
        psycopg.errors.RaiseException,
        match="conciliacion activa requiere propuesta confirmada para la misma pareja",
    ):
        with database.transaction():
            database.execute(reconciliation_sql, reconciliation_parameters)

    with database.transaction():
        database.execute(
            """
            UPDATE propuesta_conciliacion
               SET estado = 'CONFIRMADA', decidida_por = %s, decidida_en = now()
             WHERE id = %s
            """,
            (ids["user_id"], ids["selected_proposal_id"]),
        )
        database.execute(reconciliation_sql, reconciliation_parameters)

        conflicting_state = database.execute(
            """
            SELECT estado, decidida_en IS NOT NULL
              FROM propuesta_conciliacion
             WHERE id = %s
            """,
            (ids["conflicting_proposal_id"],),
        ).fetchone()

    assert conflicting_state == ("CADUCADA", True)
