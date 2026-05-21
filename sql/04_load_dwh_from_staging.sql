-- Загрузка календарного измерения из staging-слоя.
INSERT INTO dim_date (
    date_key,
    full_date,
    year_number,
    quarter_number,
    month_number,
    day_number,
    day_of_week_number
)
SELECT DISTINCT
    TO_CHAR(study_date, 'YYYYMMDD')::INTEGER AS date_key,
    study_date AS full_date,
    EXTRACT(YEAR FROM study_date)::INTEGER AS year_number,
    EXTRACT(QUARTER FROM study_date)::INTEGER AS quarter_number,
    EXTRACT(MONTH FROM study_date)::INTEGER AS month_number,
    EXTRACT(DAY FROM study_date)::INTEGER AS day_number,
    EXTRACT(ISODOW FROM study_date)::INTEGER AS day_of_week_number
FROM stg_dicom_metadata
WHERE study_date IS NOT NULL
ON CONFLICT (date_key) DO NOTHING;

-- Загрузка измерения пациента. Пациент хранится только по хешированному идентификатору.
INSERT INTO dim_patient (
    patient_id_hash,
    patient_sex,
    patient_age,
    patient_age_group
)
SELECT DISTINCT
    patient_id_hash,
    patient_sex,
    patient_age,
    CASE
        WHEN patient_age ~ '^[0-9]{3}Y$' AND LEFT(patient_age, 3)::INTEGER < 18 THEN '0-17'
        WHEN patient_age ~ '^[0-9]{3}Y$' AND LEFT(patient_age, 3)::INTEGER BETWEEN 18 AND 44 THEN '18-44'
        WHEN patient_age ~ '^[0-9]{3}Y$' AND LEFT(patient_age, 3)::INTEGER BETWEEN 45 AND 64 THEN '45-64'
        WHEN patient_age ~ '^[0-9]{3}Y$' AND LEFT(patient_age, 3)::INTEGER >= 65 THEN '65+'
        ELSE 'Неизвестно'
    END AS patient_age_group
FROM stg_dicom_metadata
WHERE patient_id_hash IS NOT NULL
ON CONFLICT (patient_id_hash) DO NOTHING;

-- Добавление модальностей, которых не было в исходном справочнике.
INSERT INTO dim_modality (
    modality_code,
    modality_name
)
SELECT DISTINCT
    modality,
    modality
FROM stg_dicom_metadata
WHERE modality IS NOT NULL
ON CONFLICT (modality_code) DO NOTHING;

-- Загрузка измерения исследуемой области тела.
INSERT INTO dim_body_part (
    body_part_examined
)
SELECT DISTINCT
    body_part_examined
FROM stg_dicom_metadata
WHERE body_part_examined IS NOT NULL
ON CONFLICT (body_part_examined) DO NOTHING;

-- Загрузка измерения оборудования.
INSERT INTO dim_equipment (
    manufacturer,
    manufacturer_model_name,
    station_name,
    software_versions,
    device_serial_number_hash
)
SELECT DISTINCT
    manufacturer,
    manufacturer_model_name,
    station_name,
    software_versions,
    device_serial_number_hash
FROM stg_dicom_metadata
ON CONFLICT (
    manufacturer,
    manufacturer_model_name,
    station_name,
    software_versions,
    device_serial_number_hash
) DO NOTHING;

-- Загрузка измерения файла.
INSERT INTO dim_file (
    source_file,
    file_name,
    file_size_bytes,
    file_hash
)
SELECT DISTINCT
    source_file,
    file_name,
    file_size_bytes,
    file_hash
FROM stg_dicom_metadata
WHERE source_file IS NOT NULL
ON CONFLICT (source_file) DO NOTHING;

-- Загрузка измерения исследования.
INSERT INTO dim_study (
    study_instance_uid,
    study_date_key,
    study_time,
    study_description,
    accession_number_hash
)
SELECT DISTINCT
    stg.study_instance_uid,
    date_dim.date_key,
    stg.study_time,
    stg.study_description,
    stg.accession_number_hash
FROM stg_dicom_metadata stg
LEFT JOIN dim_date date_dim
    ON date_dim.full_date = stg.study_date
WHERE stg.study_instance_uid IS NOT NULL
ON CONFLICT (study_instance_uid) DO NOTHING;

-- Загрузка измерения серии.
INSERT INTO dim_series (
    series_instance_uid,
    study_key,
    series_number,
    series_description,
    protocol_name
)
SELECT DISTINCT
    stg.series_instance_uid,
    study_dim.study_key,
    stg.series_number,
    stg.series_description,
    stg.protocol_name
