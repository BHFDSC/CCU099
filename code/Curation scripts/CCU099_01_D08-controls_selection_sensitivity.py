# Databricks notebook source
# MAGIC %md # CCU099_01-D09b-controls_selection

# COMMAND ----------

# Tom Bolton

# based on John's two starter notebooks:
#   Control selection process example - new methodology
#   Control selection process example - old methodology


# EXPLORATION of
#   medium sized dataframe of cases (~500K)
#   large sized dataframe of controls (~65M)

# COMMAND ----------

# MAGIC %md # Setup

# COMMAND ----------

#spark.sql('CLEAR CACHE')

# COMMAND ----------

import pyspark.sql.functions as f
import pyspark.sql.types as t
from pyspark.sql import Window

from functools import reduce

#import databricks.koalas as ks
import pandas as pd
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

from pyspark.sql import functions as f, DataFrame
from pyspark.sql.window import Window
from functions import load_table, save_table, read_csv_file
from functools import reduce

# COMMAND ----------

# MAGIC %run "/Shared/SHDS/common/functions"

# COMMAND ----------

# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

# MAGIC %md # 0 Parameters

# COMMAND ----------

# MAGIC %run ./CCU099_01_parameters

# COMMAND ----------

# define number of controls required per case
controls_per_case = 1 # needed in loop

# define matching variables
match_vars = ['sex', 'age_grp_index', 'region']

# stage 2 threshold for the ratio of potential controls to cases
# ratio_threshold = 20 # experiment with different numbers (eg: change to 40 or 60). NB: any future reference to ratio_threshold should use this parameter (instead of hardcoding the value)
ratio_threshold = 20

# COMMAND ----------

# MAGIC %md # 1 Data

# COMMAND ----------



# COMMAND ----------

# load previously matched cases

matched_cohort = load_table('cohort_matched')
cohort = load_table('cohort_filtered_sens')

count_var(cohort, 'person_id')

matched = (
  matched_cohort
  .select('person_id', 'control_person_id', 'case2018', 'case2019', 'matched')
  .withColumnRenamed("control_person_id", "sens_control_person_id"))

#Create a flag for each active case and control to denote if in sensitivity
sensitivity = (
  cohort
  .select('person_id')
  .withColumn("sensitivity", f.lit("sensitivity"))
)

in_sens = (
  matched
  .join(sensitivity,
        on = "person_id",
        how = "inner")
  .withColumn("status", f.when(f.col("matched")=="matchedcontrol", "originalmatchedcontrol").otherwise(
    f.when(f.col("matched")=="matchedcase", "originalmatchedcase").otherwise(
    "originalunmatchedcase")))
)

#Check if controls are there
controlsinsens = (
  in_sens
  .filter(f.col("status")=="originalmatchedcontrol")
  .select("person_id", 'case2018')
  .filter(f.col("case2018")==0)
  .withColumn("sensControl", f.lit("controls in sens"))
  .withColumnRenamed("person_id", "sens_control_person_id")
)

matchedinsens = (
  in_sens
   .filter(((f.col("status")=="originalmatchedcase")|(f.col("status")=="originalunmatchedcase" )) & (f.col("case2018")==1))
   .join(controlsinsens, 
        on = "sens_control_person_id",
        how = "left"
        )
)

#If control isn't in sensitivity then drop it
matchedinsens = (
  matchedinsens
  .filter(f.col("sensControl").isNotNull())
)  

matchedcase = (
  matchedinsens
  .select("person_id", "sens_control_person_id")
  .withColumn("case", f.lit("originalmatchedcase"))
)

matchedcontrol = (
  matchedinsens
  .select("sens_control_person_id")
  .withColumn("control", f.lit("originalmatchedcontrol"))
  .withColumnRenamed("sens_control_person_id", "person_id")
)

# If already matched remove them from cohort_filtered

cohort_filtered = (
  cohort
    .join(matchedcase,
        on = "person_id",
        how = "left"
        )
  .join(matchedcontrol,
        on = "person_id",
        how = "left"
        )
  .filter((f.col("case").isNull()) & (f.col("control").isNull())) 
  .drop('case', 'control')
)

count_var(cohort_filtered, 'person_id')



#If already matched then flag in main matched cohort 
matched_cohort = (
  matched_cohort
  .join(matchedcase,
        on = "person_id",
        how = "left")
  .join(matchedcontrol,
        on = "person_id",
        how = "left")
  .withColumn("sensitivity", f.when(f.col("case").isNotNull(), "sensitivitymatchedcase_original").otherwise(
    f.when(f.col("control").isNotNull(), "sensitivitymatchedcontrol_original").otherwise(
      "not in sensitivity")))
  .drop("case", "control")
  )
tab(matched_cohort, 'case2018')
tab(cohort_filtered, 'case2018')
tab(cohort, 'case2018')
tab(matched_cohort, 'sensitivity', 'case2018')
tab(matched_cohort, 'sensitivity', 'case2019')


matched_cohort.groupBy('hfdeath').count().show()
matched_cohort.groupBy('hfgp').count().show()
cohort_filtered.groupBy('hfdeath').count().show()
cohort_filtered.groupBy('hfgp').count().show()





# COMMAND ----------

# Create matching variables
all_n = cohort_filtered.select(f.count(cohort_filtered.person_id)).show()
distinct = cohort_filtered.select(f.count_distinct(cohort_filtered.person_id)).show()
count_var(cohort_filtered, 'person_id')

gdppr = load_table('gdppr', method = 'gdppr')

