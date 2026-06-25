
install.packages("FactoMineR")
install.packages("factoextra")
install.packages("Rtsne")
install.packages("cluster")
install.packages("dendextend")
install.packages("WriteXLS")
install.packages("autouse")
install.packages("optic")
install.packages("clusterSim")
install.packages("fpc")
install.packages("ppclust")
install.packages("fclust")
install.packages("ClusterR")
install.packages("fclust")
install.packages("openxlsx")
install.packages("clue")
install.packages("mclust")
install.packages("patchwork")

library(FactoMineR)
library(factoextra)
library(Rtsne)
library(cluster)      # For silhouette scores
library(dendextend)   # For dendrogram manipulation (optional)
library(ggplot2)
library(WriteXLS)
library(optic)
library(dbscan)
library(clusterSim)
library(fpc)
library(ppclust)
library(ClusterR)
library(fclust)
library(openxlsx)
library(clue)
library(dplyr)
library(purrr)
library(haven)
library(mclust)
library(dplyr)
library(patchwork)

Path<-"..."
par(ask=FALSE)
options(bitmapType = 'cairo')

################################################################################
# Rank and select candidate k per method (simplified)
################################################################################
rank_internal_metrics <- function(results) {
  methods <- c("hc", "km", "fuzzy")
  k_vals <- names(results)
  
  ranks_list <- list()
  
  for (method in methods) {
    method_metrics <- data.frame()
    
    for (k in k_vals) {
      metrics <- c(
        results[[k]][[method]]$sil,
        results[[k]][[method]]$dbi,
        results[[k]][[method]]$chi
      )
      
      method_metrics <- rbind(method_metrics,
                              data.frame(
                                k = as.integer(k),
                                sil = metrics[1],
                                dbi = metrics[2],
                                chi = metrics[3]
                              ))
    }
    
    method_metrics <- method_metrics %>%
      mutate(
        rank_sil = rank(-sil),
        rank_dbi = rank(dbi),
        rank_chi = rank(-chi),
        combined_rank = rank_sil + rank_dbi + rank_chi
      )
    
    ranks_list[[method]] <- method_metrics
  }
  return(ranks_list)
}

################################################################################
# Compute stability between methods (pairwise comparison)
################################################################################
compute_method_stability <- function(results) {
  methods <- c("hc", "km", "fuzzy")
  k_vals <- names(results)
  
  stability_summary <- data.frame()
  
  for (k in k_vals) {
    for (i in 1:(length(methods)-1)) {
      for (j in (i+1):length(methods)) {
        m1 <- methods[i]
        m2 <- methods[j]
        
        cl1 <- results[[k]][[m1]]$clusters
        cl2 <- results[[k]][[m2]]$clusters
        
        if(length(cl1) == length(cl2)) {
          ari <- adjustedRandIndex(cl1, cl2)
          stability_summary <- rbind(stability_summary,
                                     data.frame(k = as.integer(k),
                                                method1 = m1,
                                                method2 = m2,
                                                ari = ari))
        }
      }
    }
  }
  return(stability_summary)
}

################################################################################
# Select best configuration (simplified)
################################################################################
select_best_config <- function(ranks_list, stability_summary) {
  best_candidates <- data.frame()
  
  for (method in names(ranks_list)) {
    ranks_df <- ranks_list[[method]]
    
    # Get stability scores involving this method
    method_stability <- stability_summary %>%
      filter(method1 == method | method2 == method) %>%
      group_by(k) %>%
      summarise(mean_ari = mean(ari), .groups = "drop")
    
    for (i in 1:nrow(ranks_df)) {
      k_val <- ranks_df$k[i]
      ari_val <- method_stability$mean_ari[method_stability$k == k_val]
      
      best_candidates <- rbind(best_candidates,
                               data.frame(
                                 method = method,
                                 k = k_val,
                                 combined_rank = ranks_df$combined_rank[i],
                                 ari_stability = ifelse(length(ari_val) > 0, ari_val, NA)
                               ))
    }
  }
  
  # Normalize and score
  best_candidates <- best_candidates %>%
    mutate(
      rank_scaled = scale(-combined_rank),
      ari_scaled = ifelse(is.na(ari_stability), 0, scale(ari_stability)),
      final_score = 0.5 * rank_scaled + 0.5 * ari_scaled
    ) %>%
    arrange(desc(final_score))
  
  return(best_candidates)
}