FROM stg_dicom_metadata stg
LEFT JOIN dim_study study_dim
    ON study_dim.study_instance_uid = stg.study_instance_uid
WHERE stg.series_instance_uid IS NOT NULL
ON CONFLICT (series_instance_uid) DO NOTHING;

-- Загрузка центральной таблицы фактов DICOM-экземпляров.
INSERT INTO fact_dicom_instance (
    sop_instance_uid,
    patient_key,
    study_key,
    series_key,
    modality_key,
    body_part_key,
    equipment_key,
    file_key,
    instance_number,
    image_type,
    rows_count,
    columns_count,
    pixel_spacing
)
SELECT
    stg.sop_instance_uid,
    patient_dim.patient_key,
    study_dim.study_key,
    series_dim.series_key,
    modality_dim.modality_key,
    body_part_dim.body_part_key,
    equipment_dim.equipment_key,
    file_dim.file_key,
    stg.instance_number,
    stg.image_type,
    stg.rows_count,
    stg.columns_count,
    stg.pixel_spacing
FROM stg_dicom_metadata stg
LEFT JOIN dim_patient patient_dim
    ON patient_dim.patient_id_hash = stg.patient_id_hash
LEFT JOIN dim_study study_dim
    ON study_dim.study_instance_uid = stg.study_instance_uid
LEFT JOIN dim_series series_dim
    ON series_dim.series_instance_uid = stg.series_instance_uid
LEFT JOIN dim_modality modality_dim
    ON modality_dim.modality_code = stg.modality
LEFT JOIN dim_body_part body_part_dim
    ON body_part_dim.body_part_examined = stg.body_part_examined
LEFT JOIN dim_equipment equipment_dim
    ON equipment_dim.manufacturer IS NOT DISTINCT FROM stg.manufacturer
    AND equipment_dim.manufacturer_model_name IS NOT DISTINCT FROM stg.manufacturer_model_name
    AND equipment_dim.station_name IS NOT DISTINCT FROM stg.station_name
    AND equipment_dim.software_versions IS NOT DISTINCT FROM stg.software_versions
    AND equipment_dim.device_serial_number_hash IS NOT DISTINCT FROM stg.device_serial_number_hash
LEFT JOIN dim_file file_dim
    ON file_dim.source_file = stg.source_file
WHERE stg.sop_instance_uid IS NOT NULL
ON CONFLICT (sop_instance_uid) DO NOTHING;

-- Загрузка CT-ветки.
INSERT INTO fact_ct_acquisition (
    instance_key,
    slice_thickness,
    spacing_between_slices,
    kvp,
    exposure_time,
    xray_tube_current,
    exposure,
    convolution_kernel,
    image_orientation_patient,
    image_position_patient,
    raw_branch_metadata
)
SELECT
    fact.instance_key,
    stg.slice_thickness,
    stg.spacing_between_slices,
    stg.kvp,
    stg.exposure_time,
    stg.xray_tube_current,
    stg.exposure,
    stg.convolution_kernel,
    stg.image_orientation_patient,
    stg.image_position_patient,
    stg.raw_metadata
FROM stg_dicom_metadata stg
JOIN fact_dicom_instance fact
    ON fact.sop_instance_uid = stg.sop_instance_uid
WHERE stg.modality = 'CT'
ON CONFLICT (instance_key) DO NOTHING;

-- Загрузка MR-ветки.
INSERT INTO fact_mr_acquisition (
    instance_key,
    slice_thickness,
    spacing_between_slices,
    magnetic_field_strength,
    repetition_time,
    echo_time,
    inversion_time,
    flip_angle,
    image_orientation_patient,
    image_position_patient,
    raw_branch_metadata
)
SELECT
    fact.instance_key,
    stg.slice_thickness,
    stg.spacing_between_slices,
    stg.magnetic_field_strength,
    stg.repetition_time,
    stg.echo_time,
    stg.inversion_time,
    stg.flip_angle,
    stg.image_orientation_patient,
    stg.image_position_patient,
    stg.raw_metadata
FROM stg_dicom_metadata stg
JOIN fact_dicom_instance fact
    ON fact.sop_instance_uid = stg.sop_instance_uid
WHERE stg.modality = 'MR'
ON CONFLICT (instance_key) DO NOTHING;

-- Загрузка US-ветки.
INSERT INTO fact_us_acquisition (
    instance_key,
    transducer_frequency,
    transducer_type,
    doppler_correction_angle,
    ultrasound_color_data_present,
    raw_branch_metadata
)
SELECT
    fact.instance_key,
    stg.raw_metadata ->> 'TransducerFrequency',
    stg.raw_metadata ->> 'TransducerType',
    NULLIF(stg.raw_metadata ->> 'DopplerCorrectionAngle', '')::DOUBLE PRECISION,
    stg.raw_metadata ->> 'UltrasoundColorDataPresent',
    stg.raw_metadata
