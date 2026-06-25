# R codes for clustering analysis of high-cost patients in England

This repository contains R code used to support the clustering analysis for the study:

“Segmentation of high-cost patients in England: insights from a machine learning analysis” (in revision)

The study is based on CPRD Aurum primary care data linked with Hospital Episode Statistics (HES) secondary care data. It identifies and describes clusters of high-cost adult patients in England.

# Purpose of this repository

This repository provides the R code used for the clustering stage of the analysis. It is intended to support transparency and reproducibility of the analytical approach.

The same analytical code structure was used for the main analysis and repeated for multiple subgroup analyses, with the relevant input dataset or patient subgroup changed as required.

The repository does not include the underlying patient-level data, data cleaning scripts, or full data preparation workflow. The original patient-level data cannot be shared publicly because they were accessed under data-sharing agreements and are subject to information governance restrictions.

Users with access to an equivalent approved dataset may adapt the code to reproduce the clustering approach.

# Variables used for clustering

The clustering analysis used a prepared patient-level analytical dataset with one row per patient. The input dataset included 163 variables:

* 156 morbidity indicators;
* pateint demographic variables:
  * age group;
  * sex;
  * ethnicity;
  * Index of Multiple Deprivation (IMD) quintile;
* patient turnover variables:
  * newly registered patient;
  * died in year;
  * de-registered in year.

Diagnoses were mapped using the CALIBER phenotyping algorithms, which were originally developed to define physical and mental health conditions using International Classification of Disease version 10 (ICD-10) codes in HES and Read codes in the CPRD GOLD (https://github.com/spiros/chronological-map-phenotypes); the long term condition (LTC) phenotypes from CALIBER were subsequently mapped to CPRD Aurum (https://github.com/annalhead/CPRD_multimorbidity_codelists). We ascertained 209 LTCs using linked primary and secondary care records between 2006/07 and 2018/19. 

To capture conditions most directly associated with costs in the study year, we additionally mapped 91 acute conditions to CPRD Aurum and identified diagnoses recorded in 2018/19 (https://github.com/ShaolinWang-codes/Codelist-for-Acute-CALIBER-conditions-used-in-High-Cost-Patient-study). 

To reduce sparsity and improve the stability of the clustering analysis, diagnoses with prevalence below 1% were excluded, following the approach used by Yan et al. (2019) https://link.springer.com/article/10.1007/s11606-018-4760-8. 
Four common blood test abnormalities were also excluded:
  * low HDL-C;
  * raised LDL-C;
  * raised total cholesterol;
  * raised triglycerides.

Because the diagnostic and sociodemographic variables were high-dimensional and correlated, dimension reduction was applied before clustering following Yan et al. (2019) https://link.springer.com/article/10.1007/s11606-018-4760-8. Specifically, multiple correspondence analysis (MCA) was used to reduce the dimensionality of the categorical variables, and the first 100 MCA components were then used as input for t-SNE projection and clustering.

## Repository contents

This repository contains a single R script:

```text
cluster_analysis_replication.R
```

The script includes code to:

1. use a prepared patient-level analytical dataset as input;
2. run t-SNE on 100 MCA components;
3. apply three clustering methods with `k` ranging from 3 to 10:
   * hierarchical clustering using Ward’s method;
   * k-medoids clustering using CLARA;
   * fuzzy k-medoids clustering;
4. evaluate clustering solutions using validity and stability index:
   * Silhouette score;
   * Davies-Bouldin Index;
   * Calinski-Harabasz Index;
   * Adjusted Rand Index stability;
5. select the preferred clustering solution based on combined ranking;
6. save evaluation results to Excel;
7. export the optimal clustering results;
8. plot t-SNE visualisations.

## Data requirements

The original analysis used patient-level linked primary and secondary care data. These data are not included in this repository.

To run the code, users need a prepared analytical dataset with one row per patient and variables suitable for clustering. The code assumes that the input dataset has already been cleaned and formatted. Users will need to modify file paths and variable names to match their own dataset.

## Software requirements

The code was written in R. The following R packages are used:

```r
FactoMineR
factoextra
Rtsne
cluster
dendextend
ggplot2
WriteXLS
optic
dbscan
clusterSim
fpc
ppclust
ClusterR
fclust
openxlsx
clue
dplyr
purrr
haven
mclust
patchwork
```

Users can install the required packages using:
```r
install.packages(c(
  "FactoMineR", "factoextra", "Rtsne", "cluster", "dendextend",
  "ggplot2", "WriteXLS", "optic", "dbscan", "clusterSim", "fpc",
  "ppclust", "ClusterR", "fclust", "openxlsx", "clue",
  "dplyr", "purrr", "haven", "mclust", "patchwork"
))
```
## Running the code

Before running the script, users should update the local file paths in the R code, including:

```r
Path <- "..."
rawdata <- "path/to/prepared_input_data.dta"
resultpath <- "path/to/output_folder/"
```

The script can then be run in R or RStudio:
```r
source("cluster_analysis_replication.R")
```

Users may need to adapt the input variable selection to match the structure of their own dataset.

## Outputs

The script produces outputs including:

  mca_var.txt;  
  Complete_Clustering_Evaluation.xlsx;  
  optimal_cluster_results.txt;  
  tsne_hc_k*.png;  
  tsne_km_k*.png;  
  tsne_fuzzy_k*.png;  
  tsne_allmethods.png.

Outputs include clustering evaluation metrics, selected cluster assignments and t-SNE plots for visual inspection of the clustering solutions.

## Important notes

This repository is not a complete replication package because the underlying patient-level data and data preparation scripts cannot be shared. The code is provided to document the clustering methods and evaluation procedures used in the study.

Results may vary depending on the input data, preprocessing decisions, random seeds and software versions. Random seeds are set in the script where relevant to improve reproducibility.


