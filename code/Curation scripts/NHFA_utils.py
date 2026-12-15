# Databricks notebook source
# Source: https://stackoverflow.com/questions/41670103/how-to-melt-spark-dataframe
from pyspark.sql import DataFrame
from typing import Iterable
import pandas as pd

def reshape_wide_to_long_multi(df: DataFrame,
                         i: Iterable[str], j, stubnames: Iterable[str]) -> DataFrame:
  
  from pyspark.sql.functions import array, col, explode, lit, struct

  # create df of columns matching stubname that are to be reshaped from wide to long  
  # check stubnames have consistent j
  _tmpm = []
  for ia, stubname in enumerate(stubnames):
    _cols = [col for col in list(df.columns) if re.match(r'^(' + stubname + ')(.*)$', col)]
    _tmp = pd.DataFrame({f'_cols_{ia}': _cols})
    _tmp['j'] = _tmp[f'_cols_{ia}'].str.extract(r'^' + stubname + '(.*)$')

    if(ia == 0): 
      _tmpm = _tmp
      _tmpm = _tmp[['j', '_cols_0']]
    else: 
      _tmpm = pd.merge(_tmpm, _tmp, on='j', how='outer', validate="one_to_one", indicator=True)
      assert (_tmpm['_merge'] == 'both').all()
      _tmpm = _tmpm\
        .drop(['_merge'], axis=1)  

  # create array of struct
  _wide_to_long = f.array(\
    *[
      f.struct(\
        f.lit(_tmpm.iloc[ib]['j']).alias(j)\
        , *[f.col(_tmpm.iloc[ib][f'_cols_{ia}']).alias(stubname) for ia, stubname in enumerate(stubnames)]\
      ) for ib in _tmpm.index
    ]\
  )

  # reshape  
  _tmpf = df\
    .withColumn("widetolong", f.explode(_wide_to_long))\
    .select(*(i + [f.col("widetolong")[col].alias(col) for col in [j, *[stubname for stubname in stubnames]]]))  
    
  return _tmpf

# COMMAND ----------

# https://databricks-prod-cloudfront.cloud.databricks.com/public/4027ec902e239c93eaaa8714f173bcfc/968100988546031/764888478920499/8836542754149149/latest.html
def null_safe_equality(a, b):
  return a == b
 
import pyspark.sql.functions as f 
import pyspark.sql.types as t
udf_null_safe_equality = f.udf(null_safe_equality, t.BooleanType())

# and then apply it directly to the dataframe
# pyspark_null_results = null_df\
#   .withColumn("standard_equality", f.col('operand_1') == f.col('operand_2'))\
#   .withColumn("null_equality", udf_null_safe_equality('operand_1', 'operand_2'))

# COMMAND ----------

