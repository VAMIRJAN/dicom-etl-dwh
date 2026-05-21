-- Измерение даты для календарной аналитики.
CREATE TABLE IF NOT EXISTS dim_date (
    date_key INTEGER PRIMARY KEY,
    full_date DATE NOT NULL UNIQUE,
    year_number INTEGER NOT NULL,
    quarter_number INTEGER NOT NULL,
    month_number INTEGER NOT NULL,
    day_number INTEGER NOT NULL,
    day_of_week_number INTEGER NOT NULL
);

-- Измерение пациента. Хранятся только анонимизированные идентификаторы.
CREATE TABLE IF NOT EXISTS dim_patient (
    patient_key BIGSERIAL PRIMARY KEY,
    patient_id_hash TEXT UNIQUE,
    patient_sex TEXT,
    patient_age TEXT,
    patient_age_group TEXT
);

-- Измерение модальности DICOM, например CT, MR, US, DX, CR, MG, XA, NM, PT.
CREATE TABLE IF NOT EXISTS dim_modality (
    modality_key BIGSERIAL PRIMARY KEY,
    modality_code TEXT NOT NULL UNIQUE,
    modality_name TEXT
);

-- Измерение исследуемой области тела, например CHEST, HEAD, ABDOMEN.
CREATE TABLE IF NOT EXISTS dim_body_part (
    body_part_key BIGSERIAL PRIMARY KEY,
    body_part_examined TEXT NOT NULL UNIQUE
);

-- Измерение оборудования: производитель, модель, станция и версия ПО.
CREATE TABLE IF NOT EXISTS dim_equipment (
    equipment_key BIGSERIAL PRIMARY KEY,
    manufacturer TEXT,
    manufacturer_model_name TEXT,
    station_name TEXT,
    software_versions TEXT,
    device_serial_number_hash TEXT,
    UNIQUE NULLS NOT DISTINCT (
        manufacturer,
        manufacturer_model_name,
        station_name,
        software_versions,
        device_serial_number_hash
    )
);

-- Измерение файла с технической информацией об исходном DICOM-файле.
CREATE TABLE IF NOT EXISTS dim_file (
    file_key BIGSERIAL PRIMARY KEY,
    source_file TEXT NOT NULL UNIQUE,
    file_name TEXT,
    file_size_bytes BIGINT,
    file_hash TEXT
);

-- Измерение исследования. Одно исследование объединяет одну или несколько серий.
CREATE TABLE IF NOT EXISTS dim_study (
    study_key BIGSERIAL PRIMARY KEY,
    study_instance_uid TEXT NOT NULL UNIQUE,
    study_date_key INTEGER REFERENCES dim_date (date_key),
    study_time TIME,
    study_description TEXT,
    accession_number_hash TEXT
);

-- Измерение серии. Серия объединяет связанные DICOM-экземпляры внутри исследования.
CREATE TABLE IF NOT EXISTS dim_series (
    series_key BIGSERIAL PRIMARY KEY,
    series_instance_uid TEXT NOT NULL UNIQUE,
    study_key BIGINT REFERENCES dim_study (study_key),
    series_number INTEGER,
    series_description TEXT,
    protocol_name TEXT
);

