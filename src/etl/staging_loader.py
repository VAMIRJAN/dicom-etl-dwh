"""Загрузка извлеченных DICOM-метаданных в staging-таблицу PostgreSQL."""

from __future__ import annotations

from typing import Any

import psycopg
from psycopg.types.json import Jsonb


STAGING_COLUMNS = [
    "source_file",
    "file_name",
    "file_size_bytes",
    "file_hash",
    "patient_id_hash",
    "patient_sex",
    "patient_age",
    "study_instance_uid",
    "study_date",
    "study_time",
    "study_description",
    "accession_number_hash",
    "series_instance_uid",
    "series_number",
    "series_description",
    "protocol_name",
    "sop_instance_uid",
    "instance_number",
    "image_type",
    "modality",
    "body_part_examined",
    "manufacturer",
    "manufacturer_model_name",
    "station_name",
    "software_versions",
    "device_serial_number_hash",
    "rows_count",
    "columns_count",
    "pixel_spacing",
    "slice_thickness",
    "spacing_between_slices",
    "image_orientation_patient",
    "image_position_patient",
    "kvp",
    "exposure_time",
    "xray_tube_current",
    "exposure",
    "convolution_kernel",
    "magnetic_field_strength",
    "repetition_time",
    "echo_time",
    "inversion_time",
    "flip_angle",
    "raw_metadata",
]


def load_records_to_staging(
    connection: psycopg.Connection,
    records: list[dict[str, Any]],
) -> int:
    """Загружает список DICOM-записей в таблицу stg_dicom_metadata."""

    if not records:
        return 0

    columns_sql = ", ".join(STAGING_COLUMNS)
    placeholders_sql = ", ".join(f"%({column})s" for column in STAGING_COLUMNS)

    insert_sql = f"""
        INSERT INTO stg_dicom_metadata ({columns_sql})
        VALUES ({placeholders_sql})
        ON CONFLICT (sop_instance_uid) DO NOTHING
    """

    prepared_records = [prepare_record(record) for record in records]

    with connection.cursor() as cursor:
        cursor.executemany(insert_sql, prepared_records)

    connection.commit()
    return len(records)


def prepare_record(record: dict[str, Any]) -> dict[str, Any]:
    """Подготавливает запись перед вставкой в PostgreSQL."""

    prepared = {column: record.get(column) for column in STAGING_COLUMNS}
    prepared["raw_metadata"] = Jsonb(prepared.get("raw_metadata") or {})
    return prepared
