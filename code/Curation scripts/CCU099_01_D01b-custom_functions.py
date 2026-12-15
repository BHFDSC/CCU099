# Databricks notebook source
# MAGIC %md # CCU099_01-D01b-custom_functions
# MAGIC
# MAGIC This notebook contains a variety of custom functions, some of which have been specifically developed for project CCU099

# COMMAND ----------

# MAGIC %md
# MAGIC # LSOA function
# MAGIC Create a function to get LSOA closest to stroke admission date (to be used in controls_selection: in stage 1, 2, 3)

# COMMAND ----------

# MAGIC %skip
# MAGIC from pyspark.sql import functions as F
# MAGIC from pyspark.sql.window import Window
# MAGIC
# MAGIC def join_closest_lsoa(df, lsoa_multisource):
# MAGIC     # Join the dataframes
# MAGIC     joined_df = df.join(
# MAGIC         lsoa_multisource.withColumnRenamed('person_id', 'CONTROL_PERSON_ID'),
# MAGIC         on='CONTROL_PERSON_ID',
# MAGIC         how='left'
# MAGIC     )
# MAGIC
# MAGIC     # Calculate the date difference and add England flag
# MAGIC     joined_df = (
# MAGIC       joined_df
# MAGIC       .withColumn('date_diff', f.abs(f.datediff(f.col('CASE_DOE'), f.col('lsoa_multisource_record_date'))))
# MAGIC     )
# MAGIC
# MAGIC     # Add England flag
# MAGIC     joined_df = (
# MAGIC       joined_df
# MAGIC       .withColumnRenamed('lsoa_multisource', 'CONTROL_LSOA')
# MAGIC       .withColumnRenamed('in_england', 'ind_control_lsoa_england')
# MAGIC       .withColumn('NON_ENGLAND_CONTROL_LSOA', f.when(f.col('ind_control_lsoa_england') == 0, 1)
# MAGIC               .otherwise(0))
# MAGIC     )
# MAGIC
# MAGIC     # Adding a 'lsoa_tie_flag' column- flags where there is a tie by date_diff (two distinct LSOA values for same date_diff). Arbritraily chooses one of the flags
# MAGIC     tmp_ties = (
# MAGIC         joined_df
# MAGIC         .groupBy('CONTROL_PERSON_ID', 'CASE_DOE', 'date_diff')
# MAGIC         .agg(f.countDistinct(f.col('CONTROL_LSOA')).alias('n_distinct_lsoa'))
# MAGIC     )
# MAGIC
# MAGIC     joined_df = (
# MAGIC         joined_df
# MAGIC         .join(tmp_ties, ['CONTROL_PERSON_ID', 'CASE_DOE', 'date_diff'], how = 'left')
# MAGIC         .withColumn('lsoa_tie_flag', f.when(f.col('n_distinct_lsoa') > 1, '1')
# MAGIC                     .when(f.col('n_distinct_lsoa') == 1, '0')
# MAGIC                     .otherwise(None)
# MAGIC     ))
# MAGIC
# MAGIC     # Select the LSOA closest to stroke admission date: apply an LSOA function (to make more efficient)
# MAGIC     window_spec = Window.partitionBy('CONTROL_PERSON_ID', 'CASE_DOE').orderBy('date_diff', 'CONTROL_LSOA') # random selection where there are multiple LSOA with same date_diff. order by both columns to keep stable
# MAGIC
# MAGIC     result_df = (
# MAGIC         joined_df
# MAGIC         .withColumn('row_num', f.row_number().over(window_spec))
# MAGIC         .filter(f.col('row_num') == 1)
# MAGIC         .drop('row_num', 'date_diff')
# MAGIC     )
# MAGIC
# MAGIC     # check
# MAGIC     tmpt = tab(joined_df, 'ind_control_lsoa_england')
# MAGIC     tmpt = tab(joined_df, 'ind_lsoa_null')
# MAGIC
# MAGIC     return result_df

# COMMAND ----------

# MAGIC %md # LSOA function (pandas)
# MAGIC Create a function to get LSOA closest to stroke admission date (to be used in controls_selection: in stage 1, 2, 3). But using pandas dataframe as input instead of Spark dataframe

# COMMAND ----------

# MAGIC %skip
# MAGIC import pandas as pd
# MAGIC import numpy as np
# MAGIC
# MAGIC def join_closest_lsoa_p(df, lsoa_multisource):
# MAGIC
# MAGIC     # Merge the dataframes
# MAGIC     merged_df = pd.merge(df, lsoa_multisource, on='CONTROL_PERSON_ID', how='left')
# MAGIC
# MAGIC     # Calculate the date difference
# MAGIC     merged_df['date_diff'] = abs((merged_df['CASE_DOE'] - merged_df['lsoa_multisource_record_date']).dt.days)
# MAGIC
# MAGIC     # Rename columns
# MAGIC     merged_df = merged_df.rename(columns={'lsoa_multisource': 'CONTROL_LSOA', 'in_england': 'ind_control_lsoa_england'})
# MAGIC
# MAGIC     # Add England flag
# MAGIC     merged_df['NON_ENGLAND_CONTROL_LSOA'] = np.where(merged_df['ind_control_lsoa_england'] == 0, 1, 0)
# MAGIC
# MAGIC     # Sort by columns
# MAGIC     merged_df_sorted = merged_df.sort_values(['CONTROL_PERSON_ID', 'CASE_DOE', 'date_diff', 'CONTROL_LSOA'])
# MAGIC
# MAGIC     # Then, create a groupby object
# MAGIC     grouped = merged_df_sorted.groupby(['CONTROL_PERSON_ID', 'CASE_DOE'])
# MAGIC
# MAGIC     # Now you can apply window-like operations on this grouped object
# MAGIC     # For example, to get row numbers within each group:
# MAGIC     merged_df_sorted['row_num'] = grouped.cumcount() + 1
# MAGIC
# MAGIC     # Take rows where row_num == 1
# MAGIC     result_df = merged_df_sorted[merged_df_sorted['row_num'] == 1]
# MAGIC
# MAGIC     # Drop the temporary date_diff column
# MAGIC     result_df = result_df.drop(columns=['date_diff'])
# MAGIC
# MAGIC     return result_df