cohort_filtered = (
    cohort_filtered
    .withColumn('age_grp_index', 
                f.when(f.col('age_on_index_sens')<23, "18-22").otherwise(
                    f.when(f.col('age_on_index_sens')<28, "23-27").otherwise(
                        f.when(f.col('age_on_index_sens')<33, "28-32").otherwise(
                            f.when(f.col('age_on_index_sens')<38, "33-37").otherwise(
                                f.when(f.col('age_on_index_sens')<43, "38-42").otherwise(
                                    f.when(f.col('age_on_index_sens')<48, "43-47").otherwise(
                                        f.when(f.col('age_on_index_sens')<53, "48-52").otherwise(
                                            f.when(f.col('age_on_index_sens')<58, "53-57").otherwise(
                                                f.when(f.col('age_on_index_sens')<63, "58-62").otherwise(
                                                    f.when(f.col('age_on_index_sens')<68, "63-67").otherwise(
                                                        f.when(f.col('age_on_index_sens')<73, "68-72").otherwise(
                                                            f.when(f.col('age_on_index_sens')<78, "73-77").otherwise(
                                                                f.when(f.col('age_on_index_sens')<83, "78-82").otherwise(
                                                                    f.when(f.col('age_on_index_sens')<88, "82-87").otherwise(
                                                                        f.when(f.col('age_on_index_sens')<93, "88-92").otherwise(
                                                                            f.when(f.col('age_on_index_sens')<101, "93+")))))))))))))))))
)

date = (
    cohort_filtered
    .select('person_id', 'sens_entry_end_date')
)

display(date.limit(50))

all_n = cohort_filtered.select(f.count(cohort_filtered.person_id)).show()
distinct = cohort_filtered.select(f.count_distinct(cohort_filtered.person_id)).show()

cases = (
    cohort_filtered
    .filter(f.col('case2018')==1)
    .select('person_id', 'age_grp_index', 'sex', 'region', 'mh2018_date')
    .withColumnRenamed('person_id', 'case_person_id'))

seed = 1234
controls = (
    cohort_filtered
    .filter(f.col('case2018')==0)
    .select('person_id', 'age_grp_index', 'sex', 'region', 'firstdementia_date')
    .withColumnRenamed('person_id', 'control_person_id')
    .withColumn('control_rand', f.rand(seed)))

tab(cases, 'region')
tab(controls, 'region')


# COMMAND ----------

tab(cases, 'age_grp_index')
tab(controls, 'age_grp_index')

tab(cohort_filtered, 'case2019')
tab(cohort_filtered, 'case2018')

# COMMAND ----------

# MAGIC %md # Check

# COMMAND ----------

count_varlist(cases, ['case_person_id', 'mh2018_date'])

# COMMAND ----------

count_varlist(cases, ['case_person_id'])
# count_varlist(cases, ['CASE_PERSON_ID', 'CASE_DOE'])
count_varlist(controls, ['control_person_id'])

# COMMAND ----------

tmpt = tab(controls, 'sex')
tmpt1 = tab(cases, 'sex')

# COMMAND ----------

# MAGIC %md # Stage 1 - Join 1:1 (Total matched: ~94%)
# MAGIC
# MAGIC Join the cases and with potential controls on a 1:1 basis by match variables (controls ordered by a stable random row number)

# COMMAND ----------

# MAGIC %md
# MAGIC ## Prepare

# COMMAND ----------

# prepare cases and controls by adding a row number (stable random order for controls)
win_cases = Window.partitionBy(match_vars).orderBy('case_person_id', 'mh2018_date')
cases = (
  cases
  .withColumn('rownum', f.row_number().over(win_cases))
)
win_controls = Window.partitionBy(match_vars).orderBy('control_rand')
controls = (
  controls
  .withColumn('rownum', f.row_number().over(win_controls))
)

# TODO - check number of partitions
# TODO - expand cases dataframe according to the required number of controls per case
#      - could use sequence-explode in Pyspark 
#      - ignore for now as only one control per case needed for this project

# save (partitioned by match_vars - for efficient join below)
print('saving cases... ', datetime.datetime.now())
cases.write.partitionBy(match_vars).mode("overwrite").option("overwriteSchema", "true").saveAsTable(f"{dsa}.ccu099_01_tmp_test_cases_prepared_sens")
print('  saved', datetime.datetime.now())  

print('saving controls... ', datetime.datetime.now())
controls.write.partitionBy(match_vars).mode("overwrite").option("overwriteSchema", "true").saveAsTable(f"{dsa}.ccu099_01_tmp_test_controls_prepared_sens")
print('  saved', datetime.datetime.now())  

# COMMAND ----------

# read
cases_1 = spark.table(f'{dsa}.ccu099_01_tmp_test_cases_prepared_sens')
controls_1 = spark.table(f'{dsa}.ccu099_01_tmp_test_controls_prepared_sens')

# COMMAND ----------

display(cases_1)

# COMMAND ----------

# MAGIC %md ## Check

# COMMAND ----------

# check
count_varlist(cases_1, ['case_person_id'])
count_varlist(cases_1, ['case_person_id', 'mh2018_date'])
count_varlist(controls_1, ['control_person_id'])

# COMMAND ----------

# MAGIC %md ## Join

# COMMAND ----------

# join cases to controls
join_1 = (
  cases_1
  .join(controls_1, match_vars + ['rownum'], how='left')
  .withColumn('control_flag', f.when(f.col('control_person_id').isNotNull(), 1).otherwise(0))
  .withColumn('control_flag_mh_gt_dem', f.when(f.datediff('firstdementia_date', 'mh2018_date') < 183, 1).otherwise(0))
)

# CHECK
tab(join_1, 'control_flag')

# COMMAND ----------

# check
tmpt = tab(join_1, 'control_flag'); print()
tmpt = tab(join_1, 'control_flag_mh_gt_dem'); print()
tmpt = tab(join_1, 'control_flag', 'control_flag_mh_gt_dem'); print()
tmpt = tab(join_1, 'control_flag_mh_gt_dem'); print()

# COMMAND ----------

# temp save
save_table(join_1, out_name=f'{project_name}_tmp_join_1_sens', save_previous=False)
display(join_1)

# COMMAND ----------

# DBTITLE 1,name
# reload
join_1 = spark.table(f'{dsa}.{project_name}_tmp_join_1_sens')
display(join_1)

# COMMAND ----------

# MAGIC %md ## Split

# COMMAND ----------

# --------------------------------------------------------------------------
# split the resulting join into three data frames: cases_notmatched, cases_matched, cases_2
# --------------------------------------------------------------------------
cases_notmatched_1 = (
  join_1
  .where((f.col('control_flag') == 0))  ## NB: remove these cases_notmatched_1, so not passed into stage 2 or 3
)

