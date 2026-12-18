# fude

`fude` is an R package for working with agricultural parcel boundaries
published by Japan’s Ministry of Agriculture, Forestry and Fisheries
(MAFF). It helps you read and filter Fude Polygon data, link parcels to
agricultural community boundaries, and visualize the results. In
Japanese, *fude* (筆) is a counter used for land parcels.

## Installation

Install the released version from CRAN.

``` r

install.packages("fude")
```

To try the development version, install it from GitHub.

``` r

# install.packages("pak")
pak::pak("takeshinishimura/fude")
```

## Read your own Fude Polygon data

``` r

library(fude)
```

### Download data by prefecture

The example below downloads the 2026 Fude Polygon release for Ehime
Prefecture using the 2025 agricultural community reference year. These
are also the default years for automatic downloads.

``` r

d <- read_fude(pref = "愛媛県", issue_year = 2026, rcom_reference_year = 2025)
```

``` r

ls_fude(d)
#> # A tibble: 20 × 8
#>    name   issue_year rcom_reference_year local_government_cd n_parcels pref_name
#>    <chr>       <int>               <int> <chr>                   <int> <chr>    
#>  1 MB000…       2026                2025 382019                  70801 愛媛県   
#>  2 MB000…       2026                2025 382027                  43883 愛媛県   
#>  3 MB000…       2026                2025 382035                  61431 愛媛県   
#>  4 MB000…       2026                2025 382043                  37612 愛媛県   
#>  5 MB000…       2026                2025 382051                  15174 愛媛県   
#>  6 MB000…       2026                2025 382060                  60917 愛媛県   
#>  7 MB000…       2026                2025 382078                  37354 愛媛県   
#>  8 MB000…       2026                2025 382108                  28586 愛媛県   
#>  9 MB000…       2026                2025 382132                  34238 愛媛県   
#> 10 MB000…       2026                2025 382141                  73033 愛媛県   
#> 11 MB000…       2026                2025 382159                  17511 愛媛県   
#> 12 MB000…       2026                2025 383562                   2200 愛媛県   
#> 13 MB000…       2026                2025 383864                  17504 愛媛県   
#> 14 MB000…       2026                2025 384011                   7228 愛媛県   
#> 15 MB000…       2026                2025 384020                   5867 愛媛県   
#> 16 MB000…       2026                2025 384224                  27261 愛媛県   
#> 17 MB000…       2026                2025 384429                  23217 愛媛県   
#> 18 MB000…       2026                2025 384844                   9017 愛媛県   
#> 19 MB000…       2026                2025 384887                  16607 愛媛県   
#> 20 MB000…       2026                2025 385069                  22847 愛媛県   
#> # ℹ 2 more variables: city_name <chr>, city_romaji <chr>
```

### Read a local ZIP archive

