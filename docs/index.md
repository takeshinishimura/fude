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

# devtools::install_github("takeshinishimura/fude")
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
#>    name  issue_year rcom_reference_year local_government_cd n_polygons pref_name
#>    <chr>      <int>               <int> <chr>                    <int> <chr>    
#>  1 MB00…       2026                2025 382019                   70801 愛媛県   
#>  2 MB00…       2026                2025 382027                   43883 愛媛県   
#>  3 MB00…       2026                2025 382035                   61431 愛媛県   
#>  4 MB00…       2026                2025 382043                   37612 愛媛県   
#>  5 MB00…       2026                2025 382051                   15174 愛媛県   
#>  6 MB00…       2026                2025 382060                   60917 愛媛県   
#>  7 MB00…       2026                2025 382078                   37354 愛媛県   
#>  8 MB00…       2026                2025 382108                   28586 愛媛県   
#>  9 MB00…       2026                2025 382132                   34238 愛媛県   
#> 10 MB00…       2026                2025 382141                   73033 愛媛県   
#> 11 MB00…       2026                2025 382159                   17511 愛媛県   
#> 12 MB00…       2026                2025 383562                    2200 愛媛県   
#> 13 MB00…       2026                2025 383864                   17504 愛媛県   
#> 14 MB00…       2026                2025 384011                    7228 愛媛県   
#> 15 MB00…       2026                2025 384020                    5867 愛媛県   
#> 16 MB00…       2026                2025 384224                   27261 愛媛県   
#> 17 MB00…       2026                2025 384429                   23217 愛媛県   
#> 18 MB00…       2026                2025 384844                    9017 愛媛県   
#> 19 MB00…       2026                2025 384887                   16607 愛媛県   
#> 20 MB00…       2026                2025 385069                   22847 愛媛県   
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
[`read_boundary()`](https://takeshinishimura.github.io/fude/reference/read_boundary.md)
to download community boundaries for the prefectures represented in `d`.
Set `rcom_reference_year` to match the reference year of the parcel
data. If you have already downloaded the boundary ZIP files, pass their
directory as `path`.

``` r

b <- read_boundary(d, rcom_reference_year = 2025)
# b <- read_boundary(d, path = "~")
```

- [農業集落境界データ（2025年農業集落基準）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2025/ma/)
- [農業集落境界データ（2020年農業集落基準）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2020/ma/)
- [農業集落境界データ（2015年農業集落基準）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2015/ma/)
- [農業集落境界データ（2010年農業集落基準）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2010/ma/)

[`combine_fude()`](https://takeshinishimura.github.io/fude/reference/combine_fude.md)
links parcels to the selected agricultural communities. The example
below maps parcels in eight communities on Gogoshima, Matsuyama.

``` r

gogoshima <- combine_fude(d, b, city = "松山市", rcom = "由良|北浦|鷲ケ巣|門田|馬磯|泊|御手洗|船越")
#> 8 boundary features extracted.

summarise_boundary(gogoshima$fude)
#> Agricultural community boundaries (boundary_year = 2025, rcom_reference_year = 2025)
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
```

``` r

library(ggplot2)

ggplot(gogoshima$fude) +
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

summarise_fude(gogoshima, name_style = "romaji")
#> Fude Polygons (issue_year = 2026, rcom_reference_year = 2025)
#> └─ Ehime [38] (1566 polygons, 281.1996 ha) / 1
#>     └─ Matsuyama-shi [38201] (1566 polygons, 281.1996 ha) / 1
#>         └─ 興居島村 [3820102] (1566 polygons, 281.1996 ha) / 8
#>             ├─ Mitarai [3820102001] (80 polygons, 20.1307 ha)
#>             ├─ Tomari [3820102002] (450 polygons, 84.0192 ha)
#>             ├─ Funakoshi [3820102003] (58 polygons, 10.4557 ha)
#>             ├─ Washigasu [3820102005] (142 polygons, 32.7174 ha)
#>             ├─ Yura [3820102006] (232 polygons, 36.8993 ha)
#>             ├─ Kitaura [3820102007] (95 polygons, 13.3615 ha)
#>             ├─ Kadota [3820102008] (402 polygons, 68.5312 ha)
#>             └─ Umaiso [3820102009] (107 polygons, 15.0845 ha)
```

### Explore the map interactively

[`shiny_fude()`](https://takeshinishimura.github.io/fude/reference/shiny_fude.md)
uses the optional packages `shiny`, `leaflet`, and `DT`. Run the
following code in an interactive R session to launch the viewer.

``` r

viewer <- shiny_fude(gogoshima, rcom = TRUE)
shiny::shinyApp(ui = viewer$ui, server = viewer$server)
```

## Work with land improvement project polygons

Use
[`read_fude()`](https://takeshinishimura.github.io/fude/reference/read_fude.md)
to download [土地改良事業（国営・都道府県営）\_ポリゴンデータ（MAFF’s
land improvement project
polygons）](https://www.maff.go.jp/j/tokei/census/shuraku_data/2025/mc/).
Set `project_type` to `"national"` for nationally administered projects
or `"prefectural"` for prefecturally administered projects. These files
use 2024 source data and the 2025 agricultural community reference year.

``` r

national <- read_fude(pref = "愛媛県", project_type = "national")
prefectural <- read_fude(pref = "愛媛県", project_type = "prefectural")
```

Use
[`extract_fude()`](https://takeshinishimura.github.io/fude/reference/extract_fude.md)
to filter by region and source data year, then use
[`summarise_fude()`](https://takeshinishimura.github.io/fude/reference/summarise_fude.md)
to report polygon counts and areas by region.

``` r

kumakogen <- extract_fude(national, city = "久万高原", data_year = 2024)
summarise_fude(kumakogen)
#> Land improvement project polygons (data_year = 2024, rcom_reference_year = 2025)
#> └─ 愛媛県 えひめけん Ehime [38] (8 polygons, 357.4364 ha) / 1
#>     └─ 久万高原町 くまこうげんちょう Kumakogen-cho [38386] (8 polygons, 357.4364 ha) / 2
#>         ├─ 弘形村 [3838606] (3 polygons, 96.2602 ha) / 3
#>         │   ├─ 大谷 おおたに Ootani [3838606012] (1 polygon, 80.7374 ha)
#>         │   ├─ 藤社 ふじこそ Fujikoso [3838606017] (1 polygon, 3.3346 ha)
#>         │   └─ 上 かみ Kami [3838606021] (1 polygon, 12.1883 ha)
#>         └─ 柳谷村 [3838609] (5 polygons, 261.1761 ha) / 5
#>             ├─ 名荷上 みょうがかみ Myougakami [3838609015] (1 polygon, 95.1691 ha)
#>             ├─ 中久保 なかくぼ Nakakubo [3838609019] (1 polygon, 71.7342 ha)
#>             ├─ 横野 よこの Yokono [3838609020] (1 polygon, 26.2158 ha)
#>             ├─ 高野 たかの Takano [3838609021] (1 polygon, 41.1787 ha)
#>             └─ 猪伏 いぶし Ibushi [3838609022] (1 polygon, 26.8785 ha)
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

b1 <- read_boundary("愛媛県", rcom_reference_year = 2020)
# b2 <- read_boundary(d, rcom_reference_year = 2020, boundary_type = 2)
# b3 <- read_boundary(d, rcom_reference_year = 2020, boundary_type = 3)
```

``` r

library(dplyr)
library(ggplot2)

statistics_map <- b1 |>
  read_ikasudb("~/IA0001_2023_2020_38.xlsx") |>
  mutate(
    地域類型1次分類 = factor(
      地域類型1次分類,
      levels = 1:4,
      labels = c("都市的地域", "平地農業地域", "中間農業地域", "山間農業地域")
    )
  )

ggplot(statistics_map) +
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