cases_matched_1 = (
  join_1
  .where((f.col('control_flag') == 1) & (f.col('control_flag_mh_gt_dem') == 0)) 
)


cases_2 = (
  join_1
  .join(cases_notmatched_1, ['case_person_id', 'mh2018_date'], how='leftanti') 
  .join(cases_matched_1, ['case_person_id', 'mh2018_date'], how='leftanti')
  .drop(*[col for col in join_1.columns if re.match(r"^control_", col)])
  .drop ("firstdementia_date")
)


# COMMAND ----------

# DBTITLE 1,Temp save
# save cases_matched_1
save_table(cases_matched_1, out_name=f'{project_name}_tmp_cases_matched_1_sens', save_previous=False)

# save cases_2
save_table(cases_2, out_name=f'{project_name}_tmp_cases_2_sens', save_previous=False)

# COMMAND ----------

# reload
cases_matched_1 = spark.table(f'{dsa}.{project_name}_tmp_cases_matched_1_sens')
cases_2 = spark.table(f'{dsa}.{project_name}_tmp_cases_2_sens')

# COMMAND ----------

count_var(cases_matched_1, 'case_person_id')

# COMMAND ----------

#generate number of cases in each strata
cases_matched_1_summ = (
  cases_matched_1
  .groupBy(match_vars)
  .agg(f.count(f.lit(1)).alias('n_cases'))
  .orderBy(match_vars)
)

display(cases_matched_1_summ)

# COMMAND ----------

# --------------------------------------------------------------------------
# check
# --------------------------------------------------------------------------
# check
count_varlist(cases_notmatched_1, ['case_person_id', 'mh2018_date'])
count_varlist(cases_matched_1, ['case_person_id', 'mh2018_date'])
count_varlist(cases_2, ['case_person_id', 'mh2018_date'])

# check cases_notmatched
cases_notmatched_1_summ = (
  cases_notmatched_1
  .groupBy(match_vars)
  .agg(f.count(f.lit(1)).alias('n_cases'))
  .orderBy(match_vars)
)
display(cases_notmatched_1_summ)

# check cases_2 and generate number of cases in each strata
cases_2_summ = (
  cases_2
  .groupBy(match_vars)
  .agg(f.count(f.lit(1)).alias('n_cases'))
  .orderBy(match_vars)
)

display(cases_2_summ)

# COMMAND ----------

# MAGIC %md ## Reduce controls

# COMMAND ----------

controls_1.columns

# COMMAND ----------

# --------------------------------------------------------------------------
# remove controls that have been successfully matched to cases
# --------------------------------------------------------------------------
# check
count_varlist(controls_1, ['control_person_id'])

# matched controls
cases_matched_1_controls = (
  cases_matched_1
  .select('control_person_id')
)

# check
count_varlist(cases_matched_1_controls, ['control_person_id'])

# remove controls that have already been matched
controls_2a = (
  controls_1 
  .drop('rownum')
  .join(f.broadcast(cases_matched_1_controls), on=['control_person_id'], how='leftanti')
)

# check
count_varlist(controls_2a, ['control_person_id']) # controls_2a contains controls that have not been matched


# --------------------------------------------------------------------------
# only keep the values of match_vars that are needed for cases_2
# --------------------------------------------------------------------------
controls_2b = (
  controls_2a
  .join(f.broadcast(cases_2_summ), on=match_vars, how='right')
) # controls_2b contains non-matched controls that have DOD > date of case event

# check
count_varlist(controls_2b, ['control_person_id'])

# check controls_2b
controls_2b_summ = (
  controls_2b
  .groupBy(match_vars)
  .agg(
    f.min(f.col('n_cases')).alias('n_cases')
    , f.sum(f.when(f.col('control_person_id').isNotNull(), 1).otherwise(0)).alias('n_pcontrols')
  )
  .withColumn('ratio', f.floor(f.col('n_pcontrols')/f.col('n_cases')))  
  .withColumn('ratio_gt_threshold', f.when(f.col('ratio') > ratio_threshold, f.lit(1)).otherwise(f.lit(0)))  
)

display(controls_2b_summ.orderBy('ratio'))


# COMMAND ----------

display(controls_2b)

# COMMAND ----------

# temp save
save_table(controls_2b, f'{project_name}_tmp_controls_2b_sens', save_previous=False)
save_table(controls_2b_summ, f'{project_name}_tmp_controls_2b_summ_sens', save_previous=False)

# COMMAND ----------

# reload
controls_2b = spark.table(f'{dsa}.{project_name}_tmp_controls_2b_sens')
controls_2b_summ = spark.table(f'{dsa}.{project_name}_tmp_controls_2b_summ_sens')

# COMMAND ----------

# MAGIC %md # Stage 2 - Join 1:m (Total matched: ~99.9%)
# MAGIC Maximising likelihood of matching controls to cases (by applying 20x controls to each case). For every case, joining 20 controls to each case.

# COMMAND ----------

# MAGIC %md ## Prepare
# MAGIC

# COMMAND ----------

# --------------------------------------------------------------------------
# split cases into two data frames: according to whether the cases have the required threshold of potential controls
# --------------------------------------------------------------------------
# prepare
cases_2 = (
  cases_2
  .join(f.broadcast(controls_2b_summ.select(match_vars + ['ratio_gt_threshold'])), on=match_vars, how='left')  
)

# check
tmpt = tab(cases_2, 'ratio_gt_threshold')

# split
cases_2a = (
  cases_2
  .where(f.col('ratio_gt_threshold') == 1)
  .drop('ratio_gt_threshold')
)
cases_2b = (
  cases_2
  .where(f.col('ratio_gt_threshold') == 0)
  .drop('ratio_gt_threshold')
)

# NOTE: use cases_2a in stage 2, use cases_2b in stage 3 with any cases from cases_2a that failed to match to controls in stage 2

# add rownum to cases_2a
win_cases = Window.partitionBy(match_vars).orderBy('case_person_id', 'mh2018_date')
cases_2a = (
  cases_2a
  .withColumn('rownum', f.row_number().over(win_cases))
)

# check
display(cases_2a)

# COMMAND ----------

