"""Анонимизация чувствительных DICOM-атрибутов."""

from __future__ import annotations

import hashlib


SENSITIVE_DICOM_KEYWORDS = {
    "PatientName",
    "PatientID",
    "PatientBirthDate",
    "PatientAddress",
    "PatientTelephoneNumbers",
    "OtherPatientIDs",
    "OtherPatientNames",
    "ReferringPhysicianName",
    "AccessionNumber",
    "InstitutionAddress",
    "DeviceSerialNumber",
}


def hash_value(value: object | None) -> str | None:
    """Возвращает короткий SHA-256 хеш значения или None, если значения нет."""

    if value in (None, ""):
        return None

    return hashlib.sha256(str(value).encode("utf-8")).hexdigest()[:16]


def is_sensitive_keyword(keyword: str) -> bool:
    """Проверяет, относится ли DICOM keyword к чувствительным данным."""

    return keyword in SENSITIVE_DICOM_KEYWORDS
