"""Подключение к PostgreSQL."""

from __future__ import annotations

import psycopg

from etl.config import PostgresConfig


def get_connection(config: PostgresConfig) -> psycopg.Connection:
    """Создает подключение к PostgreSQL."""

    return psycopg.connect(
        dbname=config.dbname,
        user=config.user,
        password=config.password,
        host=config.host,
        port=config.port,
    )