# reduce controls
controls_2c = (
  controls_2b
  .join(f.broadcast(controls_2b_summ.select(match_vars + ['ratio_gt_threshold'])), on=match_vars, how='left')
  .where(f.col('ratio_gt_threshold') == 1)
  .drop('n_cases', 'ratio_gt_threshold')
)

count_varlist(controls_2c, ['control_person_id'])

# COMMAND ----------

# TODO: parameterise 20



win_controls = Window.partitionBy(match_vars).orderBy('control_rand')
win_cumsum = Window.partitionBy(match_vars).orderBy('rownum_tmp').rowsBetween(Window.unboundedPreceding, Window.currentRow)
controls_2d = (
  controls_2c
  .withColumn('rownum_tmp', f.row_number().over(win_controls)) # row number over match vars
  # .where(f.col('rownum_tmp') <= 20*f.col('n_cases')) # keep 20* number of cases for each match var combination
  # .withColumn('rownum2', f.col('rownum_tmp') % 20) # mod 20
  # .withColumn('rownum2', f.when(f.col('rownum2') == 0, f.lit(20)).otherwise(f.col('rownum2'))) # recode
  .where(f.col('rownum_tmp') <= f.lit(ratio_threshold)*f.col('n_cases')) # keep 40* number of cases for each match var combination
  .withColumn('rownum2', f.col('rownum_tmp') % f.lit(ratio_threshold)) # mod 40
  .withColumn('rownum2', f.when(f.col('rownum2') == 0, f.lit(ratio_threshold)).otherwise(f.col('rownum2'))) # recode
  .withColumn('rownum_tmp2', f.when(f.col('rownum2') == 1, f.lit(1)).otherwise(f.lit(0))) # indicator mark change to next 20 (or whatever value ratio_threshold is set to)
  .withColumn('rownum', f.sum(f.col('rownum_tmp2')).over(win_cumsum)) # cumulative sum of indicator
  .drop('rownum_tmp', 'rownum_tmp2')
)


# check
display(controls_2d)
count_varlist(controls_2d, ['control_person_id'])

# COMMAND ----------

# MAGIC %md ## Check

# COMMAND ----------

# check
count_varlist(cases_2a, ['case_person_id'])
count_varlist(cases_2a, ['case_person_id', 'mh2018_date'])
count_varlist(controls_2d, ['control_person_id'])

# COMMAND ----------

# MAGIC %md ## Join

# COMMAND ----------

controls_2d.columns

# COMMAND ----------

cases_2a.columns

# COMMAND ----------

# note: join cases to controls first, then apply the lsoa_multisource to the joined dataframe (more efficient). also would be easier to apply lsoa function

# COMMAND ----------

win_min = Window.partitionBy(match_vars + ['rownum'])

# join
join_2 = (
  cases_2a
  .join(controls_2d, match_vars + ['rownum'], how='left')
  .withColumn('control_flag', f.when(f.col('control_person_id').isNotNull(), 1).otherwise(0))
  .withColumn('control_flag_mh_gt_dem', f.when(f.datediff('firstdementia_date', 'mh2018_date') < 183, 1).otherwise(0))
  .withColumn('control_flag_mh_gt_dem_min', f.min(f.col('control_flag_mh_gt_dem')).over(win_min))
 )

count_varlist(join_2 , ['control_person_id'])


# COMMAND ----------

# temp save
save_table(join_2, f'{project_name}_tmp_join_2_sens', save_previous=False)

# COMMAND ----------

# reload
join_2 = spark.table(f'{dsa}.{project_name}_tmp_join_2_sens')

# COMMAND ----------

# check
tmpt = tab(join_2, 'control_flag'); print()
assert join_2.count() == join_2.where(f.col('control_flag') == 1).count()

tmpt = tab(join_2, 'control_flag_mh_gt_dem'); print()
tmpt = tab(join_2, 'control_flag', 'control_flag_mh_gt_dem'); print()
tmpt = tab(join_2.where(f.col('rownum2') == 1), 'control_flag_mh_gt_dem_min'); print()


# COMMAND ----------

display(join_2.where(f.col('rownum2') == 1).where(f.col('control_flag_mh_gt_dem_min') == 1))

# COMMAND ----------

# MAGIC %md ## Prepare

# COMMAND ----------

# reduce - keep one row per case - prioritise ...

# check
count_varlist(join_2, ['case_person_id', 'mh2018_date'])  

win_keep = Window.partitionBy(match_vars + ['rownum']).orderBy('control_flag_mh_gt_dem', 'rownum2')
join_2a =(
  join_2
  .withColumn('rownum_keep', f.row_number().over(win_keep))
  .where(f.col('rownum_keep') == 1)
  .drop('control_flag_mh_gt_dem_min', 'first_dementia_date', 'rownum2', 'rownum_keep', 'rownum_tmp', 'rownum_tmp2')
)

# check
count_varlist(join_2a, ['case_person_id', 'mh2018_date'])  
tmpt = tab(join_2a, 'control_flag_mh_gt_dem'); print()
count_varlist(cases_2b, ['case_person_id', 'mh2018_date'])

# COMMAND ----------

# MAGIC %md ## Split

# COMMAND ----------

# --------------------------------------------------------------------------
# split the resulting join into three data frames: cases_notmatched, cases_matched, cases_2
# --------------------------------------------------------------------------
cases_notmatched_2 = (
  join_2a
  .where(f.col('control_flag') == 0)
)
assert cases_notmatched_2.count() == 0

cases_matched_2 = (
  join_2a
  #.where((f.col('CONTROL_flag') == 1) & (f.col('CONTROL_flag_DOE_gt_DOD') == 0))
  .where((f.col('control_flag') == 1) & (f.col('control_flag_mh_gt_dem') == 0) 
))

