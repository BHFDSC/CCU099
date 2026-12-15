source("<FILE PATH>/CCU099_01_Functs.R")

# load("outputs/ModelSensInt.Rdata")
# 
# WT<-lapply(seq_along(FitInt), function(i){
#   m<-FitInt[[i]]
#   interaction_terms <- names(coef(m))[grepl(":", names(coef(m)))]
#   w<-wald(m, interaction_terms)
#   wald_df <- data.frame(
#     statistic = w$stat,
#     df = w$df1,
#     p_value = w$p)
#   })
# 
# save(WT, file = "outputs/SensMainWT.Rdata")
# write.csv(WT, "outputs/SensMain_WT.csv")

load("outputs/ModelSensintMH.Rdata")

WTMH<-lapply(seq_along(FitInt), function(i){
  m<-FitInt[[i]]
  interaction_terms <- names(coef(m))[grepl(":", names(coef(m)))]
  w<-wald(m, interaction_terms)
  wald_df <- data.frame(
    statistic = w$stat,
    df = w$df1,
    p_value = w$p)
})

save(WTMH, file = "outputs/SensMHWT.Rdata")
write.csv(WTMH, "outputs/SensMH_WT.csv")

load("outputs/ModelSensIntIMD.Rdata")

WTIMD<-lapply(seq_along(FitInt), function(i){
  m<-FitInt[[i]]
  interaction_terms <- names(coef(m))[grepl(":", names(coef(m)))]
  w<-wald(m, interaction_terms)
  wald_df <- data.frame(
    statistic = w$stat,
    df = w$df1,
    p_value = w$p)
})

save(WTIMD, file = "outputs/SensIMD_WT.Rdata")
write.csv(WTIMD, "outputs/SensIMD_WT.csv")





