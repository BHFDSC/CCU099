# Sankey plots for BHF study####

library(alluvial)
library(tidyverse)
library(ComplexUpset)
library(gridExtra)


Sankey<-read.csv("<FILE PATH>/Sep 2026/sankeyAll.csv")

SankeyCase<-read.csv("<FILE PATH>/Sep 2026/sankeyCase.csv")

SankeySchiz<-read.csv("<FILE PATH>/Sep 2026/sankeySchiz.csv")

Sankey<-select(Sankey, -X, -count_1, -count_2, -count_3, freq=count_4)
Sankey$source_2[is.na(Sankey$source_2)]<-Sankey$source_1[is.na(Sankey$source_2)]
Sankey$source_3[is.na(Sankey$source_3)]<-Sankey$source_2[is.na(Sankey$source_3)]
Sankey$source_4[is.na(Sankey$source_4)]<-Sankey$source_3[is.na(Sankey$source_4)]

Sankey<-Sankey%>%
  mutate(source_1 = case_when(source_1!="GP"& source_1!="HES" & source_1!="NHFA" & source_1!="Death" ~ "Other",
                              TRUE ~ source_1),
         source_2 = case_when(source_2!="GP"& source_2!="HES" & source_2!="NHFA" & source_2!="Death" ~ "Other",
                              TRUE ~ source_2),
         source_3 = case_when(source_3!="GP"& source_3!="HES" & source_3!="NHFA" & source_3!="Death" ~ "Other",
                              TRUE ~ source_3),
         source_4 = case_when(source_4!="GP"& source_4!="HES" & source_4!="NHFA" & source_4!="Death" ~ "Other",
                              TRUE ~ source_4))%>%
  
  group_by(source_1, source_2, source_3, source_4)%>%
  mutate(freq = sum(as.numeric(freq)))%>%
  distinct()%>%
  mutate(source_1 = factor(source_1, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_2 = factor(source_2, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_3 = factor(source_3, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_4 = factor(source_4, levels = c("GP", "HES", "NHFA", "Death", "Other")))%>%
  arrange(source_1, source_2, source_3, source_4)

         
alluvial(Sankey[,1:4], col=case_when(Sankey$source_1 == "GP" ~ "red",
                               Sankey$source_1== "HES" ~ "blue",
                               Sankey$source_1== "NHFA" ~ "green",
                               Sankey$source_1== "Death" ~ "orange",
                                    TRUE ~ "grey"),freq=Sankey$freq, border=NA)

# Control
Control<-filter(SankeyCase, case2019==0)
Control<-select(Control, -count_1, -count_2, -count_3, freq=count_4)
Control$source_2[is.na(Control$source_2)]<-Control$source_1[is.na(Control$source_2)]
Control$source_3[is.na(Control$source_3)]<-Control$source_2[is.na(Control$source_3)]
Control$source_4[is.na(Control$source_4)]<-Control$source_3[is.na(Control$source_4)]

Control<-Control%>%
  mutate(source_1 = case_when(source_1!="GP"& source_1!="HES" & source_1!="NHFA" & source_1!="Death" ~ "Other",
                              TRUE ~ source_1),
         source_2 = case_when(source_2!="GP"& source_2!="HES" & source_2!="NHFA" & source_2!="Death" ~ "Other",
                              TRUE ~ source_2),
         source_3 = case_when(source_3!="GP"& source_3!="HES" & source_3!="NHFA" & source_3!="Death" ~ "Other",
                              TRUE ~ source_3),
         source_4 = case_when(source_4!="GP"& source_4!="HES" & source_4!="NHFA" & source_4!="Death" ~ "Other",
                              TRUE ~ source_4))%>%
  group_by(source_1, source_2, source_3, source_4)%>%
  mutate(freq = sum(as.numeric(freq)))%>%
  distinct()%>%
  mutate(source_1 = factor(source_1, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_2 = factor(source_2, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_3 = factor(source_3, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_4 = factor(source_4, levels = c("GP", "HES", "NHFA", "Death", "Other")))%>%
  arrange(source_1, source_2, source_3, source_4)


# Case
Case<-filter(SankeyCase, case2019==1)
Case<-select(Case, -count_1, -count_2, -count_3, freq=count_4)
Case$source_2[is.na(Case$source_2)]<-Case$source_1[is.na(Case$source_2)]
Case$source_3[is.na(Case$source_3)]<-Case$source_2[is.na(Case$source_3)]
Case$source_4[is.na(Case$source_4)]<-Case$source_3[is.na(Case$source_4)]

Case<-Case%>%
  mutate(source_1 = case_when(source_1!="GP"& source_1!="HES" & source_1!="NHFA" & source_1!="Death" ~ "Other",
                              TRUE ~ source_1),
         source_2 = case_when(source_2!="GP"& source_2!="HES" & source_2!="NHFA" & source_2!="Death" ~ "Other",
                              TRUE ~ source_2),
         source_3 = case_when(source_3!="GP"& source_3!="HES" & source_3!="NHFA" & source_3!="Death" ~ "Other",
                              TRUE ~ source_3),
         source_4 = case_when(source_4!="GP"& source_4!="HES" & source_4!="NHFA" & source_4!="Death" ~ "Other",
                              TRUE ~ source_4))%>%
  group_by(source_1, source_2, source_3, source_4)%>%
  mutate(freq = sum(as.numeric(freq)))%>%
  distinct()%>%
  mutate(source_1 = factor(source_1, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_2 = factor(source_2, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_3 = factor(source_3, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_4 = factor(source_4, levels = c("GP", "HES", "NHFA", "Death", "Other")))%>%
  arrange(source_1, source_2, source_3, source_4)


par(mfrow = c(1, 2), mar = c(4, 2, 3, 2))

alluvial(Case[,1:4], col=case_when(Case$source_1 == "GP" ~ "red",
                                   Case$source_1== "HES" ~ "blue",
                                   Case$source_1== "NHFA" ~ "green",
                                   Case$source_1== "Death" ~ "orange",
                                   TRUE ~ "grey"),freq=Case$freq, border=NA)

mtext("SCMI", side = 3, line = 1, font = 2, cex = 1.2)

alluvial(Control[,1:4], col=case_when(Control$source_1 == "GP" ~ "red",
                                                    Control$source_1== "HES" ~ "blue",
                                                    Control$source_1== "NHFA" ~ "green",
                                                    Control$source_1== "Death" ~ "orange",
                                                    TRUE ~ "grey"),freq=Control$freq, border=NA)

mtext("No SCMI", side = 3, line = 1, font = 2, cex = 1.2)

# Reset plotting layout
par(mfrow = c(1, 1))

# Schiz
Schiz<-SankeySchiz
Schiz<-select(Schiz, -X, -count_1, -count_2, -count_3, freq=count_4)
Schiz$source_2[is.na(Schiz$source_2)]<-Schiz$source_1[is.na(Schiz$source_2)]
Schiz$source_3[is.na(Schiz$source_3)]<-Schiz$source_2[is.na(Schiz$source_3)]
Schiz$source_4[is.na(Schiz$source_4)]<-Schiz$source_3[is.na(Schiz$source_4)]

Schiz<-Schiz%>%
  mutate(source_1 = case_when(source_1!="GP"& source_1!="HES" & source_1!="NHFA" & source_1!="Death" ~ "Other",
                              TRUE ~ source_1),
         source_2 = case_when(source_2!="GP"& source_2!="HES" & source_2!="NHFA" & source_2!="Death" ~ "Other",
                              TRUE ~ source_2),
         source_3 = case_when(source_3!="GP"& source_3!="HES" & source_3!="NHFA" & source_3!="Death" ~ "Other",
                              TRUE ~ source_3),
         source_4 = case_when(source_4!="GP"& source_4!="HES" & source_4!="NHFA" & source_4!="Death" ~ "Other",
                              TRUE ~ source_4))%>%
  group_by(source_1, source_2, source_3, source_4)%>%
  mutate(freq = sum(as.numeric(freq)))%>%
  distinct()%>%
  mutate(source_1 = factor(source_1, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_2 = factor(source_2, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_3 = factor(source_3, levels = c("GP", "HES", "NHFA", "Death", "Other")),
         source_4 = factor(source_4, levels = c("GP", "HES", "NHFA", "Death", "Other")))%>%
  arrange(source_1, source_2, source_3, source_4)


sum(Schiz$freq)

alluvial(Schiz[,1:4], col=case_when(Schiz$source_1 == "GP" ~ "red",
                                      Schiz$source_1== "HES" ~ "blue",
                                      Schiz$source_1== "NHFA" ~ "green",
                                      Schiz$source_1== "Death" ~ "orange",
                                      TRUE ~ "grey"),freq=Schiz$freq, border=NA)

# Upset plots

VennCase<-read.csv("<FILE PATH>/Sep 2026/VennCase.csv")

combination_lookup <- tibble::tribble(
  ~combination,                 ~GP, ~HES, ~NHFA, ~Death,
  "EverAll",                       1,       1,       1,        1,
  "EverDeath",                     0,       0,       0,        1,
  "EverGP",                    1,       0,       0,        0,
  "EverGPDeath",                1,       0,       0,        1,
  "EverGPHES",                 1,       1,       0,        0,
  "EverGPHESDeath",                1,       1,       0,        1,
  "EverGPHESNHFA",             1,       1,       1,        0,
  "EverGPNHFA",              1,       0,       1,        0,
  "EverGPNHFADeath",           1,       0,       1,        1,
  "EverHES",          0,       1,       0,        0,
  "EverHESDeath",      0,       1,       0,        1,
  "EverHESNHFA",   0,       1,       1,        0,
  "EverHESNHFADeath",  0,       1,       1,        1,
  "EverNHFA",0,       0,       1,        0,
  "EverNHFADeath",                  0,       0,       1,        1
)

Upset <- VennCase %>%
  filter(case2019!="schizophrenia")%>%
  pivot_longer(
    cols = -case2019,
    names_to = "combination",
    values_to = "n"
  ) %>%
  left_join(combination_lookup, by = "combination")

UpsetPat <- Upset %>%
  mutate(
    case2019 = factor(
      case2019,
      levels = c("0", "1"),
      labels = c("no SCMI", "SCMI")
    )
  )%>%
  filter(n > 0) %>%
  slice(rep(row_number(), n)) %>%
  select(case2019, GP, HES, NHFA, Death)%>%
  group_by(case2019) %>%
  mutate(case_n = n()) %>%
  ungroup()

upset(
  UpsetPat,
  intersect = c("Death", "NHFA", "HES", "GP"),
  sort_sets = FALSE,
  base_annotations = list(
    "Intersection size" = (
      ggplot(
        mapping = aes(
          x = intersection,
          fill = case2019,
          group = case2019
        )
      ) +
        geom_bar(
          aes(y = after_stat(prop)),
          stat = "count",
          position = position_dodge(width = 0.8),
          width = 0.7
        ) +
        scale_fill_manual(
          name = "SCMI status",
          values = c(
            "no SCMI" = "#F8766D",
            "SCMI" = "#00BFC4"
          )
        )+
        scale_y_continuous(
          labels = scales::percent_format(accuracy = 1)
        ) +
        ylab("Percentage mutually exclusive")
    )
  ),
  
  set_sizes = (
    upset_set_size(
      geom = geom_bar(
        aes(
          fill = case2019,
          x = group,
          group = case2019,
          weight = 1 / case_n
        ),
        position = position_dodge(width = 0.8),
        width = 0.7,
        show.legend = FALSE
      ), position = "left"
    ) +
      scale_y_reverse(
        labels = scales::percent_format(accuracy = 1)
      ) +
      ylab("Percentage ever recorded")+
      scale_fill_manual(
        name = "SCMI status",
        values = c(
          "no SCMI" = "#F8766D",
          "SCMI" = "#00BFC4"
        )
  )
)) 


Upset2 <- VennCase %>%
  filter(case2019!="1")%>%
  pivot_longer(
    cols = -case2019,
    names_to = "combination",
    values_to = "n"
  ) %>%
  left_join(combination_lookup, by = "combination")

UpsetPat2 <- Upset2 %>%
  mutate(
    case2019 = factor(
      case2019,
      levels = c("0", "schizophrenia"),
      labels = c("no SCMI", "Schizophrenia")
    )
  )%>%
  filter(n > 0) %>%
  slice(rep(row_number(), n)) %>%
  select(case2019, GP, HES, NHFA, Death)%>%
  group_by(case2019) %>%
  mutate(case_n = n()) %>%
  ungroup()

upset(
  UpsetPat2,
  intersect = c("Death", "NHFA", "HES", "GP"),
  sort_sets = FALSE,
  base_annotations = list(
    "Intersection size" = (
      ggplot(
        mapping = aes(
          x = intersection,
          fill = case2019,
          group = case2019
        )
      ) +
        geom_bar(
          aes(y = after_stat(prop)),
          stat = "count",
          position = position_dodge(width = 0.8),
          width = 0.7
        ) +
        scale_fill_manual(
          name = "SCMI status",
          values = c(
            "no SCMI" = "#F8766D",
            "Schizophrenia" = "#00BFC4"
          )
        )+
        scale_y_continuous(
          labels = scales::percent_format(accuracy = 1)
        ) +
        ylab("Percentage mutually exclusive")
    )
  ),
  
  set_sizes = (
    upset_set_size(
      geom = geom_bar(
        aes(
          fill = case2019,
          x = group,
          group = case2019,
          weight = 1 / case_n
        ),
        position = position_dodge(width = 0.8),
        width = 0.7,
        show.legend = FALSE
      ), position = "left"
    ) +
      scale_y_reverse(
        labels = scales::percent_format(accuracy = 1)
      ) +
      ylab("Percentage ever recorded")+
      scale_fill_manual(
        name = "SCMI status",
        values = c(
          "no SCMI" = "#F8766D",
          "Schizophrenia" = "#00BFC4"
        )
      )
  ))










                                    