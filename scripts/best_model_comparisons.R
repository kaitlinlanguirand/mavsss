# This script relies on the assumption that several subdirectories from the Google Drive folder
# have been downloaded and placed at the root of the git repo ('mavsss/'), although we keep them
# untracked due to their size. The local versions of these subdirectories are named as follows:
#
# 'LongRuns/Results - logs only' -> 'rjMCMC_long'
#     - Note that the log file for the Maidment_etal_2006a dataset was missing from this
#       subdirectory; instead, it was present in 'LongRuns/LongRuns complete output'. We copied
#       it from there to keep all the log files together.
# 'SteppingStoneResults/Large Number Small Stones' -> 'LNSS'
# 'SteppingStoneResults/Small Number Large Stones' -> 'SNLS'
# 'SteppingStoneResults/Small Number Small Stones' -> 'SNSS'

library(ggplot2)

setwd("~/Grive/mavsss/")

disc <- read.csv("Long_rjMCMC_vs_LNSS_discordant_datasets.csv")[, 1]

extract.LNLS <- function(dataset_name, alpha) {
  dataset_id <- gsub(".nex.clean", "", dataset_name)
  alpha_tag <- gsub("\\.", "", alpha)
  ssf_path <- system( paste0('find output/LNLS -name "', dataset_id, '_alpha', alpha_tag, '.ss"'),
                      intern = T )
  ssf <- readLines(ssf_path)
  ml_est <- as.numeric( ssf[1] )
  return(ml_est)
}

extract.other.SS <- function(analysis, dataset_name, alpha) {
  alpha_tag <- gsub("\\.", "", alpha)
  model_index <- which(c(0.05, 0.2, 1, 2, 10, 1000) == alpha)
  model_subdir <- paste0(tolower(analysis), "_m", model_index)
  
  # The naming of dataset-specific subfolders is inconsistent: for some models, these preserve
  # the ".nex.clean" extension; for others, they do not.
  prelim_path <- paste0(analysis, '/', model_subdir, '/', dataset_name, '/file.ss')
  dataset_id <- gsub(".nex.clean", "", dataset_name)
  ssf_path <- ifelse(file.exists(prelim_path), prelim_path,
                     paste0(analysis, '/', model_subdir, '/', dataset_id, '/file.ss'))
  
  ssf <- readLines(ssf_path)
  ml_est <- as.numeric( ssf[1] )
  return(ml_est)
}

extract.rjMCMC.PP <- function(dataset_name, alpha) {
  logf <- read.table( paste0("rjMCMC_long/", dataset_name, ".log"), header = T )
  pp <- sum(logf$alpha_dir == alpha) / nrow(logf)
  return(pp)
}

get.best.model.LNLS <- function(dataset_name) {
  alpha_dirs <- c(0.05, 0.2, 1, 2, 10, 1000)
  mls <- sapply(alpha_dirs, \(x) extract.LNLS(dataset_name, x))
  best_model_ind <- which.max(mls)
  return(best_model_ind)
}

get.best.model.other.SS <- function(analysis, dataset_name) {
  alpha_dirs <- c(0.05, 0.2, 1, 2, 10, 1000)
  mls <- sapply(alpha_dirs, \(x) extract.other.SS(analysis, dataset_name, x))
  best_model_ind <- which.max(mls)
  return(best_model_ind)
}

get.best.model.rjMCMC <- function(dataset_name) {
  alpha_dirs <- c(0.05, 0.2, 1, 2, 10, 1000)
  pps <- sapply(alpha_dirs, \(x) extract.rjMCMC.PP(dataset_name, x))
  best_model_ind <- which.max(pps)
  return(best_model_ind)
}