# COMMAND ----------

# cur_lsoa_multisource

# # Preparing lsoa_multisource
# # Reformatting record_date column in the lsoa_multisource table to ensure that all dates are converted from string to date format (consistent)
# lsoa_multisource_ssnap = (
#     lsoa_multisource_ssnap
#     .filter(f.col('lsoa').isNotNull()) # drop null lsoa
#     .filter(f.col('record_date').isNotNull()) # drop null record date 
#     .withColumn('record_date', f.when(f.col('record_date').rlike("^\d{4}-\d{2}-\d{2}$"),  # Matches 'yyyy-MM-dd'
#         f.to_date(f.col('record_date'), "yyyy-MM-dd"))
#                 .when(f.col('record_date').rlike("^\d{8}$"),  # Matches 'yyyyMMdd'
#         f.to_date(f.col('record_date'), "yyyyMMdd")))
#     # indicator
#     .withColumn('ind_record_date', 
#                 f.when(f.col('record_date').rlike("^\d{4}-\d{2}-\d{2}$"), f.lit(1))
#                 # .when(f.col('record_date').rlike("^\d{8}$"), f.lit(2))
#                 .otherwise(f.lit(0)))
#     .withColumnRenamed('person_id', 'PERSON_ID')
#     .withColumnRenamed('lsoa', 'lsoa_multisource')
#     .withColumnRenamed('record_date', 'lsoa_multisource_record_date')          
#     .withColumnRenamed('data_source', 'lsoa_multisource_data_source')
#     .drop('archived_on')
#     )

# COMMAND ----------

# ssnap_id_date
# cur_lsoa_multisource = spark.table() 


# arguments

# df_cohort = ssnap_id_date
# df_lsoa_multisource = cur_lsoa_multisource

# option to broadcast join cohort

# # think about multiple rows per PERSON_ID

# # date = '2020-01-01' , date = DATE

# # join two tables

# window_dense_rank = Window.partitionBy('PERSON_ID', 'DATE').orderBy('abs_datediff', f.desc('date_diff')) 
# window_collect_list = Window.partitionBy('PERSON_ID', 'DATE') 
# window_row_number = Window.partitionBy('PERSON_ID', 'DATE').orderBy('lsoa_multisource') # stable ordering

# tmp = (
#     df_lsoa_multisource
#     .join(f.broadcast(df_cohort), on='PERSON_ID', how='inner')
#     .withColumn('date_diff', f.datediff(f.col('lsoa_multisource_record_date'), f.col('DATE')))
#     .withColumn('date_diff_abs', f.abs(f.datediff(f.col('lsoa_multisource_record_date'), f.col('DATE'))))
#     .withColumn('dense_rank', f.dense_rank().over(window_dense_rank))
#     .where(f.col('dense_rank') == 1)    
#     .drop('dense_rank')
#     .withColumn('lsoa_ties', f.sort_array(f.collect_list(f.col('lsoa_multisource')).over(window_ties)))
#     .withColumn('lsoa_ties_n', f.size(f.col('lsoa_ties'))) # add distinct before count?
#     .withColumn('row_num', f.row_number().over(window_spec))
#     .where(f.col('row_num') == 1)
#     .drop('row_num')
# )





# COMMAND ----------

# MAGIC %md # Washout function
# MAGIC Function (taken from CCU076) to apply a washout period to a dataframe (in the context of CCU085, we applied this to curated COVID data)

# COMMAND ----------

