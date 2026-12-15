# Databricks notebook source
# MAGIC %md # CCU099_01-D04c-prepare_nicor_nhfa
# MAGIC
# MAGIC **Project** CCU099_01
# MAGIC
# MAGIC **Description** This notebook prepares a cleaned dataset for the combined National Heart Failure Audit (v5 & v6).
# MAGIC
# MAGIC **Authors** Jadene Lewis (Health Data Science Team, BHF Data Science Centre)
# MAGIC
# MAGIC
# MAGIC
# MAGIC **Acknowledgements** Based on CCU045_02 (Robert Fletcher)
# MAGIC
# MAGIC **Data Input**
# MAGIC - **`nicor_nhfa`**, **`nicor_nhfa_v5`**
# MAGIC
# MAGIC **Data Output**
# MAGIC - **`CCU099_01_nhfa_clean`** :  Joined NHFA datasets 

# COMMAND ----------

# MAGIC %md # 0. Setup

# COMMAND ----------

spark.sql('CLEAR CACHE')
spark.conf.set('spark.sql.legacy.allowCreatingManagedTableUsingNonemptyLocation', 'true')

# COMMAND ----------

# DBTITLE 1,Libraries
import pyspark.sql.functions as f
import pyspark.sql.types as t
from pyspark.sql import Window

from functools import reduce

# import databricks.koalas as ks
#import pandas as pd
import pyspark.pandas as ps
import numpy as np

import re
import io
import datetime

import matplotlib
import matplotlib.pyplot as plt
from matplotlib import dates as mdates
import seaborn as sns

print("Matplotlib version: ", matplotlib.__version__)
print("Seaborn version: ", sns.__version__)
_datetimenow = datetime.datetime.now() # .strftime("%Y%m%d")
print(f"_datetimenow:  {_datetimenow}")

# COMMAND ----------

# DBTITLE 1,Common functions
# MAGIC %run "<FILE PATH>/common/functions"

# COMMAND ----------

# DBTITLE 1,Curated functions
# MAGIC  %run "<FILE PATH>/CCU099/CCU099_01/NHFA_utils"

# COMMAND ----------

# %run "<FILE PATH>/nicor/src/define_hf_subtypes"

# COMMAND ----------

# MAGIC %md # 1. Parameters

# COMMAND ----------

# MAGIC %run "./CCU099_01_parameters"

# COMMAND ----------

# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

from pyspark.sql import functions as f, DataFrame
from pyspark.sql.window import Window
from functions import load_table, save_table, read_csv_file
from functools import reduce

# COMMAND ----------

# MAGIC %run "./CCU099_01_D01b-custom_functions"

# COMMAND ----------

# MAGIC %md # 2. Data

# COMMAND ----------

nhfa_v4_raw = load_table('hf4')
nhfa_v5_raw = load_table('hf5')

# COMMAND ----------

# MAGIC %md
# MAGIC # 3. Prepare

# COMMAND ----------

# Select and rename columns
# v4
nhfa_v4 = (
  nhfa_v4_raw
  .withColumn("version", f.lit("v4.2.1"))
)

# v5
nhfa_v5 = (
  nhfa_v5_raw
  .withColumn("version", f.lit("v5.0"))
)

display(nhfa_v4)
display(nhfa_v5)

# COMMAND ----------

# DBTITLE 1,Select columns
# v4
nhfa_v4 = (
  select_nhfa_columns(nhfa_v4_raw, version='4.2.1')
  .withColumn("version", f.lit("v4.4.1"))
)

# v5
nhfa_v5 = (
  select_nhfa_columns(nhfa_v5_raw, version='5.0')
  .withColumn("version", f.lit("v5.0"))
)

display(nhfa_v4.limit(50))
display(nhfa_v5.limit(50))

# COMMAND ----------

# DBTITLE 1,Add missing columns to v4
# Add missing columns to v4
for column in [column for column in nhfa_v5.columns if column not in nhfa_v4.columns]:
    nhfa_v4 = nhfa_v4.withColumn(column, f.lit(None))

display(nhfa_v4.limit(50))

#Cast v5 columns as string
nhfa_v5 = (
    nhfa_v5
    .withColumn('height_cm', f.col('height_cm').cast('string'))
    .withColumn('weight_kg_admission', f.col('weight_kg_admission').cast('string'))
    .withColumn('weight_kg_discharge', f.col('weight_kg_discharge').cast('string'))
    .withColumn('heart_rate_admission', f.col('heart_rate_admission').cast('string'))
    .withColumn('heart_rate_discharge', f.col('heart_rate_discharge').cast('string'))
    .withColumn('sbp_admission', f.col('sbp_admission').cast('string'))
    .withColumn('sbp_discharge', f.col('sbp_discharge').cast('string'))
    .withColumn('creat_admission', f.col('creat_admission').cast('string'))
    .withColumn('creat_discharge', f.col('creat_discharge').cast('string'))
    .withColumn('bnp', f.col('bnp').cast('string'))
    .withColumn('nt_pro_bnp', f.col('nt_pro_bnp').cast('string'))

)