get.overlapping.datasets <- function(analysis) {
  model_subdir <- paste0(tolower(analysis), "_m", 1:6)
  
  # It's not enough to simply list all existing dataset-specific subfolders, because not all
  # of them contain the *.ss file we need for comparisons.
  all_files <- Map(\(x) system( paste0('find ', analysis, '/', x, ' -name "*.ss"'), intern = T ),
                   x = model_subdir)
  
  # We account for the inconsistent naming of dataset-specific subfolders by stripping them
  # of the extension before further comparisons.
  all_files <- Map(\(x) sapply( strsplit(x, "/"), \(y) gsub(".nex.clean", "", y[3]) ),
                   x = all_files)
  overlap <- Reduce(intersect, all_files)
  
  # Next, we check which ones of these are on our list:
  disc <- read.csv("Long_rjMCMC_vs_LNSS_discordant_datasets.csv")[, 1]
  disc <- gsub(".nex.clean", "", disc)
  
  return( intersect(overlap, disc) )
}

agreement.heatmap <- function(df, title = "Bayes Factor–Based Model Selection Agreement") {
  trt <- names(df)
  grid <- expand.grid(x = trt, y = trt, stringsAsFactors = F)
  
  pct <- Map(\(a, b) 100 * sum(df[[a]] == df[[b]]) / nrow(df), a = grid$x, b = grid$y)
  
  grid$pct   <- unlist(pct)
  grid$label <- sprintf("%.1f%%\n(n=%d)", grid$pct, nrow(df))
  grid$x <- factor(grid$x, levels = trt)
  grid$y <- factor(grid$y, levels = rev(trt))   # first treatment on top
  
  ggplot(grid, aes(x, y, fill = pct)) +
    geom_tile(colour = "white", linewidth = 0.5) +
    geom_text(aes(label = label), size = 4, lineheight = 1.2) +
    scale_fill_gradient(low = "white", high = "lightblue", limits = c(0, 100),
                        na.value = "white", name = "Agreement (%)") +
    labs(x = NULL, y = NULL, title = title) +
    theme_minimal(base_size = 13) +
    theme(panel.grid  = element_blank(),
          axis.text.x = element_text(angle = 35, hjust = 1),
          plot.title  = element_text(hjust = 0.5))
}

# The only two analyses we can compare for all 67 datasets on the list are rjMCMC_long and LNLS
lnls_rjl <- data.frame(LNLS = sapply(disc, get.best.model.LNLS),
                       rjMCMC_long = sapply(disc, get.best.model.rjMCMC))

# % agreement
sum(lnls_rjl$LNLS == lnls_rjl$rjMCMC_long) / nrow(lnls_rjl)

# Let's see how many comparisons we get with the other analyses as well. Note that for SNLS,
# there is no point in even trying, since models 1 and 2 were never run.
lnss_dsets <- paste0( get.overlapping.datasets("LNSS"), ".nex.clean" )
snss_dsets <- paste0( get.overlapping.datasets("SNSS"), ".nex.clean" )
all_four <- intersect(lnss_dsets, snss_dsets)

# Make the corresponding comparison frames
lnss_lnls_rjl <- data.frame(LNSS = sapply(lnss_dsets, \(x) get.best.model.other.SS("LNSS", x)),
                            LNLS = sapply(lnss_dsets, get.best.model.LNLS),
                            rjMCMC_long = sapply(lnss_dsets, get.best.model.rjMCMC))

snss_lnls_rjl <- data.frame(SNSS = sapply(snss_dsets, \(x) get.best.model.other.SS("SNSS", x)),
                            LNLS = sapply(snss_dsets, get.best.model.LNLS),
                            rjMCMC_long = sapply(snss_dsets, get.best.model.rjMCMC))

all_four_df <- data.frame(SNSS = sapply(all_four, \(x) get.best.model.other.SS("SNSS", x)),
                          LNSS = sapply(all_four, \(x) get.best.model.other.SS("LNSS", x)),
                          LNLS = sapply(all_four, get.best.model.LNLS),
                          rjMCMC_long = sapply(all_four, get.best.model.rjMCMC))

# Generate plots
agreement.heatmap(lnss_lnls_rjl)
agreement.heatmap(snss_lnls_rjl)
agreement.heatmap(all_four_df)