# MAGIC %skip
# MAGIC from pyspark.sql import DataFrame
# MAGIC
# MAGIC def washout(df: DataFrame, days: int) -> DataFrame:
# MAGIC   
# MAGIC   # person_id: str, name: str, date: str, code: str, 
# MAGIC   
# MAGIC   '''
# MAGIC   Applies washout period
# MAGIC   
# MAGIC   Args:
# MAGIC     df: Spark DataFrame.
# MAGIC     person_id: NOT CODED YET
# MAGIC     name: NOT CODED YET
# MAGIC     date: NOT CODED YET
# MAGIC     code: NOT CODED YET
# MAGIC     days: washout period (e.g., 30 days)   
# MAGIC     
# MAGIC   Example usage:
# MAGIC     washout(df, days = 30)
# MAGIC     >> 
# MAGIC     
# MAGIC   Notes:
# MAGIC     ...
# MAGIC   '''
# MAGIC   
# MAGIC   print('=================================================================================')
# MAGIC   print('washout')
# MAGIC   print('=================================================================================')  
# MAGIC   
# MAGIC   print('Note: This function currently uses PERSON_ID, name, DATE, CODE - arguments will be added at a later date to assign these')
# MAGIC   
# MAGIC   # check columns are not in df - as these will be overwritten and dropped
# MAGIC   common_cols = [col for col in df.columns if col in ['_rownum_DATE', '_rownum', '_diff', '_diff_cumsum', '_diff_cumsum_flag']]
# MAGIC   assert len(common_cols) == 0, f'common_cols = {common_cols}'
# MAGIC   
# MAGIC   # define windows to calculate row numbers and date differences with patient/outcome record sets
# MAGIC   # window for duplicate DATE
# MAGIC   _win_DATE = Window\
# MAGIC     .partitionBy('PERSON_ID', 'name', 'DATE')\
# MAGIC     .orderBy('CODE')
# MAGIC   # main window (with stable ordering for duplicate DATE)
# MAGIC   _win = Window\
# MAGIC     .partitionBy('PERSON_ID', 'name')\
# MAGIC     .orderBy('DATE', '_rownum_DATE')
# MAGIC
# MAGIC   # initialise
# MAGIC   _df_master = []
# MAGIC   _df_washedout = []
# MAGIC   _df_working = df
# MAGIC   _counter_working = _df_working.count()
# MAGIC   print(f'{_counter_working:,} events in total initially'); print()
# MAGIC
# MAGIC   # iterate through
# MAGIC   i = 0
# MAGIC   while _counter_working > 0:
# MAGIC     i += 1
# MAGIC     
# MAGIC     print('---------------------------------------------------------------------------------')
# MAGIC     print(f'iteration = {i}') 
# MAGIC     print('---------------------------------------------------------------------------------')
# MAGIC     # calculate row numbers, differences and flag
# MAGIC     _df_working = (
# MAGIC       _df_working
# MAGIC       .withColumn('_rownum_DATE', f.row_number().over(_win_DATE))
# MAGIC       .withColumn('_rownum', f.row_number().over(_win))
# MAGIC       .withColumn('_diff', f.datediff(f.col('DATE'), f.lag(f.col('DATE'), 1).over(_win)))
# MAGIC       .withColumn('_diff_cumsum', f.sum(f.col('_diff')).over(_win))
# MAGIC       .withColumn('_diff_cumsum_flag', f.when(f.col('_rownum') == 1, f.lit('0_first')).when(f.col('_diff_cumsum') > days, '2_gt_washout').otherwise('1_le_washout'))
# MAGIC     )
# MAGIC
# MAGIC     # calculate maximum row number
# MAGIC     _rownum_max = _df_working.agg(f.max(f.col('_rownum'))).collect()[0][0]
# MAGIC
# MAGIC     # print number of records and maximum row number for this iteration
# MAGIC     # the latter provides an idea of expected number of subsequent iterations
# MAGIC     print(f'{_counter_working:,} events in total (_rownum_max per person_id and name = {_rownum_max})'); print()
# MAGIC
# MAGIC     # tabulate of records identified as within washout by name
# MAGIC     tmpt = tab(_df_working, 'name', '_diff_cumsum_flag'); print()
# MAGIC
# MAGIC     # output first row for this iteration to the master dataframe
# MAGIC     _df_out = (
# MAGIC       _df_working
# MAGIC       .where(f.col('_rownum') == 1)
# MAGIC       .drop('_rownum_DATE', '_rownum', '_diff', '_diff_cumsum', '_diff_cumsum_flag')
# MAGIC     )
# MAGIC     _counter_firstevents = _df_out.count()
# MAGIC     if(i == 1): 
# MAGIC       _df_master = _df_out
# MAGIC     else:
# MAGIC       _df_master = (
# MAGIC         _df_master
# MAGIC         .unionByName(_df_out)
# MAGIC       )
# MAGIC
# MAGIC     # remove the first row and rows within the washout period from the working dataframe (for the next iteration)
# MAGIC     # remove the first row
# MAGIC     _df_working = (
# MAGIC       _df_working
# MAGIC       .where(f.col('_rownum') != 1)
# MAGIC     )
# MAGIC     print(f'{_counter_firstevents:,} events stored for being the first event per person_id and name of iteration {i}')
# MAGIC
# MAGIC     # count the rows within the washout period before removing below
# MAGIC     _df_washedout = (
# MAGIC       _df_working
# MAGIC       .where(f.col('_diff_cumsum') <= days)
# MAGIC     )
# MAGIC     _counter_washedout = _df_washedout.count()
# MAGIC     print(f'{_counter_washedout:,} events excluded for being within {days} days of the first event per person_id and name of iteration {i}'); print()
# MAGIC
# MAGIC     # remove the rows within the washout period
# MAGIC     _df_working = (
# MAGIC       _df_working\
# MAGIC       .where(f.col('_diff_cumsum') > days)
# MAGIC     )
# MAGIC     _counter_working = _df_working.count()
# MAGIC
# MAGIC
# MAGIC   print('---------------------------------------------------------------------------------')
# MAGIC   print(f'check') 
# MAGIC   print('---------------------------------------------------------------------------------')      
# MAGIC   # check that differences between events are now all greater than the washout period
# MAGIC   
# MAGIC   # calculate row numbers, differences  
# MAGIC   _df_tmp = (
# MAGIC     _df_master
# MAGIC     .withColumn('_rownum_DATE', f.row_number().over(_win_DATE))
# MAGIC     .withColumn('_rownum', f.row_number().over(_win))
# MAGIC     .withColumn('_diff', f.datediff(f.col('DATE'), f.lag(f.col('DATE'), 1).over(_win)))
# MAGIC   )
# MAGIC   
# MAGIC   # check
# MAGIC   tmpt = tabstat(_df_tmp, '_diff', byvar='name'); print()
# MAGIC   _diff_min = _df_tmp.agg(f.min(f.col('_diff'))).collect()[0][0]
# MAGIC   assert _diff_min > days, '# # # # something went wrong - differences remain that are still less than the washout period # # # #'  
# MAGIC   print(f'differences between events per person_id and name > {days} days is satisfied')
# MAGIC   
# MAGIC   return _df_master

# COMMAND ----------

# MAGIC %md # Save table
# MAGIC Function to save tables to the dsa database

# COMMAND ----------

# def save_table(df, out_name:str, save_previous=True, data_base:str=f'{DATABASE_NAME}'):
  
#   # assert that df is a dataframe
#   assert isinstance(df, f.DataFrame), 'df must be of type dataframe' #isinstance(df, pd.DataFrame) | 
#   # if a pandas df then convert to spark
#   #if(isinstance(df, pd.DataFrame)):
#     #df = (spark.createDataFrame(df))
  
#   # save name check
#   if(any(char.isupper() for char in out_name)): 
#     print(f'Warning: {out_name} converted to lowercase for saving')
#     out_name = out_name.lower()
#     print('out_name: ' + out_name)
#     print('')
  
#   # df name
#   df_name = [x for x in globals() if globals()[x] is df][0]
  