# Select National Heart Failure Audit (NHFA) columns
def select_nhfa_columns(data, version:str):
    if version == '4.2.1':  
        cln = data \
            .select(
                f.col('NHS_NUMBER_DEID').alias('subject_id'),
                f.col('14_00_HEART_FAILURE').alias('hf_diag_nicor'),
                f.col('2_04AI_SPECIALIST_INPUT').alias('hf_specialist_input'),
                f.col('1_07_GENDER').alias('sex'),
                f.col('1_08_ETHNIC_CATEGORY').alias('ethnicity'),
                f.col('2_00_DATE_OF_VISIT').alias('admission_date'),
                f.col('3_01_BREATHLESSNESS').alias('breathlessness'),
                f.col('8_01_HEIGHT').alias('height_cm'),
                f.col('8_02A_WEIGHT_ON_ADMISSION').alias('weight_kg_admission'),
                f.col('8_02_WEIGHT').alias('weight_kg_discharge'),
                f.col('8_04A_HEART_RATE_ON_ADMISSION').alias('heart_rate_admission'),
                f.col('8_04_HEART_RATE').alias('heart_rate_discharge'),
                f.col('8_06A_BLOOD_PRESSURE_SYSTOLIC_ON_ADMISSION_FIRST_RECORDED').alias('sbp_admission'),
                f.col('8_06_BLOOD_PRESSURE_SYSTOLIC').alias('sbp_discharge'),
                f.col('9_03_CREATININE_UMOL_L').alias('creat_discharge'),
                f.col('9_13_BNP').alias('bnp'),
                f.col('9_14_NT_BNP').alias('nt_pro_bnp'),
                f.col('9_21_ECG_RHYTHM').alias('ecg_rhythm'),
                f.col('9_23_ECHO_OR_OTHER_GOLD_STANDARD_TEST_E_G_MRI_NUCLEAR_SCAN_OR_ANGIOGRAM').alias('echo_mri_cag_result_12m')
            )
    elif version == '5.0':
        cln = data \
            .select(
                f.col('PERSON_ID_DEID').alias('subject_id'),
                f.col('14_00_CONFIRMED_DIAGNOSIS_OF_HEART_FAILURE').alias('hf_diag_nicor'),
                f.col('14_01_HEART_FAILURE_DIAGNOSIS').alias('hf_diag_nicor_order'),
                f.col('2_04AI_SPECIALIST_INPUT').alias('hf_specialist_input'),
                f.col('1_07_PATIENT_SEX').alias('sex'),
                f.col('1_08_ETHNIC_CATEGORY').alias('ethnicity'),
                f.col('2_00_DATE_OF_ADMISSION').alias('admission_date'),
                f.col('2_01_IS_THIS_AN_EMERGENCY_ADMISSION_FOR_HEART_FAILURE').alias('hf_admission_emergency'),
                f.col('2_02_IS_THIS_AN_ELECTIVE_ADMISSION').alias('hf_admission_elective'),
                f.col('3_01_BREATHLESSNESS').alias('breathlessness'),
                f.col('8_01_HEIGHT').alias('height_cm'),
                f.col('8_02A_WEIGHT_ADMISSION').alias('weight_kg_admission'),
                f.col('8_02_WEIGHT_DISCHARGE').alias('weight_kg_discharge'),
                f.col('8_04A_HEART_RATE_ADMISSION').alias('heart_rate_admission'),
                f.col('8_04_HEART_RATE_DISCHARGE').alias('heart_rate_discharge'),
                f.col('8_06A_SYSTOLIC_BLOOD_PRESSURE_ADMISSION').alias('sbp_admission'),
                f.col('8_06_SYSTOLIC_BLOOD_PRESSURE_DISCHARGE').alias('sbp_discharge'),
                f.col('9_06_CREATININE_ADMISSION').alias('creat_admission'),
                f.col('9_03_CREATININE_DISCHARGE').alias('creat_discharge'),
                f.col('9_13_BNP').alias('bnp'),
                f.col('9_14_NT_PROBNP').alias('nt_pro_bnp'),
                f.col('9_21_ECG').alias('ecg_rhythm'),
                f.col('9_23_ECHO_OR_OTHER_GOLD_STANDARD_TEST_E_G_MRI_RECORDED_WITHIN_12_MONTHS_OF_ADMISSION').alias('echo_mri_cag_result_12m'),
                f.col('9_24_LVEF_MOST_RECENT_EITHER_MEASURED_OR_VISUALLY_ESTIMATED_').alias('lvef_most_recent'),
                f.col('9_25_DATE_OF_MOST_RECENT_ECHO').alias('echo_most_recent_date')
            )
    return cln

# COMMAND ----------

# Function to rpovide counts of hospital admissions and patients mapped to heart failure phenotypes
def provide_counts(data, provide_hospitals=True, provide_subtype=False, addition_details='None'):
    rows = data.count()
    pats = data.agg(f.countDistinct(f.col('subject_id'))).collect()[0][0]
    spel = data.agg(f.countDistinct(f.col('spell_id'))).collect()[0][0]
    # Separator
    print('DATAFRAME INFORMATION')
    name = [x for x in globals() if globals()[x] is data][0]
    print(f'Dataframe: `{name}`  |  Additional details: {addition_details}')
    print('-------------------------')
   # Print number of rows
    print('General:')
    print(f'  Total rows: {rows}')
    print(f'  Unique patients: {pats}')
    print(f'  Unique spells: {spel}')
    if provide_hospitals == True:
        hosp = data.agg(f.countDistinct(f.col('hospital_site_code'))).collect()[0][0]
        print('---')
        print('Hospitals:')
        print(f'  Unique treatment sites: {hosp}')
    if provide_subtype == True:
        ref = data.filter(f.col('hf_subtype').rlike('hfref')).agg(f.countDistinct(f.col('subject_id'))).collect()[0][0]
        pef = data.filter(f.col('hf_subtype').rlike('hfpef')).agg(f.countDistinct(f.col('subject_id'))).collect()[0][0]
        comb = ref + pef
        print('---')
        print('Heart failure phenotypes:')
        print(f'  HFrEF: {ref}')
        print(f'  HFpEF: {pef}')
        print(f'  Combined: {comb}')
        print('---')
        print(' ')