################################################################################
# Excel Export Evaluation Function ---
################################################################################
save_evaluation_results <- function(results, ranks, ari_stability, best_config, filename) {
  wb <- createWorkbook()
  
  # 1. Save raw metrics
  metrics_list <- list()
  for (k in names(results)) {
      for (method in c("hc", "km", "fuzzy")) {
        metrics <- results[[k]][[method]]
        metrics_list[[paste0("k", k, "_", method)]] <- 
          data.frame(
            k = k,
            method = method,
            sil = metrics$sil,
            dbi = metrics$dbi,
            chi = metrics$chi
            #fsil = ifelse(method == "fuzzy", metrics$fsil, NA),
            #xb = ifelse(method == "fuzzy", metrics$xb, NA)
          )
      }
    }
  metrics_df <- do.call(rbind, metrics_list)
  addWorksheet(wb, "Metrics")
  writeData(wb, "Metrics", metrics_df)
  
  # 2. Save ranks
  ranks_df <- do.call(rbind, lapply(names(ranks), function(method) {
    cbind(method = method, ranks[[method]])
  }))
  addWorksheet(wb, "Ranks")
  writeData(wb, "Ranks", ranks_df)
  
  # 3. Save ARI stability
  addWorksheet(wb, "ARI_Stability")
  writeData(wb, "ARI_Stability", ari_stability)
  
  # 4. Save best configuration
  addWorksheet(wb, "Best_Configuration")
  writeData(wb, "Best_Configuration", best_config)
  
  saveWorkbook(wb, filename, overwrite = TRUE)
}


################################################################################
# Function to extract optimal cluster assignments for each clustering method
################################################################################
save_optimal_clusters <- function(results, best_config, IDdata,filename) {
  orderconfig <- best_config[order(best_config$method, -best_config$final_score),]
  best_per_method <- orderconfig[!duplicated(orderconfig$method),]
  print(best_per_method )
  
  optimal_clusters <- list()
  
  for (i in 1:nrow(best_per_method)) {
    method <- best_per_method$method[i]
    best_k <- best_per_method$k[i]
    
    optimal_clusters[[paste0(method, "_k", best_k)]] <- 
      results[[as.character(best_k)]][[method]]$clusters
  }  
   
  clusterresult <- data.frame(IDdata)
  for (cluster_name in names(optimal_clusters)) {
      clusterresult[[cluster_name]] <- optimal_clusters[[cluster_name]] 
    }
    
  write.table(clusterresult,
              file=filename,
              sep="\t", row.names=FALSE, quote=FALSE)
  
  return(optimal_clusters)
}




################################################################################
# Function to plot optimal cluster assignments for each clustering method
################################################################################
plot_optimal_tsne <- function(data_matrix,optimal_clusters, best_config, output_dir) {
  orderconfig <- best_config[order(best_config$method, -best_config$final_score),]
  best_per_method <- orderconfig[!duplicated(orderconfig$method),]
  
  plot_list <- list()
  
  clusterresults <- list() 
  
  for (i in 1:length(optimal_clusters)) {
    method_name <- names(optimal_clusters)[i]
    clusters <- optimal_clusters[[i]]
    
    plot_data <- data.frame(
      tSNE1 = data_matrix[, 1],
      tSNE2 = data_matrix[, 2],
      cluster = factor(clusters)
    )
    
    p<-ggplot(plot_data, aes(x = tSNE1, y = tSNE2, color = cluster)) +
      geom_point(alpha = 0.6, size = 1.5) +
      labs(title = paste0(switch(strsplit(method_name, "_")[[1]][1],
                                 "hc" = "Hierarchical",
                                 "km" = "K-medoids",
                                 "fuzzy" = "Fuzzy"),
                          " Clustering (k=", best_per_method$k[i], ")"),
           color = "Cluster") +
      theme_minimal() +
      theme(legend.position = "none",
            plot.title=element_text(size=10))
    
    plot_list[[i]] <-p
    ggsave(filename=paste0(output_dir,"tsne_",method_name,".png"), device="png",
           plot=p,height=4, width=6, units="in",dpi=300)
  }
  
  # Arrange plots in a grid
  combined_plot <- wrap_plots(plot_list, ncol=3)+
    plot_annotation()
  #gridExtra::grid.arrange(grobs = plots, ncol = min(3, length(plots)))
  ggsave(filename=paste0(output_dir,"tsne_allmethods.png"), device="png",
         height=5, width=12, units="in",dpi=300)
  print(combined_plot)
}



