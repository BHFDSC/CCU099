# Databricks notebook source
# MAGIC %run ./CCU099_01_project_config

# COMMAND ----------

# MAGIC %run ./CCU099_01_parameters

# COMMAND ----------

from pyspark.sql import functions as f, DataFrame
from pyspark.sql.window import Window
from functions import load_table, save_table, write_csv_file, apply_inclusion_criteria
from functools import reduce

# COMMAND ----------

# MAGIC %md
# MAGIC # 1 Load tables

# COMMAND ----------

cohort = load_table('cohort_lsoa_imd_region')

#Add in firstpriorsmi from SMI script - won't need this if re run all scripts
smi = load_table('cohort_smi')
smi = (
    smi
    .select("person_id", "firstpriorsmihes_date", "firstpriorsmigp_date")
)

cohort = (
    cohort
    .join(
        smi,
        on = "person_id", how="left")

)

#Check it is unique patients

all = cohort.select(f.count(cohort.person_id)).show()
distinct = cohort.select(f.count_distinct(cohort.person_id)).show()

display(cohort.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC # 2 Apply algorithm for determining caseness on 1 Nov 2019

# COMMAND ----------

# Sort out heirarchy of other MH diagnoses

# Take latest of schizophrenia and bipolar disorder, otherwise take psychosis
# Take depression as diagnosis only (not admin codes)

cohort_case = (
    cohort
    .withColumn('mh2019', 
                f.when(f.col('lastpriorschizophrenia_date') < f.col('lastpriorbipolar_date'), "bipolar").otherwise(
                    f.when(f.col('lastpriorschizophrenia_date').isNotNull(), "schizophrenia").otherwise(
                           f.when(f.col('lastpriorbipolar_date').isNotNull(), "bipolar").otherwise(
                                f.when(f.col('lastpriorpsychosis_date').isNotNull(), "psychosis").otherwise(
                                    f.when((f.col('lastpriordepressiongp_date').isNotNull()) & (f.col("anxmoodsh3yr").isNotNull()), "depression").otherwise(
                                        f.when((f.col('lastpriordepressiongp_date').isNotNull()) & (f.col("mhsds3yr")==1), "depression").otherwise(
                                            f.when(f.col('dep3yrhes') == 1, "depression").otherwise(
                                                f.when(f.col('last3yrpd_date') == f.col('last3yrothermh_date'), "personality disorder").otherwise(
                                                    f.when(f.col('last3yrdissociative_date') == f.col('last3yrothermh_date'), "dissociative disorder").otherwise(
                                                        f.when(f.col('last3yrptsd_date') == f.col('last3yrothermh_date'), "ptsd").otherwise(
                                                            f.when(f.col('last3yrocd_date') == f.col('last3yrothermh_date'), "ocd").otherwise(
                                                                f.when(f.col('last3yred_date') == f.col('last3yrothermh_date'), "eating disorder").otherwise(
                                                                     f.when((f.col('mhsds3yr') == 1) & (f.col("med1yr") == 1), "mhsds contact").otherwise(
                                                                         f.when(f.col('lastpriorsmiadmin_date').isNotNull(), "possible smi").otherwise(
                                                                             f.when((f.col('lastpriordepadmingp_date').isNotNull()) & (f.col("anxmoodsh3yr").isNotNull()), "possible depression").otherwise(
                                                                                 f.when((f.col('lastpriordepadmingp_date').isNotNull()) & (f.col("mhsds3yr")==1), "possible depression").otherwise("none")
                ))))))))))))))))
                .withColumn("case2019", 
                            f.when((f.col('mh2019')!= 'none') & (f.col('mh2019') != 'possible depression') & (f.col('mh2019') != 'possible smi'), 1).otherwise(
                                f.when((f.col('mh2019').isNotNull()) & (f.col('mh2019')!= 'none'), 2).otherwise(0))
                            )
                .withColumn("mh2019_date",
                            f.when((f.col("mh2019") == "schizophrenia") | (f.col("mh2019") == "bipolar") |(f.col("mh2019") == "psychosis"), f.col("firstpriorsmi_date")).otherwise(
                                f.when((f.col("mh2019") == "ptsd") | (f.col("mh2019") == "ocd") |(f.col("mh2019") == "eating disorder") | (f.col("mh2019") == "personality disorder") | (f.col("mh2019") == "dissociative disorder"), f.col("firstpriorothermh_date")).otherwise(
                                    f.when((f.col("mh2019") == "mhsds contact"), f.col("first3yrmhsds_date")).otherwise(
                                        f.when((f.col("mh2019") == "depression"), f.least("firstpriordephes_date", "firstpriordepgp_date"))))))
                            )

display(cohort_case.limit(50))

cohort_case.groupBy('mh2019').count().show()
cohort_case.groupBy('case2019').count().show()


# COMMAND ----------

# MAGIC %md
# MAGIC # 3 Run algorithm for sensitivity

# COMMAND ----------

cohort_case_sens = (
    cohort_case
    .withColumn('mh2018', 
                f.when(f.col('lastsensschizophrenia_date') < f.col('lastsensbipolar_date'), "bipolar").otherwise(
                        f.when(f.col('lastsensschizophrenia_date').isNotNull(), "schizophrenia").otherwise(
                           f.when(f.col('lastsensbipolar_date').isNotNull(), "bipolar").otherwise(
                                f.when(f.col('lastsenspsychosis_date').isNotNull(), "psychosis").otherwise(
                                    f.when(f.col('lastsensdep_date').isNotNull(), "depression").otherwise(
                                    f.when(f.col('lastsenspd_date') == f.col('lastsensothermh_date'), "personality disorder").otherwise(
                                        f.when(f.col('lastsensrdissociative_date') == f.col('lastsensothermh_date'), "dissociative disorder").otherwise(
                                            f.when(f.col('lastsensptsd_date') == f.col('lastsensothermh_date'), "ptsd").otherwise(
                                                f.when(f.col('lastsensocd_date') == f.col('lastsensothermh_date'), "ocd").otherwise(
                                                    f.when(f.col('lastsensed_date') == f.col('lastsensothermh_date'), "eating disorder").otherwise("none")
                ))))))))))
                .withColumn("case2018", 
                            f.when(f.col('mh2018') != 'none', 1).otherwise(0)
                )
     .withColumn("mh2018_date",
                 f.when((f.col("mh2018") == "schizophrenia") | (f.col("mh2018") == "bipolar") |(f.col("mh2018") == "psychosis"), f.col("firstpriorsmihes_date")).otherwise(
                                f.when((f.col("mh2018") == "ptsd") | (f.col("mh2018") == "ocd") |(f.col("mh2018") == "eating disorder") | (f.col("mh2018") == "personality disorder") | (f.col("mh2018") == "dissociative disorder"), f.col("firstpriorothermh_date")).otherwise(
                                        f.when((f.col("mh2018") == "depression"), f.col("firstpriordephes_date"))))))
                            

display(cohort_case.limit(50))

display(cohort_case_sens.limit(50))     

cohort_case_sens.groupBy('mh2018').count().show()
cohort_case_sens.groupBy('case2018').count().show()

# COMMAND ----------

# MAGIC %md
# MAGIC # 4 define mental health in follow up to truncate controls

# COMMAND ----------

cohort_case_sens_control = (
    cohort_case_sens
    .withColumn('mhfu1', 
                f.when((f.col('fusmi') == 1) | (f.col('fudephes') == 1) | (f.col('fuothermh') == 1), 1).otherwise(0))
    .withColumn('mhfu2', 
                f.when((f.col('fudepgp')==1) & (f.col('fuanxmoodsh')==1), 1).otherwise(0))
    .withColumn('mhfu3', 
                f.when((f.col('fudepgp')==1) & (f.col('fumhsds')==1), 1).otherwise(0))
    .withColumn('mhfu4', 
                f.when((f.col('priordepgp') ==1) & (f.col('fuanxmoodsh')==1), 1).otherwise(0))
    .withColumn('mhfu5', 
                f.when((f.col('priordepgp') ==1) & (f.col('fumhsds')==1), 1).otherwise(0))
    .withColumn('mhfu6', 
                f.when((f.datediff('firstfudepgp_date', 'last3yranxmoodsh_date') >= 0) & (f.datediff('firstfudepgp_date', 'last3yranxmoodsh_date')<1096), 1).otherwise(0))
    .withColumn('mhfu7', 
                f.when((f.datediff('firstfudepgp_date', 'last3yrmhsds_date') >= 0) & (f.datediff('firstfudepgp_date', 'last3yrmhsds_date')<1096), 1).otherwise(0))
    .withColumn('mhfu8', 
               f.when((f.col('fumhsds') ==1) & (f.col('fumed')==1), 1).otherwise(0))
    .withColumn('mhfu9', 
                 f.when((f.col('mhsds3yr') ==1) & (f.col('fumed')==1), 1).otherwise(0))
    .withColumn('mhfu10', 
                 f.when((f.datediff('firstfumhsds_date', 'last1yrmed_date') >= 0) & (f.datediff('firstfumhsds_date', 'last1yrmed_date')<365), 1).otherwise(0))
    .withColumn("mhfu_date1", 
                            f.when(f.col('mhfu1') == 1, 
                                f.least(f.col("firstfusmi_date"), f.col("firstfudephes_date"), f.col("firstfuothermh_date"))
                                ))
    .withColumn("mhfu_date2", 
                            f.when(f.col('mhfu2') == 1, 
                                f.greatest(f.col("firstfudepgp_date"), f.col("firstfuanxmoodsh_date"))
                                ))
    .withColumn("mhfu_date3", 
                            f.when(f.col('mhfu3') == 1, 
                                f.greatest(f.col("firstfudepgp_date"), f.col("firstfumhsds_date"))
                                ))
    .withColumn("mhfu_date4", 
                            f.when(f.col('mhfu4') == 1, 
                                f.col("firstfumhsds_date")
                                ))
    .withColumn("mhfu_date5", 
                            f.when(f.col('mhfu5') == 1, 
                               f.col("firstfumhsds_date")
                                ))
    .withColumn("mhfu_date6", 
                            f.when(f.col('mhfu6') == 1, 
                                f.col("firstfudepgp_date")
                                ))
    .withColumn("mhfu_date7", 
                            f.when(f.col('mhfu7') == 1, 
                                f.col("firstfudepgp_date")
                                ))
    .withColumn("mhfu_date8", 
                            f.when(f.col('mhfu8') == 1, 
                                f.greatest(f.col("firstfumhsds_date"), f.col("firstfumed_date"))
                                ))
    .withColumn("mhfu_date9", 
                            f.when(f.col('mhfu9') == 1, 
                                f.col("firstfumed_date")
                                ))
    .withColumn("mhfu_date10", 
                            f.when(f.col('mhfu10') == 1, 
                                f.col("firstfumhsds_date"),
                                ))
    .withColumn("mhfu",
               f.when((f.col('mhfu1')==1)|(f.col('mhfu2')==1)|(f.col('mhfu3')==1)|(f.col('mhfu4')==1)|(f.col('mhfu5')==1)|(f.col('mhfu6')==1)|(f.col('mhfu7')==1)|(f.col('mhfu8')==1) |(f.col('mhfu9')==1) |(f.col('mhfu10')==1), 1).otherwise(0))
     .withColumn("mhfu_date",
               f.least(f.col('mhfu_date1'), f.col('mhfu_date2'), f.col('mhfu_date3'), f.col('mhfu_date4'), f.col('mhfu_date5'), f.col('mhfu_date6'), f.col('mhfu_date7'), f.col('mhfu_date8'), f.col('mhfu_date9'), f.col('mhfu_date10'))   
                            )
    .drop("mhfu1","mhfu2", "mhfu3", "mhfu4", "mhfu5", "mhfu6", "mhfu7", "mhfu8", "mhfu9", "mhfu10", "mhfu_date1", "mhfu_date2", "mhfu_date3", "mhfu_date4", "mhfu_date5", "mhfu_date6", "mhfu_date7", "mhfu_date8", "mhfu_date9", "mhfu_date10"))

display(cohort_case_sens_control.limit(50))

                            





# COMMAND ----------

# MAGIC %md
# MAGIC # 5 Do the same for the sensitivity analysis

# COMMAND ----------

cohort_case_sens_control_sens = (
    cohort_case_sens_control
    .withColumn('mhfu1s', 
                f.when((f.col('lastpriorsmihes_date') >=f.col('sens_entry_start_date')) | (f.col('firstfusmihes_date') <=f.col('follow_up_end_date')), 1).otherwise(0))
    .withColumn('mhfu2s', 
                f.when((f.col('last3yrdephes_date') >=f.col('sens_entry_start_date')) | (f.col('firstfudephes_date') <=f.col('follow_up_end_date')), 1).otherwise(0))
    .withColumn('mhfu3s', 
                f.when((f.col('last3yrothermh_date') >=f.col('sens_entry_start_date')) | (f.col('firstfuothermh_date') <=f.col('follow_up_end_date')), 1).otherwise(0))
    .withColumn("mhfu_date1s", 
                            f.when(f.col('mhfu1s') == 1, 
                                f.least(f.col("lastpriorsmi_date"), f.col("firstfusmi_date"))
                                ))
    .withColumn("mhfu_date2s", 
                            f.when(f.col('mhfu2s') == 1, 
                                f.least(f.col("last3yrdephes_date"), f.col("firstfudephes_date"))
                                ))
    .withColumn("mhfu_date3s", 
                            f.when(f.col('mhfu3s') == 1, 
                                f.least(f.col("last3yrothermh_date"), f.col("firstfuothermh_date"))
                                ))
    .withColumn("mhfu_sens",
               f.when((f.col('mhfu1s')==1)|(f.col('mhfu2s')==1)|(f.col('mhfu3s')==1), 1).otherwise(0))
     .withColumn("mhfu_date_sens",
               f.least(f.col('mhfu_date1s'), f.col('mhfu_date2s'), f.col('mhfu_date3s')))
    .drop("mhfu1s","mhfu2s", "mhfu3s", "mhfu_date1s", "mhfu_date2s", "mhfu_date3s"))

display(cohort_case_sens_control_sens.limit(50))

# COMMAND ----------

# MAGIC %md
# MAGIC ## 6 save the results

# COMMAND ----------

save_table(cohort_case_sens_control_sens, 'cohort_flag')

cohort_case_sens_control_sens.crosstab("mhfu", "case2019").show()