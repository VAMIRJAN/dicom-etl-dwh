"""Загрузка данных из staging-слоя в Kimball DWH."""

from __future__ import annotations

from pathlib import Path

import psycopg


def load_staging_to_dwh(connection: psycopg.Connection) -> None:
    """Выполняет SQL-сценарий преобразования staging-данных в DWH."""

    sql_path = Path(__file__).parents[2] / "sql" / "04_load_dwh_from_staging.sql"
    sql = sql_path.read_text(encoding="utf-8")

    with connection.cursor() as cursor:
        cursor.execute(sql)

    connection.commit()

