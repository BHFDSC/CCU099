# Databricks notebook source
# MAGIC %md
# MAGIC ## Create table directory
# MAGIC
# MAGIC In your curation work you'll often refer to locations of datasets needed, and locations in which your outputs should be saved.
# MAGIC
# MAGIC This notebook creates a handy address book so that your code can simply use the shorthands. It reduces the chances of error, and avoids a lot of duplication and clutter.
# MAGIC
# MAGIC

# COMMAND ----------

# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

# MAGIC %run ./CCU099_01_parameters

# COMMAND ----------

import json
import os
from functions.json_utils import write_json_file

# Database names
# These database names are used in the notebook to access the tables, in order to retrieve the input data, and save output tables. Given each notebook might refer to these multiple times we parameterise the name into a shorthand. Be advised the consortium operates under the same agreement number, but other agreements would likely have their own ref.

db = '<DATABASE>'        # database where raw data if often found
dbc = '<DATABASE>'                # older database where raw and curated data can be found, but no longer written to
dsa = '<DATABASE>'     # database where curated assets are stored, and you will save data to
dss = '<DATABASE>'               # often used to store reference lists

# Project name
# Output tables from your curation pipeline should start with your project name i.e. your CCU number. We as standard name the project folder by the project name anyway, so the below code retrieves it from there.  

project_name = 'CCU099_01'

# Table directory

# As new raw data comes in intermittently, it means the tables in the database exist in different batches. One batch will contain the newest data at the time was created and all the previous iterations. It is therefore important to specify which batch to used based on the archived_on date. New batches will typically result in datasets being updated, but some datasets experience delays and fall out of sync. You can manually change this in the table directory below should this occur.
archive_date = '2026-01-20'

archive_date_underscore = archive_date.replace("-", "_")