################################################################################
# --- MAIN EXECUTION ---
#################################################################################
rawdata <- ...
resultpath <-"/mnt/bmh01-rds/Wang_GPFF/R/Test/"
rawdata <- "/mnt/bmh01-rds/Wang_GPFF/THF 1perc High cost patients_totalcare.dta"


  df <- read_stata(rawdata)
  df.active <- df[, 1:163]
  
  head(df.active,3)

# Run t-SNE on 100 MCA components
set.seed(123456)
mca_result <- MCA(df.active, ncp = 100, method="burt", graph = FALSE)
write.infile(mca_result$var, 
             paste0(resultpath, "mca_var.txt"), 
             sep = "\t") # Save results in txt
mca_coords <- data.frame(mca_result$ind$coord,df[,164:164])
mca_clean <- mca_coords[!duplicated(mca_coords[,1:100]), ] # Remove duplicate rows from the MCA coordinates
tsne_result <- Rtsne(mca_clean[,1:100], dims = 2, pca = FALSE, theta = 0.5,
                     perplexity = 30, check_duplicates = FALSE,
                     iterations = 1000)
tsne_coords <- tsne_result$Y
tsne_data<-data.frame(tsne_coords, nhesid=mca_clean[,101:101]) 

# Apply three clustering methods, with k ranging from 3-10
  data_matrix <- tsne_coords#[1:10000,]
  k_range <- 3:10
  
  rm(results)
  results <- setNames(lapply(k_range, function(k) {
    list(hc=NULL, km=NULL, fuzzy=NULL)
  }), as.character(k_range))
  
  for (k in k_range) {
    k_char <- as.character(k)
    
    # Hierarchical clustering
    set.seed(123456)
    hc <- hclust(dist(data_matrix, method = "euclidean"), method = "ward.D2")
    hc_clusters <- cutree(hc, k)        
    results[[k_char]]$hc <- list(
      clusters = hc_clusters,
      sil = mean(silhouette(hc_clusters, dist(data_matrix))[, 3]),
      dbi = index.DB(data_matrix, hc_clusters)$DB,
      chi = calinhara(data_matrix, hc_clusters)
    ) 
    
    # K-medoids clustering
    km <- clara(data_matrix, k, sample=5)
    km_clusters <- km$clustering
    results[[k_char]]$km <- list(
      clusters = km_clusters,
      sil = mean(silhouette(km_clusters, dist(data_matrix))[, 3]),
      dbi = index.DB(data_matrix, km_clusters)$DB,
      chi = calinhara(data_matrix, km_clusters)
    ) 
    
    # Fuzzy k-medoids clustering
    fuzzy <- Clara_Medoids(data=data_matrix,cluster=k, fuzzy=TRUE, 
                           samples = 5, sample_size = 0.2)
    membership <- fuzzy$fuzzy_probs
    centers <- fuzzy$medoids
    hardfuzzy <- apply(membership, 1, which.max)
    
    results[[k_char]]$fuzzy <- list(
      clusters = hardfuzzy,
      sil = mean(silhouette(hardfuzzy, dist(data_matrix))[, 3]),
      dbi = index.DB(data_matrix, hardfuzzy)$DB,
      chi = calinhara(data_matrix, hardfuzzy)
    )
  }
  

# Evaluate clustering solutions using validity and stability index
ranks <- rank_internal_metrics(results)
ari_stability <- compute_method_stability(results)

# Select best solution
best_config <- select_best_config(ranks, ari_stability)
print(best_config)

# Save evaluation results to Excel
save_evaluation_results(results, ranks, ari_stability, best_config, 
                 paste0(resultpath, "Complete_Clustering_Evaluation.xlsx"))

# Save best clustering(k) for each method
optimal_clusters  <- save_optimal_clusters(results, 
                                           best_config,
                                           tsne_data,
                                           paste0(resultpath, "optimal_cluster_results.txt"))

# Plot t-SNE visualizations
plot_optimal_tsne(tsne_coords,optimal_clusters, best_config, resultpath)