# COMMAND ----------

# DBTITLE 1,Combine
# Combine data
nhfa = nhfa_v4.unionByName(nhfa_v5)
display(nhfa.limit(50))

# COMMAND ----------

# DBTITLE 1,Remove rows with missing IDs and admission date
# Remove rows with missing `subject_id`
nhfa2 = nhfa.na.drop(subset = ['subject_id'])

# Remove rows with missing admission dates
nhfa3 = nhfa2.na.drop(subset = ['admission_date'])

# Identify rows with missing `subject_id` to characterise these patients
missing_id = nhfa.filter(nhfa.subject_id.isNull())

# COMMAND ----------

# Check
tmpt1 = count_var(nhfa, 'subject_id')
tmpt2 = count_var(nhfa2, 'subject_id')
tmpt3 = count_var(nhfa3, 'admission_date')

display(missing_id)

# COMMAND ----------

# Assign a unique identifier to each admission in the NHFA (NB: Think about duplicates in v4 and v5 - how to handle these )
window_spec = Window.partitionBy("subject_id").orderBy("admission_date")
nhfa_id = (
    nhfa3
    .select('subject_id', 'admission_date')
    .distinct()
    .withColumn('nicor_id', f.row_number().over(window_spec))
    .withColumn(
        'nicor_id', 
        f.when(f.col('nicor_id').rlike('^[0-9]$'), f.concat(f.lit('00'), f.col('nicor_id')))
        .when(f.col('nicor_id').rlike('^[0-9]{2}$'), f.concat(f.lit('0'), f.col('nicor_id')))
        .otherwise(f.col('nicor_id'))
    )
    .withColumn('nicor_id', f.concat(f.lit('NHFA'), f.col('nicor_id'), f.lit('_'), f.col('subject_id')))
)

# COMMAND ----------

