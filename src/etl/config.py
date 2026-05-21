"""Настройки проекта и чтение переменных окружения."""

from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

from dotenv import load_dotenv


@dataclass(frozen=True)
class PostgresConfig:
    """Настройки подключения к PostgreSQL."""

    dbname: str
    user: str
    password: str
    host: str
    port: int


@dataclass(frozen=True)
class AppConfig:
    """Общие настройки ETL-приложения."""

    postgres: PostgresConfig
    dicom_input_dir: Path


def load_config() -> AppConfig:
    """Загружает настройки из .env и переменных окружения."""

    load_dotenv()

    postgres = PostgresConfig(
        dbname=os.getenv("POSTGRES_DB", "dicom_etl"),
        user=os.getenv("POSTGRES_USER", "dicom_user"),
        password=os.getenv("POSTGRES_PASSWORD", "dicom_password"),
        host=os.getenv("POSTGRES_HOST", "localhost"),
        port=int(os.getenv("POSTGRES_PORT", "5432")),
    )

    return AppConfig(
        postgres=postgres,
        dicom_input_dir=Path(os.getenv("DICOM_INPUT_DIR", "./data/input")),
    )