#   # ------------------------------------------------------------------------------------------------
#   # save previous version for comparison purposes
#   if(save_previous):
#     tmpt = (
#       spark.sql(f"""SHOW TABLES FROM {data_base}""")
#       .select('tableName')
#       .where(f.col('tableName') == out_name)
#       .collect()
#     )
#     if(len(tmpt)>0):
#       # save with production date appended
#       _datetimenow = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
#       out_name_pre = f'{out_name}_pre{_datetimenow}'.lower()
#       print(f'saving (previous version):')
#       print(f'  {out_name}')
#       print(f'  as')
#       print(f'  {out_name_pre}')
#       spark.table(f'{data_base}.{out_name}').write.mode('overwrite').saveAsTable(f'{data_base}.{out_name_pre}')
#       #spark.sql(f'ALTER TABLE {data_base}.{out_name_pre} OWNER TO {data_base}')
#       print('saved')
#       print('') 
#     else:
#       print(f'Warning: no previous version of {out_name} found')
#       print('')
#   # ------------------------------------------------------------------------------------------------  
  
#   # save new version
#   print(f'saving:')
#   print(f'  {df_name}')
#   print(f'  as')
#   print(f'  {out_name}')
#   df.write.mode('overwrite').option("overwriteSchema", "True").saveAsTable(f'{data_base}.{out_name}')
#   #spark.sql(f'ALTER TABLE {data_base}.{out_name} OWNER TO {data_base}')
#   print('saved')

# COMMAND ----------

# MAGIC %md # Extract batch from archive
# MAGIC Function to select the most recent batch of a dataset 

# COMMAND ----------

# MAGIC %skip
# MAGIC # Updated function that compares the number of rows expected (the number that were found when running the parameters notebook in full) against the number of rows observed (the number that were found when extracting the data from the archive in a subsequent notebook). This would alert us to the number of rows being changed in the archive tables, which the data wranglers control.
# MAGIC
# MAGIC # function to extract the batch corresponding to the pre-defined archived_on date - will be used in subsequent notebooks
# MAGIC
# MAGIC from pyspark.sql import DataFrame
# MAGIC def extract_batch_from_archive(_df_datasets: DataFrame, _dataset: str):
# MAGIC   
# MAGIC   # get row from df_archive_tables corresponding to the specified dataset
# MAGIC   _row = _df_datasets[_df_datasets['dataset'] == _dataset]
# MAGIC   
# MAGIC   # check one row only
# MAGIC   assert _row.shape[0] != 0, f"dataset = {_dataset} not found in _df_datasets (datasets = {_df_datasets['dataset'].tolist()})"
# MAGIC   assert _row.shape[0] == 1, f"dataset = {_dataset} has >1 row in _df_datasets"
# MAGIC   
# MAGIC   # create path and extract archived on
# MAGIC   _row = _row.iloc[0]
# MAGIC   _path = _row['database'] + '.' + _row['table']  
# MAGIC   _archived_on = _row['archived_on']
# MAGIC   _n_rows_expected = _row['n']  
# MAGIC   print(_path + ' (archived_on = ' + _archived_on + ', n_rows_expected = ' + _n_rows_expected + ')')
# MAGIC   
# MAGIC   # check path exists # commented out for runtime
# MAGIC #   _tmp_exists = spark.sql(f"SHOW TABLES FROM {_row['database']}")\
# MAGIC #     .where(f.col('tableName') == _row['table'])\
# MAGIC #     .count()
# MAGIC #   assert _tmp_exists == 1, f"path = {_path} not found"
# MAGIC
# MAGIC   # extract batch
# MAGIC   _tmp = spark.table(_path)\
# MAGIC     .where(f.col('archived_on') == _archived_on)  
# MAGIC   
# MAGIC   # check number of records returned
# MAGIC   _n_rows_observed = _tmp.count()
# MAGIC   print(f'  n_rows_observed = {_n_rows_observed:,}')
# MAGIC   assert _n_rows_observed > 0, f"_n_rows_observed == 0"
# MAGIC   assert f'{_n_rows_observed:,}' == _n_rows_expected, f"_n_rows_observed != _n_rows_expected ({_n_rows_observed:,} != {_n_rows_expected})"
# MAGIC
# MAGIC   # return dataframe
# MAGIC   return _tmp

# COMMAND ----------

# MAGIC %md # Union list 
# MAGIC Function to join multiple Python lists (and remove duplicate values)

# COMMAND ----------

# MAGIC %skip
# MAGIC def union_list(spark, *lists):
# MAGIC     # Create RDDs from the input lists
# MAGIC     rdds = [spark.sparkContext.parallelize(lst) for lst in lists]
# MAGIC     
# MAGIC     # Union all RDDs
# MAGIC     union_rdd = rdds[0].union(*rdds[1:])
# MAGIC     
# MAGIC     # Remove duplicates
# MAGIC     distinct_rdd = union_rdd.distinct()
# MAGIC     
# MAGIC     # Collect the result back to a list
# MAGIC     result = distinct_rdd.collect()
# MAGIC     
# MAGIC     return result

# COMMAND ----------

# MAGIC %md
# MAGIC # Load data

# COMMAND ----------

# MAGIC %skip
# MAGIC # Function to load data
# MAGIC def load(db_name:str, table_name:str, db_type:str, archive_date:str=None):
# MAGIC     if db_type == 'live':
# MAGIC         table = spark.table(f'{db_name}.{table_name}')
# MAGIC     elif db_type == 'archive':
# MAGIC         table = spark.table(f'{db_name}.{table_name}_archive').where(f.col('archived_on') == archive_date)
# MAGIC     elif db_type == 'ccu005_04':
# MAGIC         table = spark.table(f'{db_name}.{table_name}')
# MAGIC    # Print name of table and date of archive
# MAGIC     print(f'{db_name}.{table_name}_archive (archived_on = {archive_date})')
# MAGIC     # Check number of records returned
# MAGIC     table_records = table.count()
# MAGIC     print(f'{table_records:,} records')
# MAGIC     assert table_records > 0, f'number of records == 0'
# MAGIC     return(table)

# COMMAND ----------

# MAGIC %md
# MAGIC # Select NHFA columns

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

# MAGIC %md
# MAGIC # Define HF subtypes

# COMMAND ----------

# import pyspark.sql.functions as f
# import pyspark.sql.types as t
# import re

# from pyspark.sql.window import Window

# def define_hf_subtypes(data, add_v5_only=True, qc_passed=True):
    