# COMMAND ----------

# Provide summary of dates in a HES-APC dataset
def summarise_dates(data, provide_mapping_coverage=False):
    # Minimum and maximum admission dates
    adm_min = data.agg({'admission_date': 'min'}).collect()[0][0]
    adm_max = data.agg({'admission_date': 'max'}).collect()[0][0]
    dis_min = data.agg({'discharge_date': 'min'}).collect()[0][0]
    dis_max = data.agg({'discharge_date': 'max'}).collect()[0][0]
    # Number of years that the data span according to admission dates
    adm_diff = adm_max - adm_min
    adm_diff = round(adm_diff.days / 365.25, 2)
    # Number of years that the data span according to discharge dates
    dis_diff = dis_max - dis_min
    dis_diff = round(dis_diff.days / 365.25, 2)
    # Number of patients admitted by calendar year
    counts = (
        data
        .withColumn('admission_year', f.year('admission_date'))
        .groupBy(f.col('admission_year'))
        .agg(f.countDistinct(f.col('subject_id')))
    )
    total = data.agg(f.countDistinct(f.col('subject_id'))).collect()[0][0]
    yr1 = counts.where(f.col('admission_year') == 2020).collect()[0][1]
    yr2 = counts.where(f.col('admission_year') == 2021).collect()[0][1]
    yr3 = counts.where(f.col('admission_year') == 2022).collect()[0][1]
    yr4 = counts.where(f.col('admission_year') == 2023).collect()[0][1]
    yr1_perc = round((yr1 / total * 100), 1)
    yr2_perc = round((yr2 / total * 100), 1)
    yr3_perc = round((yr3 / total * 100), 1)
    yr4_perc = round((yr4 / total * 100), 1)
    print('DATE INFORMATION')
    name = [x for x in globals() if globals()[x] is data][0]
    print(f'Dataframe: `{name}`')
    print('----------------------------------------------')
    print('Date ranges and data coverage:')
    print(f'  Admission date range: {adm_min} to {adm_max}')
    print(f'  Difference: {adm_diff} years')
    print(f'  Discharge date range: {dis_min} to {dis_max}')
    print(f'  Difference: {dis_diff} years')
    print('---')
    print('Patients admitted by calendar year:')
    print(f'  2020: {yr1}/{total} ({yr1_perc}%)')
    print(f'  2021: {yr2}/{total} ({yr2_perc}%)')
    print(f'  2022: {yr3}/{total} ({yr3_perc}%)')
    print(f'  2023: {yr4}/{total} ({yr4_perc}%)')
    if provide_mapping_coverage == True:
        print('---')
        print('Patients with heart failure phenotypes assigne by calendar year:')
        mapped = (
            data
            .withColumn('admission_year', f.year('admission_date'))
            .where(f.col('hf_subtype').rlike('hfref|hfpef'))
            .groupBy(f.col("admission_year"))
            .agg(f.countDistinct(f.col("subject_id")))
        )
        yr1_hf = mapped.where(f.col('admission_year') == 2020).collect()[0][1]
        yr2_hf = mapped.where(f.col('admission_year') == 2021).collect()[0][1]
        yr3_hf = mapped.where(f.col('admission_year') == 2022).collect()[0][1]
        yr4_hf = mapped.where(f.col('admission_year') == 2023).collect()[0][1]
        map1 = round((yr1_hf / yr1 * 100), 1)
        map2 = round((yr2_hf / yr2 * 100), 1)
        map3 = round((yr3_hf / yr3 * 100), 1)
        map4 = round((yr4_hf / yr4 * 100), 1)
        print(f'  2020: {yr1_hf}/{yr1} ({map1}%)')
        print(f'  2021: {yr2_hf}/{yr2} ({map2}%)')
        print(f'  2022: {yr3_hf}/{yr3} ({map3}%)')
        print(f'  2023: {yr4_hf}/{yr4} ({map4}%)')
        print('---')
        print(' ')
    if provide_mapping_coverage == False:
        print('---')
        print(' ')