FROM stg_dicom_metadata stg
JOIN fact_dicom_instance fact
    ON fact.sop_instance_uid = stg.sop_instance_uid
WHERE stg.modality = 'US'
ON CONFLICT (instance_key) DO NOTHING;

-- Загрузка рентгенологической ветки DX/CR.
INSERT INTO fact_xray_acquisition (
    instance_key,
    kvp,
    exposure_time,
    xray_tube_current,
    exposure,
    detector_type,
    imager_pixel_spacing,
    raw_branch_metadata
)
SELECT
    fact.instance_key,
    stg.kvp,
    stg.exposure_time,
    stg.xray_tube_current,
    stg.exposure,
    stg.raw_metadata ->> 'DetectorType',
    stg.raw_metadata ->> 'ImagerPixelSpacing',
    stg.raw_metadata
FROM stg_dicom_metadata stg
JOIN fact_dicom_instance fact
    ON fact.sop_instance_uid = stg.sop_instance_uid
WHERE stg.modality IN ('DX', 'CR')
ON CONFLICT (instance_key) DO NOTHING;

-- Загрузка ветки маммографии.
INSERT INTO fact_mammography_acquisition (
    instance_key,
    kvp,
    exposure_time,
    xray_tube_current,
    exposure,
    compression_force,
    breast_implant_present,
    view_position,
    raw_branch_metadata
)
SELECT
    fact.instance_key,
    stg.kvp,
    stg.exposure_time,
    stg.xray_tube_current,
    stg.exposure,
    NULLIF(stg.raw_metadata ->> 'CompressionForce', '')::DOUBLE PRECISION,
    stg.raw_metadata ->> 'BreastImplantPresent',
    stg.raw_metadata ->> 'ViewPosition',
    stg.raw_metadata
FROM stg_dicom_metadata stg
JOIN fact_dicom_instance fact
    ON fact.sop_instance_uid = stg.sop_instance_uid
WHERE stg.modality = 'MG'
ON CONFLICT (instance_key) DO NOTHING;

-- Загрузка ветки ангиографии и флюороскопии.
INSERT INTO fact_angiography_acquisition (
    instance_key,
    kvp,
    exposure_time,
    xray_tube_current,
    exposure,
    frame_time,
    number_of_frames,
    positioner_primary_angle,
    positioner_secondary_angle,
    raw_branch_metadata
)
SELECT
    fact.instance_key,
    stg.kvp,
    stg.exposure_time,
    stg.xray_tube_current,
    stg.exposure,
    NULLIF(stg.raw_metadata ->> 'FrameTime', '')::DOUBLE PRECISION,
    NULLIF(stg.raw_metadata ->> 'NumberOfFrames', '')::INTEGER,
    NULLIF(stg.raw_metadata ->> 'PositionerPrimaryAngle', '')::DOUBLE PRECISION,
    NULLIF(stg.raw_metadata ->> 'PositionerSecondaryAngle', '')::DOUBLE PRECISION,
    stg.raw_metadata
FROM stg_dicom_metadata stg
JOIN fact_dicom_instance fact
    ON fact.sop_instance_uid = stg.sop_instance_uid
WHERE stg.modality IN ('XA', 'RF')
ON CONFLICT (instance_key) DO NOTHING;

-- Загрузка ветки ядерной медицины и ПЭТ.
INSERT INTO fact_nm_pt_acquisition (
    instance_key,
    radiopharmaceutical,
    radionuclide_total_dose,
    radionuclide_half_life,
    corrected_image,
    units,
    number_of_slices,
    number_of_time_slices,
    raw_branch_metadata
)
SELECT
    fact.instance_key,
    stg.raw_metadata ->> 'Radiopharmaceutical',
    NULLIF(stg.raw_metadata ->> 'RadionuclideTotalDose', '')::DOUBLE PRECISION,
    NULLIF(stg.raw_metadata ->> 'RadionuclideHalfLife', '')::DOUBLE PRECISION,
    stg.raw_metadata ->> 'CorrectedImage',
    stg.raw_metadata ->> 'Units',
    NULLIF(stg.raw_metadata ->> 'NumberOfSlices', '')::INTEGER,
    NULLIF(stg.raw_metadata ->> 'NumberOfTimeSlices', '')::INTEGER,
    stg.raw_metadata
FROM stg_dicom_metadata stg
JOIN fact_dicom_instance fact
    ON fact.sop_instance_uid = stg.sop_instance_uid
WHERE stg.modality IN ('NM', 'PT')
ON CONFLICT (instance_key) DO NOTHING;

