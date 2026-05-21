# DICOM ETL DWH

Проектирование и реализация ETL-процессов обработки DICOM-данных радиологических медицинских систем.

## Цель проекта

Разработать ETL-систему для извлечения, анонимизации, загрузки и аналитической обработки метаданных DICOM-файлов.

## Технологии

- Python
- PostgreSQL
- Docker Compose
- Metabase
- pydicom
- SQL
- DICOM

## Архитектура

```text
DICOM files -> Python ETL -> PostgreSQL staging -> DWH по Kimball -> Metabase
```
## Запуск программы без DWH
```text
PYTHONPATH=src .venv/bin/python -m etl.main --skip-dwh
```
