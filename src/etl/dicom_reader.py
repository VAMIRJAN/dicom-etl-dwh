"""Чтение DICOM-файлов и извлечение метаданных."""

from __future__ import annotations

from pathlib import Path
from typing import Any

import pydicom
from pydicom.dataset import Dataset
from pydicom.multival import MultiValue

from etl.anonymizer import hash_value, is_sensitive_keyword


SKIPPED_KEYWORDS = {"PixelData"}


def read_dicom_records(input_dir: str | Path) -> list[dict[str, Any]]:
    """Читает все DICOM-файлы из папки и возвращает список записей для staging."""

    input_path = Path(input_dir)
    records: list[dict[str, Any]] = []

    for file_path in sorted(input_path.rglob("*.dcm")):
        if not file_path.is_file():
            continue

        dataset = pydicom.dcmread(str(file_path), force=True, stop_before_pixels=True)
        records.append(extract_record(file_path, dataset))

    return records


def extract_record(file_path: Path, dataset: Dataset) -> dict[str, Any]:
    """Извлекает из одного DICOM-файла основные поля и безопасные raw metadata."""

    return {
        "source_file": str(file_path),
        "file_name": file_path.name,
        "file_size_bytes": file_path.stat().st_size,
        "file_hash": hash_file_path(file_path),
        "patient_id_hash": hash_value(get_value(dataset, "PatientID")),
        "patient_sex": get_text(dataset, "PatientSex"),
        "patient_age": get_text(dataset, "PatientAge"),
        "study_instance_uid": get_text(dataset, "StudyInstanceUID"),
        "study_date": format_dicom_date(get_value(dataset, "StudyDate")),
        "study_time": format_dicom_time(get_value(dataset, "StudyTime")),
        "study_description": get_text(dataset, "StudyDescription"),
        "accession_number_hash": hash_value(get_value(dataset, "AccessionNumber")),
        "series_instance_uid": get_text(dataset, "SeriesInstanceUID"),
        "series_number": get_int(dataset, "SeriesNumber"),
        "series_description": get_text(dataset, "SeriesDescription"),
        "protocol_name": get_text(dataset, "ProtocolName"),
        "sop_instance_uid": get_text(dataset, "SOPInstanceUID"),
        "instance_number": get_int(dataset, "InstanceNumber"),
        "image_type": get_joined_text(dataset, "ImageType"),
        "modality": get_text(dataset, "Modality"),
        "body_part_examined": get_text(dataset, "BodyPartExamined"),
        "manufacturer": get_text(dataset, "Manufacturer"),
        "manufacturer_model_name": get_text(dataset, "ManufacturerModelName"),
        "station_name": get_text(dataset, "StationName"),
        "software_versions": get_joined_text(dataset, "SoftwareVersions"),
        "device_serial_number_hash": hash_value(get_value(dataset, "DeviceSerialNumber")),
        "rows_count": get_int(dataset, "Rows"),
        "columns_count": get_int(dataset, "Columns"),
        "pixel_spacing": get_joined_text(dataset, "PixelSpacing"),
        "slice_thickness": get_float(dataset, "SliceThickness"),
        "spacing_between_slices": get_float(dataset, "SpacingBetweenSlices"),
        "image_orientation_patient": get_joined_text(dataset, "ImageOrientationPatient"),
        "image_position_patient": get_joined_text(dataset, "ImagePositionPatient"),
        "kvp": get_float(dataset, "KVP"),
        "exposure_time": get_float(dataset, "ExposureTime"),
        "xray_tube_current": get_float(dataset, "XRayTubeCurrent"),
        "exposure": get_float(dataset, "Exposure"),
        "convolution_kernel": get_text(dataset, "ConvolutionKernel"),
        "magnetic_field_strength": get_float(dataset, "MagneticFieldStrength"),
        "repetition_time": get_float(dataset, "RepetitionTime"),
        "echo_time": get_float(dataset, "EchoTime"),
        "inversion_time": get_float(dataset, "InversionTime"),
        "flip_angle": get_float(dataset, "FlipAngle"),
        "raw_metadata": extract_safe_raw_metadata(dataset),
    }


def extract_safe_raw_metadata(dataset: Dataset) -> dict[str, Any]:
    """Собирает дополнительные DICOM-теги без чувствительных и бинарных данных."""

    raw_metadata: dict[str, Any] = {}

    for element in dataset:
        keyword = element.keyword

        if not keyword or keyword in SKIPPED_KEYWORDS or is_sensitive_keyword(keyword):
            continue

        if element.is_private:
            continue

        if element.VR in {"OB", "OD", "OF", "OL", "OW", "UN"}:
            continue

        raw_metadata[keyword] = normalize_value(element.value)

    return raw_metadata


def get_value(dataset: Dataset, keyword: str) -> Any:
    """Возвращает значение DICOM-тега по keyword."""

    return getattr(dataset, keyword, None)


def get_text(dataset: Dataset, keyword: str) -> str | None:
    """Возвращает DICOM-значение как строку."""

    value = get_value(dataset, keyword)
    if value in (None, ""):
        return None
    return str(value)


def get_joined_text(dataset: Dataset, keyword: str) -> str | None:
    """Возвращает одиночное или множественное DICOM-значение как строку."""

    value = get_value(dataset, keyword)
    if value in (None, ""):
        return None
    if isinstance(value, (list, tuple, MultiValue)):
        return ",".join(str(item) for item in value)
    return str(value)


def get_int(dataset: Dataset, keyword: str) -> int | None:
    """Безопасно преобразует DICOM-значение в int."""

    value = get_value(dataset, keyword)
    if value in (None, ""):
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def get_float(dataset: Dataset, keyword: str) -> float | None:
    """Безопасно преобразует DICOM-значение в float."""

    value = get_value(dataset, keyword)
    if value in (None, ""):
        return None
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def format_dicom_date(value: Any) -> str | None:
    """Преобразует дату DICOM из YYYYMMDD в YYYY-MM-DD."""

    if value in (None, ""):
        return None

    text = str(value)
    if len(text) == 8 and text.isdigit():
        return f"{text[:4]}-{text[4:6]}-{text[6:8]}"
    return text


def format_dicom_time(value: Any) -> str | None:
    """Преобразует время DICOM в формат HH:MM:SS."""

    if value in (None, ""):
        return None

    text = str(value).split(".")[0]
    if len(text) >= 6 and text[:6].isdigit():
        return f"{text[:2]}:{text[2:4]}:{text[4:6]}"
    return None


def normalize_value(value: Any) -> Any:
    """Преобразует DICOM-значения в JSON-совместимый вид."""

    if isinstance(value, (str, int, float, bool)) or value is None:
        return value
    if isinstance(value, (list, tuple, MultiValue)):
        return [normalize_value(item) for item in value]
    return str(value)


def hash_file_path(file_path: Path) -> str:
    """Создает стабильный хеш пути файла для технической идентификации."""

    return hash_value(str(file_path.resolve())) or ""