#     # Rename columns so function is less verbose
#     data = data.withColumnRenamed("hf_diag_nicor", "di") \
#                .withColumnRenamed("echo_mri_cag_result_12m", "ec") \
#                .withColumnRenamed("lvef_most_recent", "lv") \
#                .withColumnRenamed("version", "ver")

#     # Define categories
#     ref = "hfref"
#     mef = "hfmref"
#     pef = "hfpef"
#     uns = "unspecified"

#     # Define row number for each patient
#     window = (Window
#           .partitionBy("subject_id")
#           .orderBy(f.asc_nulls_last("admission_date")))
         
#     data = data.withColumn("row", f.row_number().over(window))

#      # Define first classification level (easiest to define first)
#     data = data.withColumn("hf1", 
#                        f.when(f.col("lv").rlike("<=35%"), ref)
#                                  .when(f.col("lv").rlike(">35% and <=40%"), ref)
#                                  .when(f.col("lv").rlike(">40% and <50%"), pef)
#                                  .when(f.col("lv").rlike(">=50%"), pef)
#                                  .when(f.col("ec").rlike("lv systolic dy"), ref)
#                                  .when(f.col("ec").rlike("diastolic dysf"), pef)
#                                  .when((f.col("di") == "yes") & (f.col("ec").rlike("^normal$")), pef)
#                                  .when((f.col("di") == "yes") & (~(f.col("ec").rlike("lv systolic dy|^no echo$|^other$|^unkno")) | (f.col("ec").isNull())), pef)
#                                  # RF addition (delete if it breaks function) -----
#                                  .when(((f.col("di").isNull()) | (f.col("di") == "no")) & (f.col("ec").rlike("^lv hypertrophy$")), pef)
#                                  # ------------------------------------------------
#                                  .when(((f.col("di").isNull()) | (f.col("di") == "no")) & (f.col("ec").rlike("41% - 49%")), pef)
#                                  .otherwise(f.lit(None)))

#     # Define second classification level
#     data = data.withColumn("hf2", 
#                        f.when((f.col("hf1").isNull()) & (f.col("row") == 1) & (f.col("ec").rlike("^no echo$|^other$|^unkno") & ~(f.col("admission_date").isNull())), uns)
#                                  .when((f.col("hf1").isNull()) & (f.col("row") != 1) & ~(f.col("ec").isNull() | f.col("ec").rlike("^no echo$|^unko")) &
#                                        ((f.lag("hf1").over(window) == pef) | (f.lag("hf1", 2).over(window) == pef) |
#                                         (f.lag("hf1", 3).over(window) == pef)) & (~(f.col("ec").rlike("systolic dysfun|^unkno")) | (f.col("ec").isNull())), pef)
#                                  .otherwise(f.col("hf1")))

#     data = data.withColumn("hf2", f.when(f.col("hf2").isNull(), f.col("hf1")).otherwise(f.col("hf2")))
    
#     # Define third classification level
#     data = data.withColumn("hf3", 
#                            f.when((f.isnull(data["hf2"])) & (data["row"] == 1) & (data["di"] == "yes") & (~(data["ec"].rlike("systolic dysfun")) | (f.col("ec").isNull())), pef)
#                            .when((f.isnull(data["hf2"])) & (data["row"] == 2) & (data["di"] == "no") & (data["ec"].rlike("^normal$")) &
#                                 ~(f.isnull(f.lag(data["hf2"]).over(window))) & (f.lag(data["di"]).over(window) == "yes"), pef)                       
#                           .when((f.isnull(data["hf2"])) & (data["admission_date"] != f.lag(data["admission_date"]).over(window)) &
#                                 ((f.lag(data["hf2"]).over(window) == pef) | (f.lag(data["hf2"], 2).over(window) == pef)) &
#                                 (f.lead(data["hf2"]).over(window) == pef) & data["ec"].rlike("^no echo$|^other$"), pef)
#                           .when((f.isnull(data["hf2"])) & (data["row"] == 2) & (data["admission_date"] == f.lag(data["admission_date"]).over(window)) &
#                                 (f.isnull(data["ec"]) | data["ec"].rlike("^unkno|^no echo$")), f.lag(data["hf2"]).over(window))
#                           .when((f.isnull(data["hf2"])) & (data["row"] != 1) & (data["di"] == "no") & (data["ec"].rlike("^no echo$")), uns)
#                           .when((f.isnull(data["hf2"])) & (data["row"] == 1) & f.isnull(data["ec"]) & f.isnull(data["lv"]), uns)                       
#                           .when((f.isnull(data["hf2"])) & (data["admission_date"] != f.lag(data["admission_date"]).over(window)) &
#                                 ~((f.lag(data["hf2"]).over(window) == pef)  & (f.lead(data["hf2"]).over(window) == pef)) &
#                                 data["ec"].rlike("^no echo$|^other$"), uns)                       
#                           .otherwise(None))

#     data = data.withColumn("hf3", f.when(f.isnull(data["hf3"]), data["hf2"]).otherwise(data["hf3"]))

#     # Define fourth classification level
#     data = data.withColumn("hf4", 
#                            f.when((f.isnull(data["hf3"])) & (data["di"] == "no") & (~(data["ec"].rlike("systolic dysfun")) | (f.col("ec").isNull())), uns)
#                           .when((f.isnull(data["hf3"])) & f.isnull(data["ec"]), uns)
#                           .otherwise(None))

#     data = data.withColumn("hf4", f.when(f.isnull(data["hf4"]), data["hf3"]).otherwise(data["hf4"]))
    
#     # Define fifth classification level
#     data = data.withColumn("hf5", 
#                            f.when((f.isnull(data["hf4"])) & (data["admission_date"] != f.lag(data["admission_date"]).over(window)) &
#                                 (f.lag(data["hf4"]).over(window) == pef) & (f.lead(data["hf4"]).over(window) == pef) &
#                                 data["ec"].rlike("^no echo$|^other$"), pef)
#                           .when((f.isnull(data["hf4"])) & (f.isnull(data["di"])) &
#                                 data["ec"].rlike("^unkno|^no echo$|^normal$|^other|^increased left|" +
#                                                  "^valve dis|^lv hypertroph|^cor pulmon"), uns)
#                           .when((f.isnull(data["hf4"])) & (data["di"] == "yes") & data["ec"].rlike("^unknown$"), uns) # is this line superfluous?
#                           .when((f.isnull(data["hf4"])) & (data["di"] == "yes") & data["ec"].rlike("^unknown$|^no echo$|^other$"), uns)
#                           .otherwise(None))