# cases_3 = (
#   join_2a
#   .where((f.col('CONTROL_flag') == 1) & (f.col('CONTROL_flag_DOE_gt_DOD') == 1))
#   .where((f.col('CONTROL_flag') == 1) & ((f.col('CONTROL_flag_DOE_gt_DOD') == 1) | (f.col('hx_stroke_prior_case_event') == 1)) & (f.col('NON_ENGLAND_CONTROL_LSOA') == 0))
#   .drop(*[col for col in join_1.columns if re.match(r"^CONTROL_", col)])
#   .drop('lsoa_multisource_data_source', 'ind_lsoa_null', 'ind_control_lsoa_england', 'n_distinct_lsoa', 'lsoa_tie_flag')
#   .drop(*[col for col in join_2a.columns if re.match(r"^CONTROL_", col)])
#   .unionByName(cases_2b) # add cases that we did not attempt to match that were below the ratio threshold 
#   .drop('rownum')
# )

cases_3 = (
  join_2a
  .join(cases_notmatched_2, ['case_person_id', 'mh2018_date'], how='left_anti')
  .join(cases_matched_2, ['case_person_id', 'mh2018_date'], how='left_anti')
  .drop(*[col for col in join_2a.columns if re.match(r"^control_", col)])
  .drop("firstdementia_date")
  .unionByName(cases_2b) # add cases that we did not attempt to match that were below the ratio threshold 
  .drop('rownum')
)

# --------------------------------------------------------------------------
# check
# --------------------------------------------------------------------------
# check
count_varlist(cases_notmatched_2, ['case_person_id', 'mh2018_date'])
count_varlist(cases_matched_2, ['case_person_id', 'mh2018_date'])
count_varlist(cases_3, ['case_person_id', 'mh2018_date'])

# check cases_3
cases_3_summ = (
  cases_3
  .groupBy(match_vars)
  .agg(f.count(f.lit(1)).alias('n_cases'))
  .orderBy(match_vars)
)

display(cases_3_summ)

## NB: Check that the numbers (cases_notmatched_2, cases_matched_2, cases_3) all sum exactly to the count in the original join. If cases_3 is quite high --> would take a while the stage 3. 

# COMMAND ----------

# MAGIC %md ## Reduce controls

# COMMAND ----------

# --------------------------------------------------------------------------
# remove controls that have been successfully matched to controls
# --------------------------------------------------------------------------
# check
count_varlist(controls_2b, ['control_person_id'])

# matched controls
cases_matched_2_controls = (
  cases_matched_2
  .select('control_person_id')
)

# check
count_varlist(cases_matched_2_controls, ['control_person_id'])

## Not needed as all matched
# remove
#controls_3a = (
 # controls_2b
  #.drop('rownum', 'n_cases')
  #.join(f.broadcast(cases_matched_2_controls), on=['control_person_id'], how='leftanti')
#)

# check
#count_varlist(controls_3a, ['control_person_id'])

# create vars

# --------------------------------------------------------------------------
# only keep the values of match_vars that are needed for cases_3
# --------------------------------------------------------------------------
#controls_3b = (
#  controls_3a
#  .join(f.broadcast(cases_3_summ), on=match_vars, how='right')
#)

# check
#count_varlist(controls_3b, ['control_person_id'])

# check controls_3b
#controls_3b_summ = (
#  controls_3b
#  .groupBy(match_vars)
#  .agg(
#    f.min(f.col('n_cases')).alias('n_cases')
#    , f.sum(f.when(f.col('control_person_id').isNotNull(), 1).otherwise(0)).alias('n_pcontrols')
#  )
#  .withColumn('ratio', f.floor(f.col('n_pcontrols')/f.col('n_cases')))  
#  .withColumn('ratio_gt_threshold', f.when(f.col('ratio') > ratio_threshold, f.lit(1)).otherwise(f.lit(0)))  
#)

#display(controls_3b_summ.orderBy('ratio'))


# COMMAND ----------

display(cases_matched_2_controls)

# COMMAND ----------

# MAGIC %md ## Temp save

# COMMAND ----------

# save
#save_table(cases_3, f'{project_name}_tmp_cases_3_sens', save_previous=False)
#save_table(cases_3_summ, f'{project_name}_tmp_cases_3_summ_sens', save_previous=False)
save_table(cases_matched_2, f'{project_name}_tmp_cases_matched_2_sens', save_previous=False)
#save_table(controls_3a, f'{project_name}_tmp_controls_3a_sens', save_previous=False)
#save_table(controls_3b, f'{project_name}_tmp_controls_3b_sens', save_previous=False)
#save_table(controls_3b_summ, f'{project_name}_tmp_controls_3b_summ_sens', save_previous=False)
save_table(cases_matched_2_controls, f'{project_name}_tmp_cases_matched_2_controls_sens', save_previous=False)

# COMMAND ----------

# reload
#cases_3 = spark.table(f'{dsa}.{project_name}_tmp_cases_3_sens')
#cases_3_summ = spark.table(f'{dsa}.{project_name}_tmp_cases_3_summ_sens')
cases_matched_2_controls = spark.table(f'{dsa}.{project_name}_tmp_cases_matched_2_controls_sens')
cases_matched_2 = spark.table(f'{dsa}.{project_name}_tmp_cases_matched_2_sens')
#controls_3a = spark.table(f'{dsa}.{project_name}_tmp_controls_3a_sens')
#controls_3b = spark.table(f'{dsa}.{project_name}_tmp_controls_3b_sens')
#controls_3b_summ = spark.table(f'{dsa}.{project_name}_tmp_controls_3b_summ_sens')

# COMMAND ----------

# MAGIC %md # Stage 3 - Individual loop
# MAGIC Iterating through cases and going through remaining controls until find an eligible control (that satisfies the requirements). Computationally expensive to go through each case individually (applying LSOA to each case)
# MAGIC Allow a 500 number atttempt of matching cases to controls. Eg: for each case, apply 500 controls to each case, to try and find a match.

# COMMAND ----------

# MAGIC %md ## Prepare

# COMMAND ----------

# IGNORE: NB: Add a non-matched stage to remove cases (from cases_3) with no potential controls (put into a 'cases_3_not_matched'). remove these non_matched before passing through the individual loop

# COMMAND ----------