[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
reads ZIP archives containing GeoJSON or FlatGeobuf files. For a split
archive, keep all parts in the same directory and pass the path to the
first part (`.zip.001`).

``` r

d <- read_fude("~/MB0001_2026_2025_38.zip.001")
```

MAFF provides GeoJSON format (<https://open.fude.maff.go.jp>) and
FlatGeobuf format
(<https://www.maff.go.jp/j/tokei/census/shuraku_data/2025/mb/>) on its
Japanese-language data pages.

To save a merged ZIP separately, use
[`merge_split_zip()`](https://takeshinishimura.github.io/fude/reference/merge_split_zip.md).

``` r

merge_split_zip("~/MB0001_2026_2025_38.zip.001")
#> Merging: MB0001_2026_2025_38.zip.001
#> Merging: MB0001_2026_2025_38.zip.002
#> Merging: MB0001_2026_2025_38.zip.003
#> Merging: MB0001_2026_2025_38.zip.004
#> Merging: MB0001_2026_2025_38.zip.005
#> Merge complete: ~/MB0001_2026_2025_38.zip
```

## Filter parcels and link them to community boundaries

Use
[`extract_fude()`](https://takeshinishimura.github.io/fude/reference/extract_fude.md)
to filter parcels by municipality. With community keys in the data, you
can also filter by former municipality (`kcity`) or agricultural
community (`rcom`).

``` r

gogoshima <- extract_fude(d, city = "松山市", kcity = "興居島")
```

Use
[`get_boundary()`](https://takeshinishimura.github.io/fude/reference/get_boundary.md)
to download community boundaries for the prefectures represented in `d`.
Set `rcom_reference_year` to match the reference year of the parcel
data. If you have already downloaded the boundary ZIP files, pass their
directory as `path`.

``` r

b <- get_boundary(d, rcom_reference_year = 2025)
# b <- get_boundary(d, path = "~")
```

- [農業集落境界データ（2025年農業集落基準）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2025/ma/)
- [農業集落境界データ（2020年農業集落基準）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2020/ma/)
- [農業集落境界データ（2015年農業集落基準）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2015/ma/)
- [農業集落境界データ（2010年農業集落基準）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2010/ma/)

[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
links parcels to the selected agricultural communities. The example
below maps parcels in eight communities on Gogoshima, Matsuyama.

``` r

library(ggplot2)

map_data <- combine_fude(d, b, city = "松山市", rcom = "由良|北浦|鷲ケ巣|門田|馬磯|泊|御手洗|船越")
#> 8 boundary features extracted.

summarise_boundary(map_data$fude)
#> Agricultural community boundaries (rcom_reference_year = 2025, boundary_year = 2025)
#> └─ 愛媛県 えひめけん Ehime [38] / 1
#>     └─ 松山市 まつやまし Matsuyama-shi [38201] / 1
#>         └─ 興居島村 [3820102] / 8
#>             ├─ 御手洗 みたらい Mitarai [3820102001]
#>             ├─ 泊 とまり Tomari [3820102002]
#>             ├─ 船越 ふなこし Funakoshi [3820102003]
#>             ├─ 鷲ケ巣 わしがす Washigasu [3820102005]
#>             ├─ 由良 ゆら Yura [3820102006]
#>             ├─ 北浦 きたうら Kitaura [3820102007]
#>             ├─ 門田 かどた Kadota [3820102008]
#>             └─ 馬磯 うまいそ Umaiso [3820102009]
summarise_boundary(map_data$fude, name_style = "kana", format = "table")
#> # A tibble: 11 × 7
#>    key        level name     kana   rcom_reference_year boundary_year n_children
#>    <chr>      <chr> <chr>    <chr>  <chr>               <chr>              <int>
#>  1 38         pref  <NA>     えひめけん… 2025                2025                   1
#>  2 38201      city  <NA>     まつやまし… 2025                2025                   1
#>  3 3820102    kcity 興居島村 <NA>   2025                2025                   8
#>  4 3820102001 rcom  <NA>     みたらい…… 2025                2025                   0
#>  5 3820102002 rcom  <NA>     とまり 2025                2025                   0
#>  6 3820102003 rcom  <NA>     ふなこし…… 2025                2025                   0
#>  7 3820102005 rcom  <NA>     わしがす…… 2025                2025                   0
#>  8 3820102006 rcom  <NA>     ゆら   2025                2025                   0
#>  9 3820102007 rcom  <NA>     きたうら…… 2025                2025                   0
#> 10 3820102008 rcom  <NA>     かどた 2025                2025                   0
#> 11 3820102009 rcom  <NA>     うまいそ…… 2025                2025                   0
```

``` r

ggplot(map_data$fude) +
  geom_sf(aes(fill = rcom_name), alpha = 0.8) +
  guides(fill = guide_legend(reverse = TRUE, title = "興居島の集落別耕地")) +
  theme_void() +
  theme(
    legend.position = "bottom",
    text = element_text(family = "Hiragino Sans")
  )
```

![](reference/figures/README-gogoshima-1.png)

*Source*: Adapted from “Fude Polygon Data (released in FY 2026)” and
“Agricultural Community Boundary Data (FY 2025)”, published by the
Ministry of Agriculture, Forestry and Fisheries.

``` r

summarise_fude(map_data, name_style = "romaji")
#> Fude Polygon summary (issue_year = 2026, rcom_reference_year = 2025)
#> └─ Ehime [38] (1566 parcels, 281.1996 ha)
#>     └─ Matsuyama-shi [38201] (1566 parcels, 281.1996 ha)
#>         └─ 興居島村 [3820102] (1566 parcels, 281.1996 ha)
#>             ├─ Mitarai [3820102001] (80 parcels, 20.1307 ha)
#>             ├─ Tomari [3820102002] (450 parcels, 84.0192 ha)
#>             ├─ Funakoshi [3820102003] (58 parcels, 10.4557 ha)
#>             ├─ Washigasu [3820102005] (142 parcels, 32.7174 ha)
#>             ├─ Yura [3820102006] (232 parcels, 36.8993 ha)
#>             ├─ Kitaura [3820102007] (95 parcels, 13.3615 ha)
#>             ├─ Kadota [3820102008] (402 parcels, 68.5312 ha)
#>             └─ Umaiso [3820102009] (107 parcels, 15.0845 ha)
summarise_fude(map_data, name_style = "kanji", format = "table")
#> # A tibble: 8 × 11
#>   key        pref  pref_name city_name kcity_name rcom_name issue_year
#>   <chr>      <chr> <chr>     <chr>     <chr>      <chr>          <int>
#> 1 3820102001 38    愛媛県    松山市    興居島村   御手洗          2026
#> 2 3820102002 38    愛媛県    松山市    興居島村   泊              2026
#> 3 3820102003 38    愛媛県    松山市    興居島村   船越            2026
#> 4 3820102005 38    愛媛県    松山市    興居島村   鷲ケ巣          2026
#> 5 3820102006 38    愛媛県    松山市    興居島村   由良            2026
#> 6 3820102007 38    愛媛県    松山市    興居島村   北浦            2026
#> 7 3820102008 38    愛媛県    松山市    興居島村   門田            2026
#> 8 3820102009 38    愛媛県    松山市    興居島村   馬磯            2026
#> # ℹ 4 more variables: rcom_reference_year <dbl>, n_parcels <int>,
#> #   total_area_ha <dbl>, median_parcel_area_a <dbl>
```

### Explore the map interactively

[`shiny_fude()`](https://takeshinishimura.github.io/fude/reference/shiny_fude.md)
uses the optional packages `shiny`, `leaflet`, and `DT`. To launch the
viewer in an interactive R session, uncomment the last line.

``` r

viewer <- shiny_fude(map_data, rcom = TRUE)
shiny::shinyApp(ui = viewer$ui, server = viewer$server)
```

## Join MAFF statistics to community boundaries

[`read_ikasudb()`](https://takeshinishimura.github.io/fude/reference/read_ikasudb.md)
joins an Excel or CSV table to agricultural community boundaries by
community key. The example uses an Ehime table with a 2020 community
reference year, so it requests 2020 boundaries. Download the Excel file
from
[地域の農業を見て・知って・活かすDB](https://www.maff.go.jp/j/tokei/census/shuraku_data/)
and adjust the local file path.

``` r

b1 <- get_boundary("愛媛県", rcom_reference_year = 2020)
# b2 <- get_boundary(d, rcom_reference_year = 2020, boundary_type = 2)
# b3 <- get_boundary(d, rcom_reference_year = 2020, boundary_type = 3)
```

``` r

library(dplyr)
library(ggplot2)

map_data <- b1 |>
  read_ikasudb("~/IA0001_2023_2020_38.xlsx") |>
  mutate(
    地域類型1次分類 = factor(
      地域類型1次分類,
      levels = 1:4,
      labels = c("都市的地域", "平地農業地域", "中間農業地域", "山間農業地域")
    )
  )

ggplot(map_data) +
  geom_sf(aes(fill = 地域類型1次分類)) +
  scale_fill_brewer(palette = "BuGn", na.translate = FALSE) +
  theme_void() +
  theme(text = element_text(family = "Hiragino Sans"))
```

![](reference/figures/README-ikasu-1.png)

*Source*: Adapted from “Agricultural Community Boundary Data (FY 2020)”
and “Local Agriculture Database (Ikasu DB, IA0001_2023_2020_38.xlsx,
source data year 2023, agricultural community reference year 2020)”,
published by the Ministry of Agriculture, Forestry and Fisheries.