#     data = data.withColumn("hf5", f.when(f.isnull(data["hf5"]), data["hf4"]).otherwise(data["hf5"]))
    
#     # Create version five only column
#     if add_v5_only:
#         data = data.withColumn("hf_v5", f.when((data["ver"] == "v5") & data["lv"].rlike("<=35%"), ref)
#                                 .when((data["ver"] == "v5") & data["lv"].rlike(">35% and <=40%"), ref)
#                                 .when((data["ver"] == "v5") & data["lv"].rlike(">40% and <50%"),  mef)
#                                 .when((data["ver"] == "v5") & ((f.isnull(data["di"])) | (data["di"] == "no")) &
#                                       data["ec"].rlike("^41% - 49%"), mef)
#                                 .when((data["ver"] == "v5") & data["lv"].rlike(">=50%"), pef)
#                                 .when((data["ver"] == "v5") & data["ec"].rlike("lv systolic dy"),
#                                       ref)
#                                 .when((data["ver"] == "v5") & data["ec"].rlike("diastolic dysf"),
#                                       pef)
#                                 .when((data["ver"] == "v5") & (data["di"] == "yes") &
#                                       data["ec"].rlike("^normal$"), pef)
#                                 .when((data["ver"] == "v5") & (data["di"] == "yes") &
#                                       (~(data["ec"].rlike("lv systolic dy|^no echo$|^other$|^unkno")) | (f.col("ec").isNull())),
#                                       pef)
#                                 .otherwise(None))

#     data = data.withColumn("hf_v5", 
#                                f.when((data["ver"] == "v5") & (~f.isnull(data["hf_v5"])), data["hf_v5"])
#                                .when((data["ver"] == "v5") & f.isnull(data["hf_v5"]), data["hf5"])
#                                .otherwise(data["hf_v5"]))

    
#     # tidy columns
#     if qc_passed:
#         data = data.drop("hf1", "hf2", "hf3", "hf4", "row")
    
#         data = data.withColumnRenamed("di", "hf_diag_nicor") \
#            .withColumnRenamed("ec", "echo_mri_cag_result_12m") \
#            .withColumnRenamed("lv", "lvef_most_recent") \
#            .withColumnRenamed("hf5", "hf_subtype") \
#            .withColumnRenamed("hf_v5", "hf_subtype_v5") \
#            .withColumnRenamed("ver", "version")
    
#     return data

# COMMAND ----------

# MAGIC %md 
# MAGIC # Define HF subtypes v2

# COMMAND ----------

import pyspark.sql.functions as f
import pyspark.sql.types as t
import re

from pyspark.sql.window import Window