# MAGIC %skip
# MAGIC cases_3 = cases_3.drop('n_cases')
# MAGIC
# MAGIC # TODO: parameterise 500
# MAGIC
# MAGIC win_controls = Window.partitionBy(match_vars).orderBy('control_rand')
# MAGIC controls_3c = (
# MAGIC   controls_3b
# MAGIC   .withColumn('rownum_tmp', f.row_number().over(win_controls)) # row number over match vars
# MAGIC   .where(f.col('rownum_tmp') <= 500*f.col('n_cases')) # keep 500* number of cases (where possible)
# MAGIC   .drop('rownum_tmp', 'n_cases')
# MAGIC )
# MAGIC
# MAGIC # check
# MAGIC display(controls_3c)

# COMMAND ----------

# MAGIC %md ## Check

# COMMAND ----------

# MAGIC %skip
# MAGIC # check
# MAGIC count_varlist(cases_3, ['case_person_id'])
# MAGIC count_varlist(cases_3, ['case_person_id', 'mh2018_date'])
# MAGIC count_varlist(controls_3c, ['control_person_id'])

# COMMAND ----------

# MAGIC %md ## Loop

# COMMAND ----------

# MAGIC %skip
# MAGIC cases_3_summ_controls = merge(cases_3_summ, controls_3b_summ.select(match_vars + ['n_pcontrols']), match_vars, validate='1:1', assert_results=['both'], indicator=0)
# MAGIC
# MAGIC display(controls_3b_summ.limit(5))
# MAGIC display(cases_3_summ.limit(5))

# COMMAND ----------

# MAGIC %skip
# MAGIC # convert to Pandas
# MAGIC cases_3_p = cases_3.toPandas()
# MAGIC controls_3c_p = controls_3c.toPandas()
# MAGIC cases_3_summ_controls_p = cases_3_summ_controls.toPandas()

# COMMAND ----------

# MAGIC %skip
# MAGIC display(controls_3c_p)

# COMMAND ----------

# MAGIC %skip
# MAGIC display(cases_3_summ_controls_p)

# COMMAND ----------

# ## OLD CODE: DISREGARD (USE CELL BELOW INSTEAD)
# # Translation of John's R code to pandas 

# cases_3_summ_p_len = len(cases_3_summ_controls_p)

# # outer loop - this loops through the matching id groups
# for k, k_row in cases_3_summ_controls_p.iterrows():
#   k = k + 1
#   k_sex = k_row['SEX'] 
#   k_age_grp = k_row['AGE_GRP'] 
#   k_eth5 = k_row['ETH5'] 
#   k_n_cases = k_row['n_cases'] 
#   k_n_pcontrols = min(k_row['n_pcontrols'], 500*k_n_cases)
#   k_row = pd.DataFrame([k_row])
#   print(f'k = {k} (of {cases_3_summ_p_len:,}). SEX = {k_sex}, AGE_GRP = {k_age_grp}, ETH5 = {k_eth5[:5]}... N_cases = {k_n_cases:,}. N_pcontrols = {k_n_pcontrols:,}. -----------------------------------------------------')
#   ##### print('k_row =',k_row)

#   # select cases and pcontrols within matching group
#   cases_loop = pd.merge(cases_3_p, k_row, on=match_vars, how='inner')
#   pcontrols_loop = pd.merge(controls_3c_p, k_row, on=match_vars, how='inner')
#   cases_loop_len = len(cases_loop)
  
#   target_list = pd.DataFrame()
#   controls_active = pd.DataFrame()

#   # controls per case loop
#   for j in range(1,controls_per_case + 1):

#     # inner loop - this loops through the individual cases within a matching group 
#     # loop through cases - matching each to pcontrols to look for a valid control

#     for i, target in cases_loop.iterrows():
#       i = i + 1
#       target = pd.DataFrame([target])
#       ##### print(f'  i = {i} (of {cases_loop_len:,})')

#       # merge target case with pcontrols by match categories
#       # here the match categories are sex, rec_centre and townsend quintile
#       # apply additional selection criteria - i.e. alive as at index_date      
#       target_list = pd.merge(pcontrols_loop, target, on=match_vars, how='inner')
    
#       ##### print(target_list.head(100).to_string())
#       target_list = target_list[(target_list['CONTROL_DOD'].isna()) | (target_list['CONTROL_DOD'] >= target_list['CASE_DOE'])]
      
#       #if no possible controls skip to next case
#       if target_list.count()[0] == 0:
#         print(f'  {i}. No matched control # # # # # # # # # # # # # # # #')
#         continue

#       #otherwise add first available control to list then go to next
#       else:
#         # print(f'  {i}. Matched control')
#         #select the first control available
#         target_list = pd.DataFrame([target_list.iloc[0]])
#         ##### print(target_list.to_string())

#         #remove selected control from active and full list of controls
#         pcontrols_loop = pcontrols_loop[pcontrols_loop['CONTROL_PERSON_ID'] != target_list.iloc[0]['CONTROL_PERSON_ID']]
        
#         #create list of selected controls
#         if controls_active.empty: 
#           controls_active = target_list
#         else: 
#           controls_active = pd.concat([controls_active, target_list], axis=0).reset_index(drop=True)      
#         ##### print(controls_active.to_string())

#         ## code needs to be added to collect all the controls (across the 'k')


# COMMAND ----------

