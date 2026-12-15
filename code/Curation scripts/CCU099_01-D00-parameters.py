# Databricks notebook source
# MAGIC %md
# MAGIC
# MAGIC # CCU099_01-D01-parameters
# MAGIC
# MAGIC **Description** The parameters notebook defines a set of parameters, which is loaded in each notebook in the data curation pipeline, so that helper functions and parameters are consistently available.
# MAGIC
# MAGIC **Authors** Tom Bolton, John Nolan
# MAGIC
# MAGIC
# MAGIC
# MAGIC **Acknowledgements** Based on CCU003_05
# MAGIC
# MAGIC **Notes**

# COMMAND ----------

# MAGIC %run "<FILE PATH>/common/functions"

# COMMAND ----------

import pyspark.sql.functions as f
import pandas as pd
import re

# COMMAND ----------

# MAGIC %md
# MAGIC ## 1 Datasets, Paths and Variables

# COMMAND ----------

# -----------------------------------------------------------------------------
# Project
# -----------------------------------------------------------------------------
proj = 'ccu099_01'

# -----------------------------------------------------------------------------
# Databases
# -----------------------------------------------------------------------------
db = '<DATABASE>'
dbc_old = <DATABASE>'
dbc = '<DATABASE>'
dss = '<DATABASE>'

#NL: Check archive dates

# Load in tables as a Spark dataframe
gdppr_archive = spark.table(f'{dbc_old}.gdppr_{db}_archive')
hes_apc_all_years_archive = spark.table(f'{dbc_old}.hes_apc_all_years_archive')
mhsds_archive6 = spark.table(f'{dbc_old}.mhsds_v6_mhs001mpi_{db}_archive')
mhsds_archive5 = spark.table(f'{dbc_old}.mhs001mpi_{db}_archive')
mhsds_referal = spark.table(f'{dbc_old}.mhsds_v6_mhs101referral_{db}_archive')
nicor_archive1 = spark.table(f'{dbc_old}.nicor_hf_v5_{db}_archive')
nicor_archive2 = spark.table(f'{dbc_old}.nicor_hf_{db}_archive')
pmeds = spark.table(f'{dbc_old}.primary_care_meds_{db}_archive')
# Identify the most recent batch to extract
tmp1 = tab(gdppr_archive, 'archived_on') 
tmp2 = tab(hes_apc_all_years_archive, 'archived_on')

# COMMAND ----------

tmp1 = tab(mhsds_archive5, 'archived_on') 
tmp5 = tab(pmeds, 'archived_on') 

# COMMAND ----------



# -----------------------------------------------------------------------------
# Paths
# -----------------------------------------------------------------------------
# data frame of datasets
tmp_archived_on = '2026-01-20'
tmp_archived_on_str = '2026_01_20'
data = [
    ['deaths',  dbc_old, f'deaths_{db}_archive',            tmp_archived_on, 'DEC_CONF_NHS_NUMBER_CLEAN_DEID', 'REG_DATE_OF_DEATH']
  , ['gdppr',   dbc_old, f'gdppr_{db}_archive',             tmp_archived_on, 'NHS_NUMBER_DEID',                'DATE']
  , ['hes_apc', dbc_old, f'hes_apc_all_years_archive',      tmp_archived_on, 'PERSON_ID_DEID',                 'EPISTART'] 
  , ['hes_op',  dbc_old, f'hes_op_all_years_archive',       tmp_archived_on, 'PERSON_ID_DEID',                 'APPTDATE'] 
   , ['pmeds',  dbc_old, f'primary_care_meds_{db}_archive',      '2025-11-04', 'PERSON_ID_DEID',                 'ProcessingPeriodDate'] 
   , ['mhsds5',  dbc_old, f'mhs001mpi_{db}_archive',      '2024-07-09', 'person_id_deid',                 'recordstartdate'] 
  , ['mhsds6',  dbc_old, f'mhsds_v6_mhs001mpi_{db}_archive',      tmp_archived_on, 'person_id_deid',                 'recordstartdate'] 
   , ['mhsdsref',  dbc_old, f'mhsds_v6_mhs101referral_{db}_archive',      tmp_archived_on, 'person_id_deid',                 'recordstartdate']
  , ['hf1',  dbc_old, f'nicor_hf_v5_{db}_archive',       '2025-04-24', 'PERSON_ID_DEID',                 '2_00_DATE_OF_ADMISSION'] 
  , ['hf2',  dbc_old, f'nicor_hf_{db}_archive',       '2025-04-24', '1_03_NHS_NUMBER_DEID',                                 '2_00_DATE_OF_VISIT'] ,
]
parameters_df_datasets = pd.DataFrame(data, columns = ['dataset', 'database', 'table', 'archived_on', 'idVar', 'dateVar'])
print('parameters_df_datasets:\n', parameters_df_datasets.to_string())
  
# note: the below is largely listed in order of appearance within the pipeline:  

# project pipeline tables - NL: will need to come back to this
#path_tmp_tavi = f'{dbc}.{proj}_tmp_tavi'