# Recode columns
nhfa4 = ( 
    nhfa3
    .join(nhfa_id, ['subject_id', 'admission_date'], how='left')
    .withColumn(
        'hf_diag_nicor',
        f.when(f.col('hf_diag_nicor').contains('Yes'), f.regexp_replace(f.col('hf_diag_nicor'), '^.*$', 'yes'))
        .when(f.col('hf_diag_nicor').contains('No'), f.regexp_replace(f.col('hf_diag_nicor'), '^.*$', 'no'))
        .otherwise(None)
    )
    .withColumn(
        'hf_diag_nicor_order',
        f.when(f.col('hf_diag_nicor_order').contains('New'), f.regexp_replace(f.col('hf_diag_nicor_order'), '^.*$', 'new diag'))
        .when(f.col('hf_diag_nicor_order').contains('Known'), f.regexp_replace(f.col('hf_diag_nicor_order'), '^.*$', 'known prev diag'))
        .otherwise(None)
    )
    .withColumn(
        'hf_admission_emergency',
        f.when(f.col('hf_admission_emergency').contains('Yes'), f.regexp_replace(f.col('hf_admission_emergency'), '^.*$', 'yes'))
        .when(f.col('hf_admission_emergency').contains('No'), f.regexp_replace(f.col('hf_admission_emergency'), '^.*$', 'no'))
        .otherwise(None)
    )
    .withColumn(
        'hf_admission_elective',
        f.when(f.col('hf_admission_elective').contains('Yes'), f.regexp_replace(f.col('hf_admission_elective'), '^.*$', 'yes'))
        .when(f.col('hf_admission_elective').contains('No'), f.regexp_replace(f.col('hf_admission_elective'), '^.*$', 'no'))
        .otherwise(None)
    )
    .withColumn(
        'sex',
        f.when(f.col('sex').contains('Female'), f.regexp_replace(f.col('sex'), '^.*$', 'female'))
        .when(f.col('sex').contains('Male'), f.regexp_replace(f.col('sex'), '^.*$', 'male'))
        .otherwise(None)
    )
    .withColumn(
        'ethnicity',
        f.when(f.col('ethnicity').contains('White'), f.regexp_replace(f.col('ethnicity'), '^.*$', 'white'))
        .when(f.col('ethnicity').contains('Black'), f.regexp_replace(f.col('ethnicity'), '^.*$', 'black'))
        .when(f.col('ethnicity').contains('Asian'), f.regexp_replace(f.col('ethnicity'), '^.*$*', 'asian'))
        .when(f.col('ethnicity').contains('Mixed'), f.regexp_replace(f.col('ethnicity'), '^.*$', 'mixed'))
        .when(f.col('ethnicity').contains('Asian'), f.regexp_replace(f.col('ethnicity'), '^.*$', 'asian'))
        .when(f.col('ethnicity').contains('Other'), f.regexp_replace(f.col('ethnicity'), '^.*$', 'other'))
        .otherwise(None)
    )
    .withColumn(
        'breathlessness',
        f.when(f.col('breathlessness').contains('1.'), f.regexp_replace(f.col('breathlessness'), '^.*$', 'no limitation of physical activity (nyha I)'))
        .when(f.col('breathlessness').contains('2.'), f.regexp_replace(f.col('breathlessness'), '^.*$', 'slight limitation of ordinary physical activity (nyha II)'))
        .when(f.col('breathlessness').contains('3.'), f.regexp_replace(f.col('breathlessness'), '^.*$', 'marked limitation of ordinary physical activity (nyha III)'))
        .when(f.col('breathlessness').contains('4.'), f.regexp_replace(f.col('breathlessness'), '^.*$', 'symptoms at rest or minimal activity (nyha IV)'))
        .otherwise(None)
    )
    .withColumn(
        'hf_specialist_input',
        f.when(f.col('hf_specialist_input').rlike('[0-9]{1,2}[.]'), f.regexp_replace(f.col('hf_specialist_input'), '[0-9]{1,2}[.] ', ''))
        .otherwise(f.col('hf_specialist_input'))
    )
    .withColumn(
        'hf_specialist_input',
        f.lower(f.col('hf_specialist_input'))
    )
    .withColumn(
        'ecg_rhythm',
        f.when(f.col('ecg_rhythm').rlike('[0-9]{1,2}[.]'), f.regexp_replace(f.col('ecg_rhythm'), '[0-9]{1,2}[.] ', ''))
        .otherwise(f.col('ecg_rhythm'))
    )
    .withColumn(
        'ecg_rhythm',
        f.lower(f.col('ecg_rhythm'))
    )
    .withColumn(
        'echo_mri_cag_result_12m',
        f.when(f.col('echo_mri_cag_result_12m').rlike('[0-9]{1,2}[.]'), f.regexp_replace(f.col('echo_mri_cag_result_12m'), '[0-9]{1,2}[.] ', ''))
        .otherwise(f.col('echo_mri_cag_result_12m'))
    )
    .withColumn(
        'echo_mri_cag_result_12m',
        f.lower(f.col('echo_mri_cag_result_12m'))
    )
    .withColumn(
        'lvef_most_recent',
        f.when(f.col('lvef_most_recent').rlike('[0-9]{1,2}[.]'), f.regexp_replace(f.col('lvef_most_recent'), '[0-9]{1,2}[.] ', ''))
        .otherwise(f.col('lvef_most_recent'))
    )
    .withColumn(
        'lvef_most_recent',
        f.lower(f.col('lvef_most_recent'))
    )
    .withColumn('admission_year', f.year(f.col('admission_date')))
    .sort('subject_id', 'admission_date')
)

# COMMAND ----------

# DBTITLE 1,Define column order
# Define column order
col_order = [
  'subject_id', 'nicor_id', 'admission_date', 'admission_year', 'hf_diag_nicor', 'hf_diag_nicor_order', 
  'hf_specialist_input', 'hf_admission_emergency', 'hf_admission_elective', 'sex', 'ethnicity',
  'breathlessness', 'height_cm', 'weight_kg_admission', 'weight_kg_discharge', 'heart_rate_admission', 
  'heart_rate_discharge', 'sbp_admission', 'sbp_discharge', 'creat_admission', 'creat_discharge', 
  'bnp', 'nt_pro_bnp', 'ecg_rhythm', 'echo_mri_cag_result_12m', 'lvef_most_recent', 
  'echo_most_recent_date', 'version'
]

# Sort columns
nhfa_final = nhfa4.select(col_order)

# COMMAND ----------

# Assign phenotypes (using version 2 of the algorithm)
nhfa_final = define_hf_subtypes(nhfa_final, add_v5_only=True, qc_passed=True) # NB: perform some checks on the define_hf_subtypes to ensure the classification captures all values
# NB: Also change subject_id to person_id at the end of the notebook

# COMMAND ----------

duplicates = nhfa_final.groupBy('subject_id', 'admission_date').count().where(f.col('count') > 1)
duplicates2 = duplicates.join(nhfa_final, on=['subject_id', 'admission_date'], how='inner')
display(duplicates2)

# COMMAND ----------

# MAGIC %md # 4. Save 

# COMMAND ----------

save_table(nhfa_final,  'nhfa_final')

# COMMAND ----------

tab(nhfa_final, 'hf_subtype', 'hf_subtype_v5')

# COMMAND ----------