# MAGIC %skip
# MAGIC # Assuming these DataFrames are already defined
# MAGIC # cases_3_summ_controls_p, cases_3_p, controls_3c_p, match_vars, controls_per_case
# MAGIC
# MAGIC cases_3_summ_p_len = len(cases_3_summ_controls_p)
# MAGIC stage_3_matched_controls = pd.DataFrame()
# MAGIC
# MAGIC # Outer loop - this loops through the matching id groups
# MAGIC for k, k_row in cases_3_summ_controls_p.iterrows():
# MAGIC     k = k + 1
# MAGIC     k_sex = k_row['sex']
# MAGIC     k_age_grp = k_row['age_grp_index']
# MAGIC     k_eth5 = k_row['region']
# MAGIC     k_n_cases = k_row['n_cases']
# MAGIC     k_n_pcontrols = min(k_row['n_pcontrols'], 500 * k_n_cases)
# MAGIC     k_row = pd.DataFrame([k_row])
# MAGIC     print(f'k = {k} (of {cases_3_summ_p_len:,}). sex = {k_sex}, age_grp_index = {k_age_grp}, region = {k_eth5[:5]}... N_cases = {k_n_cases:,}. N_pcontrols = {k_n_pcontrols:,}. -----------------------------------------------------')
# MAGIC
# MAGIC     # Select cases and pcontrols within matching group
# MAGIC     cases_loop = pd.merge(cases_3_p, k_row, on=match_vars, how='inner')
# MAGIC     pcontrols_loop = pd.merge(controls_3c_p, k_row, on=match_vars, how='inner')
# MAGIC     cases_loop_len = len(cases_loop)
# MAGIC     controls_active = pd.DataFrame()
# MAGIC
# MAGIC     # Controls per case loop
# MAGIC     for j in range(1, controls_per_case + 1):
# MAGIC         # Inner loop - this loops through the individual cases within a matching group. (Note: adding print statements)
# MAGIC         for i, target in cases_loop.iterrows():
# MAGIC             i = i + 1
# MAGIC             target = pd.DataFrame([target])
# MAGIC
# MAGIC             # Merge target case with pcontrols by match categories
# MAGIC             target_list = pd.merge(pcontrols_loop, target, on=match_vars, how='inner')
# MAGIC             target_list = target_list[(target_list['firstdementia_date'].isna())|((pd.to_datetime(target_list['firstdementia_date']) - pd.to_datetime(target_list['mh2018_date'])).dt.days > 183)]
# MAGIC
# MAGIC             ## Add a step for a checkpoint (temp save). after every match variable combo (after each one of the 91 match groups). Have a running count, to have a save when reach set number of people (eg: ~50).
# MAGIC             
# MAGIC             # If no possible controls, skip to next case
# MAGIC             if target_list.count()[0] == 0:
# MAGIC                 print(f'  {i}. No matched control # # # # # # # # # # # # # # # #')
# MAGIC                 continue
# MAGIC
# MAGIC             # Otherwise, add first available control to list then go to next
# MAGIC             else:
# MAGIC                 # Select the first control available
# MAGIC                 target_list = pd.DataFrame([target_list.iloc[0]])
# MAGIC
# MAGIC                 # Remove selected control from active and full list of controls
# MAGIC                 pcontrols_loop = pcontrols_loop[pcontrols_loop['control_person_id'] != target_list.iloc[0]['control_person_id']]
# MAGIC                 
# MAGIC                 # Create list of selected controls
# MAGIC                 if controls_active.empty: 
# MAGIC                     controls_active = target_list
# MAGIC                 else: 
# MAGIC                     controls_active = pd.concat([controls_active, target_list], axis=0).reset_index(drop=True)
# MAGIC
# MAGIC     # Append the matched controls to stage_3_matched_controls after each k iteration
# MAGIC     stage_3_matched_controls = pd.concat([stage_3_matched_controls, controls_active], axis=0).reset_index(drop=True)
# MAGIC
# MAGIC # After all iterations, stage_3_matched_controls contains all matched controls across all k
# MAGIC print(f"Total matched controls: {len(stage_3_matched_controls)}")
# MAGIC
# MAGIC
# MAGIC # could scale this down 

# COMMAND ----------

# MAGIC %skip
# MAGIC display(stage_3_matched_controls) # NB: 74 refers to the number of distinct match groups (eg: SEX:AGE_GRP:ETHNICITY)

# COMMAND ----------

# MAGIC %skip
# MAGIC # Drop columns
# MAGIC stage_3_matched_controls = (
# MAGIC   stage_3_matched_controls
# MAGIC   .drop(columns=['n_cases_y', 'n_cases_x', 'n_pcontrols_y', 'n_pcontrols_x'])
# MAGIC )

# COMMAND ----------

# MAGIC %skip
# MAGIC stage_3_matched_controls.columns

# COMMAND ----------

# Convert from pandas to Spark dataframe
from pyspark.sql.types import StructType, StructField, StringType, DateType, TimestampType, IntegerType, DoubleType
schema = StructType([
    StructField("sex", StringType(), True),
    StructField("age_grp_index", StringType(), True),
    StructField("region", StringType(), True),
    StructField("control_person_id", StringType(), True),
    StructField("firstdementia_date", DateType(), True),
    StructField("control_rand", DoubleType(), True),
    StructField("case_person_id", StringType(), True),
    StructField("mh2018_date", DateType(), True),        
])

#stage_3_matched_controls_sp = (
#  spark.createDataFrame(stage_3_matched_controls[['sex', 'age_grp_index', 'region', 'control_person_id',
#       'firstdementia_date', 'control_rand', 'case_person_id', 'mh2018_date' ]], schema=schema)
#)

# COMMAND ----------

# MAGIC %skip
# MAGIC # Save
# MAGIC save_table(stage_3_matched_controls_sp, f'{project_name}_tmp_stage_3_matched_controls_sens', save_previous=False)

# COMMAND ----------

# MAGIC %skip
# MAGIC # Reload
# MAGIC stage_3_matched_controls_sp = spark.table(f'{dsa}.{project_name}_tmp_stage_3_matched_controls_sens')

# COMMAND ----------

# MAGIC %skip
# MAGIC # Check
# MAGIC count_var(stage_3_matched_controls_sp, 'case_person_id')

# COMMAND ----------

# MAGIC %md # Combine matches from the 3 stages

# COMMAND ----------

# add matches to matches
cases_matched_1 = spark.table(f'{dsa}.{project_name}_tmp_cases_matched_1_sens')

cases_matched_2 = spark.table(f'{dsa}.{project_name}_tmp_cases_matched_2_sens')

count_var(cases_matched_1, 'case_person_id')
count_var(cases_matched_1, 'control_person_id')

count_var(cases_matched_2, 'case_person_id')
count_var(cases_matched_2, 'control_person_id')
cm1chk = cases_matched_1.join(cases_matched_2.select("control_person_id").distinct(), on="control_person_id", how="inner").count()
cm2chk = cases_matched_1.join(cases_matched_2.select("case_person_id").distinct(), on="case_person_id", how="inner").count()

cases_matched_final = (
  cases_matched_1
  .unionByName(cases_matched_2)
) 
display(cases_matched_final)

# COMMAND ----------

