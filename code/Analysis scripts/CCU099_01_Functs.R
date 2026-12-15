## Function helper ##
rm(list = ls(all.names = TRUE))
setwd("<FILE PATH>/CCU099")


packages <- c("tidyverse", "broom", "emmeans", "survival", "sandwich", "forestplot", "lmtest", "VennDiagram", "fixest", "data.table")

new_packages <- packages[!(packages %in% installed.packages()[, "Package"])]

if (length(new_packages)) {
  install.packages(new_packages)
}

lapply(packages, library, character.only = TRUE)


#Rounding
round5 <- function(x) {
  ifelse(x<10, 0, round(x / 5) * 5)
}
