-- Staging-таблица для первичного извлечения DICOM-метаданных.
-- На этом слое хранятся извлеченные и анонимизированные данные перед загрузкой в DWH-модель.
CREATE TABLE IF NOT EXISTS stg_dicom_metadata (
    id BIGSERIAL PRIMARY KEY,

    -- Информация об исходном DICOM-файле.
    source_file TEXT NOT NULL,
    file_name TEXT,
    file_size_bytes BIGINT,
    file_hash TEXT,
    loaded_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- Данные пациента. Прямые идентификаторы не хранятся, только хешированные значения.
    patient_id_hash TEXT,
    patient_sex TEXT,
    patient_age TEXT,

    -- DICOM-атрибуты уровня исследования.
    study_instance_uid TEXT,
    study_date DATE,
    study_time TIME,
    study_description TEXT,
    accession_number_hash TEXT,

    -- DICOM-атрибуты уровня серии.
    series_instance_uid TEXT,
    series_number INTEGER,
    series_description TEXT,
    protocol_name TEXT,

    -- DICOM-атрибуты уровня экземпляра изображения.
    sop_instance_uid TEXT,
    instance_number INTEGER,
    image_type TEXT,

    -- Модальность исследования и исследуемая область тела.
    modality TEXT,
    body_part_examined TEXT,

    -- Атрибуты оборудования. Серийный номер устройства хранится только в виде хеша.
    manufacturer TEXT,
    manufacturer_model_name TEXT,
    station_name TEXT,
    software_versions TEXT,
    device_serial_number_hash TEXT,

    -- Общие геометрические параметры изображения.
    rows_count INTEGER,
    columns_count INTEGER,
    pixel_spacing TEXT,
    slice_thickness DOUBLE PRECISION,
    spacing_between_slices DOUBLE PRECISION,
    image_orientation_patient TEXT,
    image_position_patient TEXT,

    -- Параметры получения изображения для CT, рентгена, ангиографии и маммографии.
    kvp DOUBLE PRECISION,
    exposure_time DOUBLE PRECISION,
    xray_tube_current DOUBLE PRECISION,
    exposure DOUBLE PRECISION,
    convolution_kernel TEXT,

    -- Параметры получения изображения для MR.
    magnetic_field_strength DOUBLE PRECISION,
    repetition_time DOUBLE PRECISION,
    echo_time DOUBLE PRECISION,
    inversion_time DOUBLE PRECISION,
    flip_angle DOUBLE PRECISION,

    -- Гибкое хранилище дополнительных безопасных DICOM-тегов, которые пока не вынесены в отдельные колонки.
    raw_metadata JSONB,

    -- Ограничение защищает от повторной загрузки одного и того же DICOM-экземпляра.
    CONSTRAINT uq_stg_dicom_metadata_sop_instance_uid UNIQUE (sop_instance_uid)
);

-- Индексы ускоряют фильтрацию, соединение таблиц и последующую аналитику в Metabase.
CREATE INDEX IF NOT EXISTS idx_stg_dicom_metadata_modality
    ON stg_dicom_metadata (modality);

CREATE INDEX IF NOT EXISTS idx_stg_dicom_metadata_study_instance_uid
    ON stg_dicom_metadata (study_instance_uid);

CREATE INDEX IF NOT EXISTS idx_stg_dicom_metadata_series_instance_uid
    ON stg_dicom_metadata (series_instance_uid);

CREATE INDEX IF NOT EXISTS idx_stg_dicom_metadata_patient_id_hash
    ON stg_dicom_metadata (patient_id_hash);

CREATE INDEX IF NOT EXISTS idx_stg_dicom_metadata_study_date
    ON stg_dicom_metadata (study_date);