def define_hf_subtypes(data, add_v5_only=True, qc_passed=True):
    
    # Rename columns so function is less verbose
    data = data.withColumnRenamed("hf_diag_nicor", "di") \
               .withColumnRenamed("echo_mri_cag_result_12m", "ec") \
               .withColumnRenamed("lvef_most_recent", "lv") \
               .withColumnRenamed("version", "ver")

    # Define categories
    ref = "hfref"
    mef = "hfmref"
    pef = "hfpef"
    uns = "unspecified"

    # Define row number for each patient
    window = (Window
          .partitionBy("subject_id")
          .orderBy(f.asc_nulls_last("admission_date")))
         
    data = data.withColumn("row", f.row_number().over(window))

     # Define first classification level (easiest to define first)
    data = data.withColumn("hf1", 
                       f.when(f.col("lv").rlike("<=35%"), ref)
                                 .when(f.col("lv").rlike(">35% and <=40%"), ref)
                                 .when((f.col("lv").rlike(">40% and <50%")) & (f.col("ec").rlike("significant lv systolic dysfunction")), ref)
                                 .when((f.col("lv").rlike(">40% and <50%")) & (~(f.col("ec").rlike("significant lv systolic dy")) | (f.col("ec").isNull())), pef)
                                 .when(f.col("lv").rlike(">=50%"), pef)
                                 .when(f.col("ec").rlike("lv systolic dy"), ref)
                                 .when(f.col("ec").rlike("diastolic dysf"), pef)
                                 .when((f.col("di") == "yes") & (f.col("ec").rlike("^normal$")), pef)
                                 .when((f.col("di") == "yes") & (~(f.col("ec").rlike("lv systolic dy|^no echo$|^other$|^unkno")) | (f.col("ec").isNull())), pef)
                                 # RF addition (delete if it breaks function) -----
                                 .when(((f.col("di").isNull()) | (f.col("di") == "no")) & (f.col("ec").rlike("^lv hypertrophy$")), pef)
                                 # ------------------------------------------------
                                 .when(((f.col("di").isNull()) | (f.col("di") == "no")) & (f.col("ec").rlike("41% - 49%")), pef)
                                 .otherwise(f.lit(None)))

    # Define second classification level
    data = data.withColumn("hf2", 
                       f.when((f.col("hf1").isNull()) & (f.col("row") == 1) & (f.col("ec").rlike("^no echo$|^other$|^unkno") & ~(f.col("admission_date").isNull())), uns)
                                 .when((f.col("hf1").isNull()) & (f.col("row") != 1) & ~(f.col("ec").isNull() | f.col("ec").rlike("^no echo$|^unko")) &
                                       ((f.lag("hf1").over(window) == pef) | (f.lag("hf1", 2).over(window) == pef) |
                                        (f.lag("hf1", 3).over(window) == pef)) & (~(f.col("ec").rlike("systolic dysfun|^unkno")) | (f.col("ec").isNull())), pef)
                                 .otherwise(f.col("hf1")))

    data = data.withColumn("hf2", f.when(f.col("hf2").isNull(), f.col("hf1")).otherwise(f.col("hf2")))
    
    # Define third classification level
    data = data.withColumn("hf3", 
                           f.when((f.isnull(data["hf2"])) & (data["row"] == 1) & (data["di"] == "yes") & (~(data["ec"].rlike("systolic dysfun")) | (f.col("ec").isNull())), pef)
                           .when((f.isnull(data["hf2"])) & (data["row"] == 2) & (data["di"] == "no") & (data["ec"].rlike("^normal$")) &
                                ~(f.isnull(f.lag(data["hf2"]).over(window))) & (f.lag(data["di"]).over(window) == "yes"), pef)                       
                          .when((f.isnull(data["hf2"])) & (data["admission_date"] != f.lag(data["admission_date"]).over(window)) &
                                ((f.lag(data["hf2"]).over(window) == pef) | (f.lag(data["hf2"], 2).over(window) == pef)) &
                                (f.lead(data["hf2"]).over(window) == pef) & data["ec"].rlike("^no echo$|^other$"), pef)
                          .when((f.isnull(data["hf2"])) & (data["row"] == 2) & (data["admission_date"] == f.lag(data["admission_date"]).over(window)) &
                                (f.isnull(data["ec"]) | data["ec"].rlike("^unkno|^no echo$")), f.lag(data["hf2"]).over(window))
                          .when((f.isnull(data["hf2"])) & (data["row"] != 1) & (data["di"] == "no") & (data["ec"].rlike("^no echo$")), uns)
                          .when((f.isnull(data["hf2"])) & (data["row"] == 1) & f.isnull(data["ec"]) & f.isnull(data["lv"]), uns)                       
                          .when((f.isnull(data["hf2"])) & (data["admission_date"] != f.lag(data["admission_date"]).over(window)) &
                                ~((f.lag(data["hf2"]).over(window) == pef)  & (f.lead(data["hf2"]).over(window) == pef)) &
                                data["ec"].rlike("^no echo$|^other$"), uns)                       
                          .otherwise(None))

    data = data.withColumn("hf3", f.when(f.isnull(data["hf3"]), data["hf2"]).otherwise(data["hf3"]))

    # Define fourth classification level
    data = data.withColumn("hf4", 
                           f.when((f.isnull(data["hf3"])) & (data["di"] == "no") & (~(data["ec"].rlike("systolic dysfun")) | (f.col("ec").isNull())), uns)
                          .when((f.isnull(data["hf3"])) & f.isnull(data["ec"]), uns)
                          .otherwise(None))

    data = data.withColumn("hf4", f.when(f.isnull(data["hf4"]), data["hf3"]).otherwise(data["hf4"]))
    
    # Define fifth classification level
    data = data.withColumn("hf5", 
                           f.when((f.isnull(data["hf4"])) & (data["admission_date"] != f.lag(data["admission_date"]).over(window)) &
                                (f.lag(data["hf4"]).over(window) == pef) & (f.lead(data["hf4"]).over(window) == pef) &
                                data["ec"].rlike("^no echo$|^other$"), pef)
                          .when((f.isnull(data["hf4"])) & (f.isnull(data["di"])) &
                                data["ec"].rlike("^unkno|^no echo$|^normal$|^other|^increased left|" +
                                                 "^valve dis|^lv hypertroph|^cor pulmon"), uns)
                          .when((f.isnull(data["hf4"])) & (data["di"] == "yes") & data["ec"].rlike("^unknown$"), uns) # is this line superfluous?
                          .when((f.isnull(data["hf4"])) & (data["di"] == "yes") & data["ec"].rlike("^unknown$|^no echo$|^other$"), uns)
                          .otherwise(None))

    data = data.withColumn("hf5", f.when(f.isnull(data["hf5"]), data["hf4"]).otherwise(data["hf5"]))
    
    # Create version five only column
    if add_v5_only:
        data = data.withColumn("hf_v5", f.when((data["ver"] == "v5") & data["lv"].rlike("<=35%"), ref)
                                .when((data["ver"] == "v5") & data["lv"].rlike(">35% and <=40%"), ref)
                                .when((data["ver"] == "v5") & data["lv"].rlike(">40% and <50%"),  mef)
                                .when((data["ver"] == "v5") & ((f.isnull(data["di"])) | (data["di"] == "no")) &
                                      data["ec"].rlike("^41% - 49%"), mef)
                                .when((data["ver"] == "v5") & data["lv"].rlike(">=50%"), pef)
                                .when((data["ver"] == "v5") & data["ec"].rlike("lv systolic dy"),
                                      ref)
                                .when((data["ver"] == "v5") & data["ec"].rlike("diastolic dysf"),
                                      pef)
                                .when((data["ver"] == "v5") & (data["di"] == "yes") &
                                      data["ec"].rlike("^normal$"), pef)
                                .when((data["ver"] == "v5") & (data["di"] == "yes") &
                                      (~(data["ec"].rlike("lv systolic dy|^no echo$|^other$|^unkno")) | (f.col("ec").isNull())),
                                      pef)
                                .otherwise(None))

    data = data.withColumn("hf_v5", 
                               f.when((data["ver"] == "v5") & (~f.isnull(data["hf_v5"])), data["hf_v5"])
                               .when((data["ver"] == "v5") & f.isnull(data["hf_v5"]), data["hf5"])
                               .otherwise(data["hf_v5"]))

    
    # tidy columns
    if qc_passed:
        data = data.drop("hf1", "hf2", "hf3", "hf4", "row")
    
        data = data.withColumnRenamed("di", "hf_diag_nicor") \
           .withColumnRenamed("ec", "echo_mri_cag_result_12m") \
           .withColumnRenamed("lv", "lvef_most_recent") \
           .withColumnRenamed("hf5", "hf_subtype") \
           .withColumnRenamed("hf_v5", "hf_subtype_v5") \
           .withColumnRenamed("ver", "version")
    
    return data

# COMMAND ----------

# MAGIC %md
# MAGIC # Codelist match

# COMMAND ----------

