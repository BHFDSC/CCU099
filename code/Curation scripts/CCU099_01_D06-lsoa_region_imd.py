# Databricks notebook source
# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

# MAGIC %run ./CCU099_01_parameters

# COMMAND ----------

# MAGIC %run ./functions/functions

# COMMAND ----------

from pyspark.sql import functions as f, DataFrame
from pyspark.sql.window import Window
from functions import load_table, save_table, read_csv_file, map_column_values
from functools import reduce

# COMMAND ----------

# MAGIC %md
# MAGIC # 1 Load tables

# COMMAND ----------

cohort_loop = load_table('cohort_loop')
lsoa_multisource = load_table('lsoa_multisource')

all = cohort_loop.select(f.count(cohort_loop.person_id)).show()
distinct = cohort_loop.select(f.count_distinct(cohort_loop.person_id)).show()

# COMMAND ----------

count_var(cohort_loop, 'person_id')

# COMMAND ----------

# MAGIC %md
# MAGIC # 2 Load mapping files

# COMMAND ----------

mapping_lsoa_imd = (
    read_csv_file('./mapping_files/lsoa11_imd19_OSGB1936.csv')
    .select(
        f.col('lsoa11cd').alias('lsoa'),
        f.col('IMDDecil').alias('imd_decile')
    )
)

display(mapping_lsoa_imd)

# COMMAND ----------

mapping_lsoa_region = (
    read_csv_file('./mapping_files/lsoa11_buasd11_bua11_rgn11_best_fit_lookup_england_wales.csv')
    .select(
        f.col('LSOA11CD').alias('lsoa'),
        f.col('RGN11NM').alias('region')
    )
)

display(mapping_lsoa_region)

# COMMAND ----------

# MAGIC %md
# MAGIC # 3 Prepare LSOA multisource

# COMMAND ----------

# Needed in case sources from around the same time disagree on the residence of the individual, then 
lsoa_source_priority = {
    'gdppr': 1,
    'hes_apc': 2,
    'hes_op': 3,
    'hes_ae': 4
}

lsoa_prepared = (
    lsoa_multisource
    .filter(f.col('data_source').isin(list(lsoa_source_priority.keys())))
    .transform(
        map_column_values,
        map_dict=lsoa_source_priority,
        column='data_source', new_column='source_priority'
    )
)

display(lsoa_prepared.limit(100))

# COMMAND ----------

# MAGIC %md
# MAGIC # 4 Prepare Cohort Dates

# COMMAND ----------

cohort_prepared = (
    cohort_loop
    .select(
        'person_id',
        f.col('cohort_entry_end_date').alias('target_date'),
        f.col('date_of_birth').alias('min_date'),
        f.date_add('cohort_entry_end_date', 3*30).alias('max_date')
    )
    .filter("target_date IS NOT NULL")
)

display(cohort_prepared.limit(100))

# COMMAND ----------

# MAGIC %md
# MAGIC # 5 Join, filter and aggregate

# COMMAND ----------


lsoa_joined = (
    cohort_prepared
    .join(
        lsoa_prepared,
        on='person_id', how='inner'
    )
)

_windowpat = Window.partitionBy('person_id', 'lsoa')
_windowrow = Window.partitionBy('person_id').orderBy('lsoa')

lsoa_filtered = (
    lsoa_joined
    .filter(f.col('record_date').between(f.col('min_date'), f.col('max_date')))
    .withColumn('count', f.count(f.col("*")).over(_windowpat))
    .withColumn('row', f.row_number().over(_windowrow))
)

_window = Window.partitionBy('person_id').orderBy('abs_date_diff', 'source_priority', 'date_diff', 'count', 'row')

lsoa_closest = (
    lsoa_filtered
    .withColumn('date_diff', f.datediff('record_date', 'target_date'))
    .withColumn('abs_date_diff', f.abs(f.col('date_diff')))
    .withColumn('rank', f.rank().over(_window))
    .filter(f.col('rank') == 1)
)

lsoa_selected = (
    lsoa_closest
    .select(
        'person_id', 'lsoa',
        f.col('data_source').alias('lsoa_source'),
        f.col('record_date').alias('lsoa_date')
    )
)

lsoa_selected = lsoa_selected.dropDuplicates()
all = lsoa_selected.select(f.count(lsoa_selected.person_id)).show()
distinct = lsoa_selected.select(f.count_distinct(lsoa_selected.person_id)).show()

duplicates = (
    lsoa_closest
    .groupBy("person_id")
    .count()
    .filter(f.col("count")>1))

display(duplicates)

check = (
    lsoa_closest
        .join(
        duplicates,
        on='person_id', how='inner' 
    )
)

display(check)

# COMMAND ----------

# MAGIC %md
# MAGIC # 6 Join IMD and Region

# COMMAND ----------

lsoa_mapped = (
    lsoa_selected
    .join(
        f.broadcast(mapping_lsoa_imd),
        on='lsoa', how='left' 
    )
    .join(
        f.broadcast(mapping_lsoa_region),
        on='lsoa', how='left' 
    )
)



# COMMAND ----------

# MAGIC %md
# MAGIC # 7 Append to cohort

# COMMAND ----------

cohort_lsoa_imd_region = (
    cohort_loop
    .join(
        lsoa_mapped,
        on='person_id', how='left'
    )
)

save_table(cohort_lsoa_imd_region, 'cohort_lsoa_imd_region')

# COMMAND ----------

# MAGIC %md
# MAGIC # 8 Display

# COMMAND ----------

cohort_lsoa_imd_region = load_table('cohort_lsoa_imd_region')
display(cohort_lsoa_imd_region.limit(1000))