# Check that no CONTROL_DOD < CASE_DOE
tmpt = tab(cases_matched_final, 'control_flag_mh_gt_dem')

# Check CONTROL_FLAG
tmpt = tab(cases_matched_final, 'control_flag')

count_var(cases_matched_final, 'case_person_id')

count_var(cases_matched_final, 'control_person_id')


# COMMAND ----------

cases_matched_final = (
  cases_matched_final
  .drop('rownum', 'control_flag', 'control_flag_mh_gt_dem')
  #.unionByName(stage_3_matched_controls_sp)
)

#count_var(stage_3_matched_controls_sp, 'case_person_id')

#count_var(stage_3_matched_controls_sp, 'control_person_id')

# COMMAND ----------

# Check
count_var(cases_matched_final, 'case_person_id')
count_varlist(cases_matched_final, ['case_person_id', 'mh2018_date'])
count_var(cases_matched_final, 'control_person_id')

# COMMAND ----------

# Final selecting of columns
cases_matched_final = (
  cases_matched_final
  .select(f.col('case_person_id').alias('person_id'), 'mh2018_date', 'control_person_id', 'firstdementia_date', 'sex', 'age_grp_index', 'region')
)

# COMMAND ----------

display(cases_matched_final)

# COMMAND ----------

# MAGIC %md # Check

# COMMAND ----------

# Check
tab(cases_matched_final, 'sex')
tab(cases_matched_final, 'age_grp_index')
tab(cases_matched_final, 'region')

# COMMAND ----------

# MAGIC %md
# MAGIC # Save

# COMMAND ----------

save_table(df=cases_matched_final, out_name=f'ccu099_01_out_controls_sens', save_previous=False) 

# COMMAND ----------

display(spark.table(f'{dsa}.ccu099_01_out_controls_sens'))

# COMMAND ----------

# Reload
out_matched_controls = spark.table(f'{dsa}.{project_name}_out_controls_sens')

# COMMAND ----------

# Check
count_var(out_matched_controls, 'person_id')
count_var(out_matched_controls, 'control_person_id')

# COMMAND ----------

# cohort
cohort_filtered.groupBy('mh2018').count().show()
cohort_filtered.groupBy('case2018').count().show()

cohort_filtered.groupBy('mh2019').count().show()
cohort_filtered.groupBy('case2019').count().show()

# COMMAND ----------

control_ids = out_matched_controls.select("control_person_id").where(f.col("control_person_id").isNotNull()).distinct()
control_ids = (
    control_ids
    .withColumnRenamed('control_person_id', 'matchedcontrol')
)
casecontrol =  (
    out_matched_controls
    .select("person_id", "control_person_id")
)
display(casecontrol)

cohort_sens = (
   cohort_filtered
   .join(
       casecontrol,
       on = "person_id",
       how = "left"
)
    .join(
       control_ids,
       on = cohort_filtered["person_id"] == control_ids["matchedcontrol"],
       how = "left"
)
    .withColumn('sensitivity', 
                f.when(f.col('matchedcontrol').isNotNull(), "sensitivitymatchedcontrol_new").otherwise(
                    f.when((f.col('case2018')==1) & (f.col('control_person_id').isNotNull()), "sensitivitymatchedcase_new").otherwise(
                        f.when((f.col('case2018')==1), "unmatchedcase").otherwise("Drop"))))
)


cohort_sens.groupBy('sensitivity').count().show()


cohort_sens = (
    cohort_sens
    .filter(f.col("sensitivity")!="Drop")
    .withColumn('age_grp_index_sens', f.col('age_grp_index'))
    .withColumn('age_grp_index', f.lit('not included'))
    .withColumn('matchedcontrol_sens', f.col('control_person_id'))
    .withColumn('matchedcontrol', f.lit('not included'))
    .withColumn('control_person_id', f.lit('not included'))
    .withColumn('matched', f.lit('not included'))
    .withColumn('practice', f.lit('sens_na'))
    .withColumn('practice_date', f.lit('1900-01-01'))
)
count_var(cohort_sens, 'matchedcontrol_sens')

join1 = (
    cohort_sens
    .select('person_id', 'matchedcontrol_sens', 'age_grp_index_sens')
)

matched_cohort = (
    matched_cohort
    .join(join1,
          on = 'person_id',
          how = 'left')
    .withColumn('sensitivity', f.when((f.col('age_grp_index_sens').isNotNull()) & (f.col('matchedcontrol_sens').isNull()), "sensitivitymatchedcontrol_new" ).otherwise(
        f.when((f.col('age_grp_index_sens').isNotNull()), "sensitivitymatchedcase_new").otherwise(f.col('sensitivity'))))
    )


matched_cohort.groupBy('sensitivity').count().show()
count_var(matched_cohort, 'matchedcontrol_sens')

cols1 = set(matched_cohort.columns)
cols2 = set(cohort_sens.columns)

only_in_matched = cols1 - cols2
only_in_sens = cols2 - cols1
print("only in matched", only_in_matched)
print("only in sens", only_in_sens)

#Union the ones that aren't in matched_cohort
incohort = (
    matched_cohort
    .select('person_id')
    .withColumn('incohort', f.lit("in cohort"))
)

notincohort = (
    cohort_sens
    .join(incohort,
          on = 'person_id',
          how = 'left')
    .filter(f.col('incohort').isNull())
    .drop('incohort')
)


# bind on matched pairs
cohort_final = (
    matched_cohort
    .unionByName(notincohort)
)

count_var(cohort_final, 'person_id')
cohort_final.groupBy('case2019').count().show()
cohort_final.groupBy('case2018').count().show()

cohort_final.groupBy('sensitivity').count().show()
save_table(df=cohort_final, out_name=f'ccu099_01__cohort_matched_sens', save_previous=False)

display(cohort_final)

cohort_final.groupBy('hfgp').count().show()
cohort_final.groupBy('hfdeath').count().show()


# COMMAND ----------

display(control_ids)

# COMMAND ----------

cohort_final = spark.table(f'{dsa}.{project_name}__cohort_matched_sens')

cohort_final.groupBy('hfgp').count().show()
cohort_final.groupBy('hfdeath').count().show()
cohort_final.groupBy('imd_decile').count().show()
