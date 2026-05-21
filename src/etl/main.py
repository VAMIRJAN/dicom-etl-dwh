"""Точка запуска ETL-процесса."""

from __future__ import annotations

import argparse
from pathlib import Path

from etl.config import load_config
from etl.db import get_connection
from etl.dicom_reader import read_dicom_records
from etl.dwh_loader import load_staging_to_dwh
from etl.staging_loader import load_records_to_staging


def build_parser() -> argparse.ArgumentParser:
    """Создает аргументы командной строки для запуска ETL."""

    parser = argparse.ArgumentParser(
        description="ETL-загрузка DICOM-метаданных в PostgreSQL staging"
    )
    parser.add_argument(
        "--input-dir",
        type=Path,
        help="Папка с DICOM-файлами. Если не указана, используется DICOM_INPUT_DIR из .env.",
    )
    parser.add_argument(
        "--skip-dwh",
        action="store_true",
        help="Загрузить данные только в staging и не выполнять преобразование в DWH.",
    )
    return parser


def main() -> None:
    """Запускает чтение DICOM-файлов и загрузку метаданных в staging."""

    args = build_parser().parse_args()
    config = load_config()
    input_dir = args.input_dir or config.dicom_input_dir

    print(f"Папка DICOM: {input_dir}")
    records = read_dicom_records(input_dir)
    print(f"Найдено DICOM-файлов: {len(records)}")

    with get_connection(config.postgres) as connection:
        loaded_count = load_records_to_staging(connection, records)
        if not args.skip_dwh:
            load_staging_to_dwh(connection)

    print(f"Передано в staging: {loaded_count}")
    if not args.skip_dwh:
        print("DWH-слой обновлен")


if __name__ == "__main__":
    main()