table_directory = {
    # --------------------------------------------------------------------------
    # Provisioned datasets
    # --------------------------------------------------------------------------
    # For the purposes of the curation work, these sets are the raw data you might start with - provisioned by NHSE. The below is to have an easy catalogue that your curation notebooks can call upon, a bit like an address book. You might not need all of them so can comment out the ones not of use.
    
    'gdppr': {
        'database': dbc,
        'table_name': '<TABLE NAME>',
        'archive_date': archive_date
    },
    'gdppr_all_versions': {
        'database': dbc,
        'table_name': '<TABLE NAME>',
    },
    'hes_apc': {
        'database': dbc,
        'table_name': '<TABLE NAME>',
        'archive_date': archive_date
    },
    'hes_op': {
        'database': dbc,
        'table_name': '<TABLE NAME>',
        'archive_date': archive_date
    },
    #'hes_ae': {
        #'database': dbc,
        #'table_name': '<TABLE NAME>',
        #'archive_date': archive_date
   # },
   # 'ssnap': {
        #'database': dbc,
        #'table_name': '<TABLE NAME>',
        #'archive_date': archive_date
   # },
   # 'vaccine_status':{
       # 'database': dbc,
       # 'table_name': '<TABLE NAME>',
       # 'archive_date': archive_date
    #},
    #'sgss':{
       # 'database': dbc,
       # 'table_name': '<TABLE NAME>',
        #'archive_date': archive_date
    #},
    #'pillar_2':{
      #  'database': dbc,
        #'table_name': '<TABLE NAME>',
        #'archive_date': archive_date
    #},
    #'sus':{
     #   'database': dbc,
      #  'table_name': '<TABLE NAME>',
       # 'archive_date': archive_date
    #},
    #'chess':{
     #   'database': dbc,
      #  'table_name': '<TABLE NAME>',
       # 'archive_date': archive_date
    #},
    'deaths': {
        'database': dbc,
        'table_name': '<TABLE NAME>',
        'archive_date': archive_date
    },
    'primary_care_meds':{
        'database': dbc,
        'table_name': '<TABLE NAME>',
        'archive_date': '2025-11-04'
    },
    'token_pseudo_id_lookup':{
        'database': dbc,
        'table_name': '<TABLE NAME>',
        'archive_date': archive_date
    },
    'mhsds':{
        'database': dbc,
        'table_name': '<TABLE NAME>',
        'archive_date': archive_date
    },
    'hf5':{
        'database': dbc,
        'table_name': '<TABLE NAME>',
        'archive_date': '2025-04-24'
        },
    'hf4':{
        'database': dbc,
        'table_name': '<TABLE NAME>',
        'archive_date': '2025-04-24'
        },            

    # --------------------------------------------------------------------------
    # HDS Common Tables - Demographics
    # --------------------------------------------------------------------------
    # These tables are pre-curated or semi-curated by the BHFDSC Health Data Science team. In our experience most projects will benefit from some of them - hence the 'common' - but it's unlikely an project will require all of them so again can simply comment out the ones not of use.

    'gdppr_demographics_all_versions': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'gdppr_demographics': {
        'database': dsa,
        'table_name': <TABLE NAME>',
        'max_archive_date': archive_date
    },
    'date_of_birth_multisource': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'date_of_birth_individual': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'sex_multisource': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'sex_individual': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'ethnicity_multisource': {
        'database': dsa,
        'table_name':<TABLE NAME>',
    },
    'ethnicity_individual': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'lsoa_multisource': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'lsoa_individual': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'demographics': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    # --------------------------------------------------------------------------
    # HDS Common Tables - HES-APC 
    # --------------------------------------------------------------------------
    'hes_apc_cips_episodes': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'hes_apc_provider_spells': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'hes_apc_cip_spells': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'hes_apc_diagnosis': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    #'hes_apc_procedure': {
     #   'database': dsa,
      #  'table_name': <TABLE NAME>',
    #},
    # --------------------------------------------------------------------------
    # HDS Common Tables - ONS Deaths
    # --------------------------------------------------------------------------
    'deaths_single': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    'deaths_cause_of_death': {
        'database': dsa,
        'table_name': <TABLE NAME>',
    },
    # --------------------------------------------------------------------------
    # HDS Common Tables - Covid-19
    # --------------------------------------------------------------------------
  #  'covid_positive': {
   #     'database': dsa,
    #    'table_name': <TABLE NAME>',
    #},
    
    # --------------------------------------------------------------------------
    # Project tables
    # --------------------------------------------------------------------------
    # The above tables are datasets that will only but inputted into the pipeline - you will not output to them. The below are the tables names and locations that are outputted by your pipeline. For this demonstration pipeline, the following catalogue makes sense, however for repurposing this pipeline to other projects, you will likely want to change the names. We strongly recommend keeping the naming conventions though.

    # D04-person_id_and_demographics

    'cohort_demographics': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_demographics',
    },

    #D04-prepare_nicr_nhfa

        'nhfa_final': {
        'database': dsa,
        'table_name': f'{project_name}__nhfa_final',
    },

    # D05

    'prior_smi_events': {
        'database': dsa,
        'table_name': f'{project_name}__prior_smi_events'
    },

    'prior_smi_earliest': {
        'database': dsa,
        'table_name': f'{project_name}__prior_smi_earliest'
    },

    'cohort_smi': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_smi'
    },

    'cohort_depr': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_depr'
    },
        
    'cohort_other': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_other'
    },

    'cohort_anx': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_anx'
    },

    'cohort_mhsds': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_mhsds'
    },

    'cohort_meds': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_meds'
    },

    'cohort_dementia': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_dementia'
    },

    'cohort_hf': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_hf'
    },

    'cohort_comorb': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_comorb'
    },

    'cohort_loop': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_loop'
    },

    # D07-lsoa_imd_region

    'cohort_lsoa_imd_region': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_lsoa_imd_region'
    },

    # D08-cohort_inclusion

    'cohort_flag': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_flag'
    },

    'cohort_filtered': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_filtered'
    },

    'cohort_filtered_sens': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_filtered_sens'
    },

    'inclusion_flowchart': {
        'database': dsa,
        'table_name': f'{project_name}__inclusion_flowchart'
    },

    'sens_flowchart': {
        'database': dsa,
        'table_name': f'{project_name}__inclusion_sens_flowchart'
    },

  # D08-merge


    'join_1': {
        'database': dsa,
        'table_name': f'{project_name}__join_1'
    },
        
    # D09b-comorbidities
    'cohort_comorbs': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_comorbs'
    },

    # D11-combine_tables

    'cohort_matched': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_matched'
    },

    # D11-combine_tables

    'cohort_final': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_matched_sens'
    },
    # D11-combine_tables

    'cohort_final_hf': {
        'database': dsa,
        'table_name': f'{project_name}__cohort_final_hf'
    }
}

# Write table_directory
write_json_file(table_directory, path = './config/table_directory.json')