-- Центральная таблица фактов. Одна строка соответствует одному DICOM-экземпляру, обычно одному файлу.
CREATE TABLE IF NOT EXISTS fact_dicom_instance (
    instance_key BIGSERIAL PRIMARY KEY,
    sop_instance_uid TEXT NOT NULL UNIQUE,

    patient_key BIGINT REFERENCES dim_patient (patient_key),
    study_key BIGINT REFERENCES dim_study (study_key),
    series_key BIGINT REFERENCES dim_series (series_key),
    modality_key BIGINT REFERENCES dim_modality (modality_key),
    body_part_key BIGINT REFERENCES dim_body_part (body_part_key),
    equipment_key BIGINT REFERENCES dim_equipment (equipment_key),
    file_key BIGINT REFERENCES dim_file (file_key),

    instance_number INTEGER,
    image_type TEXT,
    rows_count INTEGER,
    columns_count INTEGER,
    pixel_spacing TEXT,

    instance_count INTEGER NOT NULL DEFAULT 1,
    loaded_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Ветка параметров получения изображения для CT.
CREATE TABLE IF NOT EXISTS fact_ct_acquisition (
    instance_key BIGINT PRIMARY KEY REFERENCES fact_dicom_instance (instance_key) ON DELETE CASCADE,
    slice_thickness DOUBLE PRECISION,
    spacing_between_slices DOUBLE PRECISION,
    kvp DOUBLE PRECISION,
    exposure_time DOUBLE PRECISION,
    xray_tube_current DOUBLE PRECISION,
    exposure DOUBLE PRECISION,
    convolution_kernel TEXT,
    image_orientation_patient TEXT,
    image_position_patient TEXT,
    raw_branch_metadata JSONB
);

-- Ветка параметров получения изображения для MR.
CREATE TABLE IF NOT EXISTS fact_mr_acquisition (
    instance_key BIGINT PRIMARY KEY REFERENCES fact_dicom_instance (instance_key) ON DELETE CASCADE,
    slice_thickness DOUBLE PRECISION,
    spacing_between_slices DOUBLE PRECISION,
    magnetic_field_strength DOUBLE PRECISION,
    repetition_time DOUBLE PRECISION,
    echo_time DOUBLE PRECISION,
    inversion_time DOUBLE PRECISION,
    flip_angle DOUBLE PRECISION,
    image_orientation_patient TEXT,
    image_position_patient TEXT,
    raw_branch_metadata JSONB
);

-- Ветка параметров получения изображения для ультразвуковых исследований.
CREATE TABLE IF NOT EXISTS fact_us_acquisition (
    instance_key BIGINT PRIMARY KEY REFERENCES fact_dicom_instance (instance_key) ON DELETE CASCADE,
    transducer_frequency TEXT,
    transducer_type TEXT,
    doppler_correction_angle DOUBLE PRECISION,
    ultrasound_color_data_present TEXT,
    raw_branch_metadata JSONB
);

-- Ветка рентгенологических исследований для модальностей DX и CR.
CREATE TABLE IF NOT EXISTS fact_xray_acquisition (
    instance_key BIGINT PRIMARY KEY REFERENCES fact_dicom_instance (instance_key) ON DELETE CASCADE,
    kvp DOUBLE PRECISION,
    exposure_time DOUBLE PRECISION,
    xray_tube_current DOUBLE PRECISION,
    exposure DOUBLE PRECISION,
    detector_type TEXT,
    imager_pixel_spacing TEXT,
    raw_branch_metadata JSONB
);

-- Ветка маммографии для модальности MG.
CREATE TABLE IF NOT EXISTS fact_mammography_acquisition (
    instance_key BIGINT PRIMARY KEY REFERENCES fact_dicom_instance (instance_key) ON DELETE CASCADE,
    kvp DOUBLE PRECISION,
    exposure_time DOUBLE PRECISION,
    xray_tube_current DOUBLE PRECISION,
    exposure DOUBLE PRECISION,
    compression_force DOUBLE PRECISION,
    breast_implant_present TEXT,
    view_position TEXT,
    raw_branch_metadata JSONB
);

-- Ветка ангиографии и флюороскопии для модальностей XA и RF.
CREATE TABLE IF NOT EXISTS fact_angiography_acquisition (
    instance_key BIGINT PRIMARY KEY REFERENCES fact_dicom_instance (instance_key) ON DELETE CASCADE,
    kvp DOUBLE PRECISION,
    exposure_time DOUBLE PRECISION,
    xray_tube_current DOUBLE PRECISION,
    exposure DOUBLE PRECISION,
    frame_time DOUBLE PRECISION,
    number_of_frames INTEGER,
    positioner_primary_angle DOUBLE PRECISION,
    positioner_secondary_angle DOUBLE PRECISION,
    raw_branch_metadata JSONB
);

-- Ветка ядерной медицины и ПЭТ для модальностей NM и PT.
CREATE TABLE IF NOT EXISTS fact_nm_pt_acquisition (
    instance_key BIGINT PRIMARY KEY REFERENCES fact_dicom_instance (instance_key) ON DELETE CASCADE,
    radiopharmaceutical TEXT,
    radionuclide_total_dose DOUBLE PRECISION,
    radionuclide_half_life DOUBLE PRECISION,
    corrected_image TEXT,
    units TEXT,
    number_of_slices INTEGER,
    number_of_time_slices INTEGER,
    raw_branch_metadata JSONB
);

-- Индексы для частых аналитических соединений таблиц и фильтров.
CREATE INDEX IF NOT EXISTS idx_fact_dicom_instance_patient_key
    ON fact_dicom_instance (patient_key);

CREATE INDEX IF NOT EXISTS idx_fact_dicom_instance_study_key
    ON fact_dicom_instance (study_key);

CREATE INDEX IF NOT EXISTS idx_fact_dicom_instance_series_key
    ON fact_dicom_instance (series_key);

CREATE INDEX IF NOT EXISTS idx_fact_dicom_instance_modality_key
    ON fact_dicom_instance (modality_key);

CREATE INDEX IF NOT EXISTS idx_dim_study_date_key
    ON dim_study (study_date_key);