# curated tables
path_demographics = f'{dbc}.hds_curated_assets__demographics_{tmp_archived_on_str}'
path_patient_id_type_lookup = f'{db}.token_pseudo_id_lookup'
path_hes_apc_cips = f'{dbc}.hds_curated_assets__hes_apc_cips_cips_{tmp_archived_on_str}'
path_hes_apc_epis = f'{dbc}.hds_curated_assets__hes_apc_cips_episodes_{tmp_archived_on_str}'
path_hes_apc_pspells = f'{dbc}.hds_curated_assets__hes_apc_cips_provider_spells_{tmp_archived_on_str}'
path_hes_apc_long = f'{dbc}.hds_curated_assets__hes_apc_diagnosis_{tmp_archived_on_str}'
path_cur_deaths_sing = f'{dbc}.hds_curated_assets__deaths_single_{tmp_archived_on_str}'
path_cur_deaths_long = f'{dbc}.hds_curated_assets__deaths_cause_of_death_{tmp_archived_on_str}'
path_lsoa_multi = f'{dbc}.hds_curated_assets__lsoa_multisource_{tmp_archived_on_str}'

# reference tables
path_icd10 = f'{dss}.icd10_codes'
path_lsoa_2011_imd_lookup = f'{dbc}.hds_cur_lsoa_2011_imd_lookup'
path_lsoa_2011_reg_lookup = f'{dbc}.hds_cur_lsoa_region_lookup'
path_gdppr_refset = f'{dss}.gdppr_cluster_refset'
path_bnf_code_info = f'{dss}.gdppr_cluster_refset'

# codelist tables: NL: 
path_out_codelist_quality_assurance = f'{dbc}.{proj}_out_codelist_quality_assurance'

# COMMAND ----------

# MAGIC %md
# MAGIC ## 2 Functions

# COMMAND ----------

# DBTITLE 1,Extract batch from archive function
# function to extract the batch corresponding to the pre-defined archived_on date from the archive for the specified dataset
from pyspark.sql import DataFrame
def extract_batch_from_archive(_df_datasets: DataFrame, _dataset: str):
  
  # get row from df_archive_tables corresponding to the specified dataset
  _row = _df_datasets[_df_datasets['dataset'] == _dataset]
  
  # check one row only
  assert _row.shape[0] != 0, f"dataset = {_dataset} not found in _df_datasets (datasets = {_df_datasets['dataset'].tolist()})"
  assert _row.shape[0] == 1, f"dataset = {_dataset} has >1 row in _df_datasets"
  
  # create path and extract archived on
  _row = _row.iloc[0]
  _path = _row['database'] + '.' + _row['table']  
  _archived_on = _row['archived_on']  
  print(_path + ' (archived_on = ' + _archived_on + ')')
  
  # check path exists # commented out for runtime
#   _tmp_exists = spark.sql(f"SHOW TABLES FROM {_row['database']}")\
#     .where(f.col('tableName') == _row['table'])\
#     .count()
#   assert _tmp_exists == 1, f"path = {_path} not found"

  # extract batch
  _tmp = spark.table(_path)\
    .where(f.col('archived_on') == _archived_on)  
  
  # check number of records returned
  _tmp_records = _tmp.count()
  print(f'  {_tmp_records:,} records')
  assert _tmp_records > 0, f"number of records == 0"

  # return dataframe
  return _tmp

# COMMAND ----------

# DBTITLE 1,Save Table
def save_table(df, out_name:str, save_previous=True, data_base:str=f'{DATABASE_NAME}'):
  
  # assert that df is a dataframe
  assert isinstance(df, f.DataFrame), 'df must be of type dataframe' #isinstance(df, pd.DataFrame) | 
  # if a pandas df then convert to spark
  #if(isinstance(df, pd.DataFrame)):
    #df = (spark.createDataFrame(df))
  
  # save name check
  if(any(char.isupper() for char in out_name)): 
    print(f'Warning: {out_name} converted to lowercase for saving')
    out_name = out_name.lower()
    print('out_name: ' + out_name)
    print('')
  
  # df name
  df_name = [x for x in globals() if globals()[x] is df][0]
  
  # ------------------------------------------------------------------------------------------------
  # save previous version for comparison purposes
  if(save_previous):
    tmpt = (
      spark.sql(f"""SHOW TABLES FROM {data_base}""")
      .select('tableName')
      .where(f.col('tableName') == out_name)
      .collect()
    )
    if(len(tmpt)>0):
      # save with production date appended
      _datetimenow = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
      out_name_pre = f'{out_name}_pre{_datetimenow}'.lower()
      print(f'saving (previous version):')
      print(f'  {out_name}')
      print(f'  as')
      print(f'  {out_name_pre}')
      spark.table(f'{data_base}.{out_name}').write.mode('overwrite').saveAsTable(f'{data_base}.{out_name_pre}')
      #spark.sql(f'ALTER TABLE {data_base}.{out_name_pre} OWNER TO {data_base}')
      print('saved')
      print('') 
    else:
      print(f'Warning: no previous version of {out_name} found')
      print('')
  # ------------------------------------------------------------------------------------------------  
  
  # save new version
  print(f'saving:')
  print(f'  {df_name}')
  print(f'  as')
  print(f'  {out_name}')
  df.write.mode('overwrite').option("overwriteSchema", "True").saveAsTable(f'{data_base}.{out_name}')
  #spark.sql(f'ALTER TABLE {data_base}.{out_name} OWNER TO {data_base}')
  print('saved')
