# Generate citation text for Fude Polygon and related data

`cite_fude()` generates citation text in Japanese and English from Fude
Polygon data, agricultural community boundary data, land improvement
project polygon data, and statistics joined by
[`read_ikasudb()`](https://takeshinishimura.github.io/fude/reference/read_ikasudb.md).

## Usage

``` r
cite_fude(data)
```

## Arguments

- data:

  A data frame or a list, possibly nested, of data frames containing a
  known `issue_year` or `boundary_year`, land improvement project
  metadata, or statistics source metadata recorded by
  [`read_ikasudb()`](https://takeshinishimura.github.io/fude/reference/read_ikasudb.md).
  Use a list to cite multiple objects together. Missing and blank years
  are ignored.

## Value

A list of two character vectors, `ja` for Japanese citations and `en`
for English citations. Each string gives one source and its publisher.
The sources appear in the same order in both vectors.

## Details

Statistics from [MAFF's local agriculture
database](https://www.maff.go.jp/j/tokei/census/shuraku_data/) are
identified by their file name. The citation also includes the source
data year and agricultural community reference year when available. Land
improvement project polygons are identified by a `uuid` column in the
absence of `polygon_uuid`. A citation is included for each distinct
combination of project type, `data_year`, and `rcom_year` with at least
one known year or project type. For polygons read with
[`sf::read_sf()`](https://r-spatial.github.io/sf/reference/st_read.html),
supply the original MAFF filename as the name of a list element to
recover years from the filename. The district code column identifies the
project type (`N_TIKU_CODE` for national projects or `P_TIKU_CODE` for
prefectural projects, regardless of case). If both columns are present,
the code values identify the project type for each polygon. The filename
can also supply the project type when it cannot be determined from the
district codes.

## Examples

``` r
polygons <- data.frame(issue_year = 2026L)
boundaries <- data.frame(boundary_year = 2025L)
citations <- cite_fude(list(polygons, boundaries))
citations$ja
#> [1] "農林水産省「筆ポリゴンデータ（2026年度公開）」"
#> [2] "農林水産省「農業集落境界データ（2025年度）」"  
citations$en
#> [1] "Ministry of Agriculture, Forestry and Fisheries, \"Fude Polygon Data (released in FY 2026)\""       
#> [2] "Ministry of Agriculture, Forestry and Fisheries, \"Agricultural Community Boundary Data (FY 2025)\""

projects <- data.frame(
  uuid = "a", n_tiku_code = "07380003", data_year = 2024L, rcom_year = 2025L
)
cite_fude(projects)$en
#> [1] "Ministry of Agriculture, Forestry and Fisheries, \"Land Improvement Project Polygon Data (national projects, source data year 2024, agricultural community reference year 2025)\""
```
