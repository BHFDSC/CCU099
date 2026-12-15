# Databricks notebook source
# MAGIC %md
# MAGIC ### Data Checks
# MAGIC
# MAGIC This notebook helps you evaluate the **quality and completeness of the datasets you plan to use** by running a series of data checks across available archive versions. It supports key decisions such as selecting an appropriate study start and end date, based on data coverage, consistency, and lag.
# MAGIC
# MAGIC ⚠️ **The archive versions you choose here will be hardcoded in the following parameters notebook and used throughout the rest of the analysis pipeline.**

# COMMAND ----------

# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

from functions.table_monitoring import data_quality_report, get_latest_archive
from functions import read_json_file

# COMMAND ----------

list((read_json_file(table_mapping_path)).keys())

# COMMAND ----------

# DBTITLE 1,USER INPUT
###############################################################
# USER INPUT REQUIRED                                         #
# Please list the datasets you will be using in your analysis #
# Example: table_name_list = ["hes_ae", "chess"]              #
# You can view all dataset names using:                       #
# list((read_json_file(table_mapping_path)).keys())           #
###############################################################

table_name_list = ["deaths", "gdppr", "hes_apc", "hes_op", "mhsds_v6_mhs001mpi", "primary_care_meds", "nicor_hf", "nicor_hf_v5"]

# COMMAND ----------

get_latest_archive(archive_folders)

# COMMAND ----------

data_quality_report(
    table_name_list = table_name_list,
    outputs_folder = f'{archived_base_path}/{get_latest_archive(archive_folders)}',
    figsize=(20, 20),
    include_text = True
)