def codelist_match(_dict, _name_prefix, _last_event=0, broadcast:int = 0):

  print('--------------------------------------------------------------------------------------', flush=True)
  print('codelist_match', flush=True)
  print('--------------------------------------------------------------------------------------', flush=True)
  print(f'_name_prefix = {_name_prefix}'); print()
  
  # initialise
  _dict_codelist = {}
  _dict_codematch = {}
  
  # loop over data sources
  for i, key in enumerate(_dict):
    # extract elements from the dictionary entry 
    # (dataset, codelist, ordering [in the event of tied matches on date from different sources])
    _data = _dict[key][0]
    _codelist = _dict[key][1]
    _order = _dict[key][2]
    print(i, key, _data, _codelist, _order)

    # get codelist
    _tmp_codelist = globals()[_codelist]\
      .select(['code', 'name'])
    
    # ------------------------------------------------------------------------------------
    # match the dataset and codelist
    # ------------------------------------------------------------------------------------
    print(f'  codelist match')
    if(broadcast == 0):
      # without broadcast
      _tmp_codematch = globals()[_data]\
        .join(_tmp_codelist, on='code', how='inner')
    elif(broadcast == 1):
      # with broadcast
      _tmp_codematch = globals()[_data]\
        .join(f.broadcast(_tmp_codelist), on='code', how='inner')
    else: 
      raise ValueError(f"'broadcast' should take values: 0 or 1. The value provided was {broadcast}") 
    
    # add source and order
    _tmp_codematch = _tmp_codematch\
      .withColumn('source', f.lit(key))\
      .withColumn('sourcen', f.lit(_order))
    
    # store the results
    _dict_codelist[key] = _tmp_codelist
    _dict_codematch[key] = _tmp_codematch
  
  # append
  print(f'\nappend codelist matches from different sources/terminologies')
  # _codelist_all = reduce(DataFrame.unionByName, _dict_codelist.values())  
  # _codematch_all = reduce(DataFrame.unionByName, _dict_codematch.values()) 
  # _dict_codematch['all'] = _codematch_all
  _codelist_all = None
  for df in _dict_codelist.values():
      if _codelist_all is None:
          _codelist_all = df
      else:
           _codelist_all = _codelist_all.unionByName(df)
    
  _codematch_all = None
  for df in _dict_codematch.values():
      if _codematch_all is None:
          _codematch_all = df
      else:
          _codematch_all = _codematch_all.unionByName(df)
  
  _dict_codematch['all'] = _codematch_all
  # ------------------------------------------------------------------------------------
  # first/last event of each name
  # ------------------------------------------------------------------------------------
  if(_last_event == 1):
    print(f'filter to LAST event')
    _win = Window\
      .partitionBy(['PERSON_ID', 'name'])\
      .orderBy(f.desc('DATE'), 'sourcen', 'code')      
  else:
    print(f'filter to 1st event')
    _win = Window\
      .partitionBy(['PERSON_ID', 'name'])\
      .orderBy('DATE', 'sourcen', 'code')  
  
  # filter
  _codematch_1st = _codematch_all\
    .withColumn('_rownum', f.row_number().over(_win))\
    .where(f.col('_rownum') == 1)\
    .select('PERSON_ID', 'CENSOR_DATE_START', 'CENSOR_DATE_END', 'DATE', 'name', 'source', 'code')\
    .orderBy('PERSON_ID', 'DATE', 'name')

  # ------------------------------------------------------------------------------------
  # identify ties by source for first event of each name
  # ------------------------------------------------------------------------------------
  print(f'identify ties from sources/terminologies for first (/last) event')
  
  _codematch_1st_tie_source = _codematch_all\
    .withColumn('_tie', f.dense_rank().over(_win))\
    .where(f.col('_tie') == 1)\
    .groupBy('PERSON_ID', 'name')\
    .agg(\
      f.countDistinct(f.col('source')).alias(f'_n_distinct_source')\
      , f.countDistinct(f.when(f.col('source').isNull(), 1)).alias(f'_null_source')\
      , f.sort_array(f.collect_set(f.col('source'))).alias('_tie_source_list')\
    )\
    .withColumn('_tie_source', f.when((f.col('_n_distinct_source') + f.col(f'_null_source')) > 1, 1).otherwise(0))\
    .select('PERSON_ID', 'name', '_tie_source', '_tie_source_list')
  
  _codematch_1st = _codematch_1st\
    .join(_codematch_1st_tie_source, on=['PERSON_ID', 'name'], how='left')

  # ------------------------------------------------------------------------------------
  # reshape
  # ------------------------------------------------------------------------------------
  print(f'reshape long to wide')
  
  # join codelist names before reshape to ensure all covariates are created (when no code matches are found)
  _codelist_all = _codelist_all\
    .select('name')\
    .distinct() 

  # reshape long to wide  
  _codematch_1st_wide = _codematch_1st\
    .drop('code')\
    .join(_codelist_all, on='name', how='outer')\
    .withColumn('name', f.concat(f.lit(f'{_name_prefix}'), f.lower(f.col('name'))))\
    .groupBy('PERSON_ID', 'CENSOR_DATE_START', 'CENSOR_DATE_END')\
    .pivot('name')\
    .agg(f.first('DATE'))\
    .where(f.col('PERSON_ID').isNotNull())\
    .orderBy('PERSON_ID')  
    
  # add flag and date columns
  print(f'add flag and date')
  vlist = []
  for i, v in enumerate([col for col in list(_codematch_1st_wide.columns) if re.match(f'^{_name_prefix}', col)]):
    print(' ' , i, v)
    _codematch_1st_wide = _codematch_1st_wide\
      .withColumnRenamed(v, v + '_date')\
      .withColumn(v + '_flag', f.when(f.col(v + '_date').isNotNull(), 1))
    vlist = vlist + [v + '_flag', v + '_date']
  _codematch_1st_wide = _codematch_1st_wide\
    .select(['PERSON_ID', 'CENSOR_DATE_START', 'CENSOR_DATE_END'] + vlist)    
    
  return _dict_codematch, _codematch_1st, _codematch_1st_wide
